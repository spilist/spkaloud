import io
import pathlib
import re
import subprocess
import sys
import tempfile
import tokenize

GENERATED = {
    "src/timeline.rs",
    "src/policy.rs",
    "native/Crop.swift",
    "native/Route.swift",
    "native/Session.swift",
}
SKIP_DIRS = {".git", "target", ".worker", ".local", "vendor"}
EXTENSIONS = {
    ".rs": "rust",
    ".swift": "swift",
    ".py": "python",
    ".sh": "shell",
    ".lean": "lean",
    ".tla": "tla",
    ".rb": "ruby",
    ".plist": "xml",
}
SHEBANG = re.compile(r"^#!")
PY_DIRECTIVE = re.compile(
    r"^#\s*(?:-\*-\s*coding[:=].*-\*-|coding[:=]\s*[A-Za-z0-9_.-]+|"
    r"type:\s*ignore(?:\[[^\]]*\])?|noqa(?::\s*[\w-]+(?:\s*,\s*[\w-]+)*)?|"
    r"fmt:\s*(?:off|on)|pragma:\s*no\s+cover|"
    r"(?:ruff|mypy):\s*(?:disable|enable)(?:=[A-Za-z0-9_,\s-]+)?)\s*$"
)
SHELL_DIRECTIVE = re.compile(
    r"^#\s*shellcheck(?:\s+(?:disable|enable|shell|source)=[A-Za-z0-9_,./-]+)+\s*$"
)
PYTHON_STDIN = re.compile(
    r"(?:^|[\s;|&(])(?:\S*/)?python(?:3(?:\.\d+)?)?"
    r"(?:\s+-[bBdEiIOPqRsSuvx]+)*(?:\s+--)?(?:\s+-(?:\s+[^;&|]*)?)?\s*$"
)
RUBY_DIRECTIVE = re.compile(
    r"^#\s*(?:frozen_string_literal:\s*(?:true|false)|encoding:\s*[A-Za-z0-9_-]+|"
    r"coding:\s*[A-Za-z0-9_-]+|typed:\s*(?:ignore|false|true|strict|strong))\s*$"
)


def machine_directive(kind, line, text, column):
    if kind in {"shell", "python", "ruby"} and line == 1 and column == 0 and SHEBANG.match(text):
        return True
    if kind == "python":
        return bool(PY_DIRECTIVE.match(text))
    if kind == "shell":
        return bool(SHELL_DIRECTIVE.match(text))
    if kind == "ruby":
        return bool(RUBY_DIRECTIVE.match(text))
    return False


def add_lines(out, line, text, kind, column=0):
    for offset, part in enumerate(text.split("\n")):
        number = line + offset
        trimmed = part.strip()
        if trimmed and not machine_directive(kind, number, trimmed, column):
            out.append((number, kind, trimmed))


def line_at(text, position):
    return text.count("\n", 0, position) + 1


def rust_raw_end(text, i):
    j = i
    if text[j] in "bc":
        j += 1
    if j >= len(text) or text[j] != "r":
        return None
    j += 1
    hashes = 0
    while j < len(text) and text[j] == "#":
        hashes += 1
        j += 1
    if j >= len(text) or text[j] != '"':
        return None
    j += 1
    closing = '"' + "#" * hashes
    end = text.find(closing, j)
    return len(text) if end < 0 else end + len(closing)


def rust_string_end(text, i):
    raw = rust_raw_end(text, i)
    if raw is not None:
        return raw
    if text.startswith('b"', i) or text.startswith('c"', i):
        i += 1
    if i >= len(text) or text[i] != '"':
        return None
    j = i + 1
    while j < len(text):
        if text[j] == "\\":
            j += 2
        elif text[j] == '"':
            return j + 1
        else:
            j += 1
    return len(text)


def quoted_char_end(text, i):
    if i >= len(text) or text[i] != "'":
        return None
    j = i + 1
    if j >= len(text) or text[j] == "\n":
        return None
    if text[j] == "\\":
        j += 2
    else:
        j += 1
    if j < len(text) and text[j] == "'":
        return j + 1
    return None


def slash_block_end(text, i):
    depth = 1
    j = i + 2
    while j < len(text) and depth:
        if text.startswith("/*", j):
            depth += 1
            j += 2
        elif text.startswith("*/", j):
            depth -= 1
            j += 2
        else:
            j += 1
    return j


def rust_skip_trivia(text, i, limit):
    while i < limit:
        if text[i].isspace():
            i += 1
        elif text.startswith("//", i):
            end = text.find("\n", i)
            i = limit if end < 0 else min(end + 1, limit)
        elif text.startswith("/*", i):
            i = min(slash_block_end(text, i), limit)
        else:
            break
    return i


def rust_attribute_end(text, i):
    j = i + 1
    if j < len(text) and text[j] == "!":
        j += 1
    j = rust_skip_trivia(text, j, len(text))
    if j >= len(text) or text[j] != "[":
        return None
    depth = 0
    while j < len(text):
        raw = rust_string_end(text, j)
        if raw is not None:
            j = raw
            continue
        char_end = quoted_char_end(text, j)
        if char_end is not None:
            j = char_end
            continue
        if text.startswith("//", j):
            end = text.find("\n", j)
            j = len(text) if end < 0 else end + 1
            continue
        if text.startswith("/*", j):
            j = slash_block_end(text, j)
            continue
        if text[j] == "[":
            depth += 1
        elif text[j] == "]":
            depth -= 1
            if depth == 0:
                return j + 1
        j += 1
    return None


def rust_tokens(segment):
    tokens = []
    i = 0
    while i < len(segment):
        c = segment[i]
        if c.isspace():
            i += 1
            continue
        if segment.startswith("//", i):
            end = segment.find("\n", i)
            i = len(segment) if end < 0 else end + 1
            continue
        if segment.startswith("/*", i):
            i = slash_block_end(segment, i)
            continue
        raw = rust_string_end(segment, i)
        if raw is not None:
            tokens.append(("lit", ""))
            i = raw
            continue
        char_end = quoted_char_end(segment, i)
        if char_end is not None:
            tokens.append(("lit", ""))
            i = char_end
            continue
        if c.isalpha() or c == "_":
            start = i
            if segment.startswith("r#", i):
                i += 2
            while i < len(segment) and (segment[i].isalnum() or segment[i] == "_"):
                i += 1
            name = segment[start:i]
            if name.startswith("r#"):
                name = name[2:]
            tokens.append(("ident", name))
            continue
        tokens.append(("punct", c))
        i += 1
    return tokens


def rust_attribute_documents(segment):
    inner = segment[segment.find("[") + 1 : -1]
    tokens = rust_tokens(inner)
    for index, (kind, value) in enumerate(tokens):
        if kind == "ident" and value in {"doc", "reason"}:
            if index + 2 < len(tokens) and tokens[index + 1] == ("punct", "="):
                return True
    return False


def rust_comments(text):
    out = []
    i = 0
    while i < len(text):
        if text.startswith("//", i):
            end = text.find("\n", i)
            end = len(text) if end < 0 else end
            doc = (text.startswith("///", i) and not text.startswith("////", i)) or (
                text.startswith("//!", i) and not text.startswith("//!!", i)
            )
            add_lines(out, line_at(text, i), text[i:end], "rust-doc" if doc else "rust")
            i = end
            continue
        if text.startswith("/*", i):
            end = slash_block_end(text, i)
            doc = (text.startswith("/**", i) and not text.startswith("/**/", i)) or text.startswith(
                "/*!", i
            )
            add_lines(out, line_at(text, i), text[i:end], "rust-doc" if doc else "rust")
            i = end
            continue
        if text[i] == "#":
            end = rust_attribute_end(text, i)
            if end is not None:
                segment = text[i:end]
                if rust_attribute_documents(segment):
                    add_lines(out, line_at(text, i), segment, "rust-doc")
                    i = end
                    continue
        raw = rust_string_end(text, i)
        if raw is not None:
            i = raw
            continue
        char_end = quoted_char_end(text, i)
        if char_end is not None:
            i = char_end
            continue
        i += 1
    return out


def swift_string_end(text, i, out):
    j = i
    hashes = 0
    while j < len(text) and text[j] == "#":
        hashes += 1
        j += 1
    if j >= len(text) or text[j] != '"':
        return None
    multiline = text.startswith('"""', j)
    quote = '"""' if multiline else '"'
    j += len(quote)
    closing = quote + "#" * hashes
    escape = "\\" + "#" * hashes
    while j < len(text):
        if text.startswith(escape, j):
            j += len(escape)
            if text.startswith("(", j):
                j = swift_scan(text, j + 1, out, 1)
            else:
                j += 1
        elif text.startswith(closing, j):
            return j + len(closing)
        else:
            j += 1
    return len(text)


def swift_scan(text, i, out, depth):
    while i < len(text):
        if depth:
            if text[i] == "(":
                depth += 1
            elif text[i] == ")":
                depth -= 1
                if not depth:
                    return i + 1
        if text.startswith("//", i):
            end = text.find("\n", i)
            end = len(text) if end < 0 else end
            doc = text.startswith("///", i) and not text.startswith("////", i)
            add_lines(out, line_at(text, i), text[i:end], "swift-doc" if doc else "swift")
            i = end
            continue
        if text.startswith("/*", i):
            end = slash_block_end(text, i)
            doc = (text.startswith("/**", i) and not text.startswith("/**/", i)) or text.startswith(
                "/*!", i
            )
            add_lines(out, line_at(text, i), text[i:end], "swift-doc" if doc else "swift")
            i = end
            continue
        if text[i] == "#" or text[i] == '"':
            end = swift_string_end(text, i, out)
            if end is not None:
                i = end
                continue
        i += 1
    return i


def swift_comments(text):
    out = []
    swift_scan(text, 0, out, 0)
    return out


def python_comments(text):
    out = []
    for token in tokenize.generate_tokens(io.StringIO(text).readline):
        if token.type == tokenize.COMMENT:
            line, column = token.start
            add_lines(out, line, token.string, "python", column)
    return out


def shell_scan_line(line, out, line_no, result, quote=None):
    i = 0
    while i < len(line):
        c = line[i]
        if quote == "'":
            if c == "'":
                quote = None
            i += 1
            continue
        if quote == '"':
            if c == "\\":
                i += 2
            elif c == '"':
                quote = None
                i += 1
            else:
                i += 1
            continue
        if c == "\\":
            i += 2
            continue
        if c in "'\"":
            quote = c
            i += 1
            continue
        if c == "`":
            end = line.find("`", i + 1)
            i = len(line) if end < 0 else end + 1
            continue
        if c == "#" and (i == 0 or line[i - 1] in " \t;|&()<>"):
            add_lines(out, line_no, line[i:], "shell", i)
            break
        if line.startswith("((", i):
            depth = 2
            i += 2
            while i < len(line) and depth:
                depth += (line[i] == "(") - (line[i] == ")")
                i += 1
            continue
        if line.startswith("<<<", i):
            i += 3
            continue
        if line.startswith("<<", i):
            j = i + 2
            strip_tabs = False
            if j < len(line) and line[j] == "-":
                strip_tabs = True
                j += 1
            while j < len(line) and line[j] in " \t":
                j += 1
            if j < len(line) and line[j] in "'\"":
                delimiter_quote = line[j]
                end = line.find(delimiter_quote, j + 1)
                if end < 0:
                    i = len(line)
                    continue
                delimiter = line[j + 1 : end]
                j = end + 1
            else:
                match = re.match(r"[A-Za-z_][A-Za-z0-9_]*", line[j:])
                if not match:
                    i = j
                    continue
                delimiter = match.group(0)
                j += len(delimiter)
            result.append((delimiter, strip_tabs, bool(PYTHON_STDIN.search(line[:i]))))
            i = j
            continue
        i += 1
    return quote


def shell_comments(text):
    out = []
    lines = text.split("\n")
    index = 0
    quote = None
    while index < len(lines):
        line = lines[index]
        pending = []
        quote = shell_scan_line(line, out, index + 1, pending, quote)
        index += 1
        for delimiter, strip_tabs, python in pending:
            body = []
            body_start = index + 1
            while index < len(lines):
                candidate = lines[index].lstrip("\t") if strip_tabs else lines[index]
                if candidate == delimiter:
                    index += 1
                    break
                body.append(lines[index])
                index += 1
            else:
                index = body_start - 1
                break
            if python:
                for line_no, kind, comment in lex_comments("python", "\n".join(body)):
                    out.append((line_no + body_start - 1, kind, comment))
    return out


def lean_comments(text):
    out = []
    i = 0
    while i < len(text):
        if text.startswith("--", i):
            end = text.find("\n", i)
            end = len(text) if end < 0 else end
            add_lines(out, line_at(text, i), text[i:end], "lean")
            i = end
            continue
        if text.startswith("/-", i):
            depth = 1
            j = i + 2
            while j < len(text) and depth:
                if text.startswith("/-", j):
                    depth += 1
                    j += 2
                elif text.startswith("-/", j):
                    depth -= 1
                    j += 2
                else:
                    j += 1
            doc = text.startswith("/--", i) or text.startswith("/-!", i)
            add_lines(out, line_at(text, i), text[i:j], "lean-doc" if doc else "lean")
            i = j
            continue
        char_end = quoted_char_end(text, i)
        if char_end is not None:
            i = char_end
            continue
        if text[i] == '"':
            j = i + 1
            while j < len(text):
                if text[j] == "\\":
                    j += 2
                elif text[j] == '"':
                    j += 1
                    break
                else:
                    j += 1
            i = j
            continue
        i += 1
    return out


def tla_comments(text):
    out = []
    i = 0
    while i < len(text):
        if text.startswith("\\*", i):
            end = text.find("\n", i)
            end = len(text) if end < 0 else end
            add_lines(out, line_at(text, i), text[i:end], "tla")
            i = end
            continue
        if text.startswith("(*", i):
            end = text.find("*)", i + 2)
            end = len(text) if end < 0 else end + 2
            add_lines(out, line_at(text, i), text[i:end], "tla")
            i = end
            continue
        if text[i] == '"':
            j = i + 1
            while j < len(text):
                if text[j] == "\\":
                    j += 2
                elif text[j] == '"':
                    j += 1
                    break
                else:
                    j += 1
            i = j
            continue
        i += 1
    return out


def ruby_comments(text):
    out = []
    lines = text.split("\n")
    index = 0
    while index < len(lines):
        line = lines[index]
        if line.startswith("=begin"):
            while index < len(lines):
                add_lines(out, index + 1, lines[index], "ruby")
                if lines[index].startswith("=end"):
                    index += 1
                    break
                index += 1
            continue
        j = 0
        while j < len(line):
            c = line[j]
            if c in "'\"`":
                quote = c
                j += 1
                while j < len(line):
                    if line[j] == "\\":
                        j += 2
                    elif line[j] == quote:
                        j += 1
                        break
                    else:
                        j += 1
                continue
            if c == "#":
                add_lines(out, index + 1, line[j:], "ruby", j)
                break
            j += 1
        index += 1
    return out


def make_comments(text):
    out = []
    for index, line in enumerate(text.split("\n")):
        if line.startswith("\t"):
            pending = []
            shell_scan_line(line[1:], out, index + 1, pending)
            continue
        escaped = False
        for j, c in enumerate(line):
            if c == "#" and not escaped:
                add_lines(out, index + 1, line[j:], "make")
                break
            escaped = c == "\\" and not escaped
            if c != "\\":
                escaped = False
    return out


def xml_comments(text):
    out = []
    for token in re.finditer(r"<!\[CDATA\[.*?\]\]>|<!--.*?(?:-->|\Z)", text, re.DOTALL):
        if token.group().startswith("<!--"):
            add_lines(out, line_at(text, token.start()), token.group(), "xml")
    return out


def lex_comments(language, text):
    if language == "rust":
        return rust_comments(text)
    if language == "swift":
        return swift_comments(text)
    if language == "python":
        return python_comments(text)
    if language == "shell":
        return shell_comments(text)
    if language == "lean":
        return lean_comments(text)
    if language == "tla":
        return tla_comments(text)
    if language == "ruby":
        return ruby_comments(text)
    if language == "make":
        return make_comments(text)
    if language == "xml":
        return xml_comments(text)
    return []


def language_for(path):
    normalized = path.as_posix()
    if normalized in GENERATED or path.name == "generated.rs":
        return None
    if any(part in SKIP_DIRS for part in path.parts):
        return None
    if path.name == "Makefile":
        return "make"
    return EXTENSIONS.get(path.suffix)


def source_files(root):
    try:
        listing = subprocess.check_output(
            [
                "git",
                "-C",
                str(root),
                "ls-files",
                "-z",
                "--cached",
                "--others",
                "--exclude-standard",
            ],
            stderr=subprocess.DEVNULL,
        )
        names = [name for name in listing.decode("utf-8", "replace").split("\0") if name]
        paths = [pathlib.Path(name) for name in names]
    except (OSError, subprocess.CalledProcessError):
        paths = [
            path.relative_to(root)
            for path in root.rglob("*")
            if path.is_file() and not any(part in SKIP_DIRS for part in path.relative_to(root).parts)
        ]
    result = []
    for path in sorted(paths, key=lambda item: item.as_posix()):
        language = language_for(path)
        if language is not None:
            result.append((path.as_posix(), language))
    return result


def scan_root(root, files=None):
    violations = []
    scanned = 0
    entries = source_files(root) if files is None else files
    for name, language in entries:
        path = root / name
        try:
            text = path.read_text(encoding="utf-8")
        except FileNotFoundError:
            continue
        scanned += 1
        for line, kind, comment in lex_comments(language, text):
            violations.append((name, line, kind, comment))
    return scanned, violations


def self_test():
    cases = [
        ("rust", "// why\nfn a() {}\n", ["rust"]),
        ("rust", "/// what\nfn a() {}\n", ["rust-doc"]),
        ("rust", "/** what\n more */\nfn a() {}\n", ["rust-doc", "rust-doc"]),
        ("rust", '#[doc = "why"]\nfn a() {}\n', ["rust-doc"]),
        ("rust", '#[allow(dead_code, reason = "why")]\nfn a() {}\n', ["rust-doc"]),
        ("rust", '#[allow(dead_code)]\n#[cfg(test)]\nfn a() {}\n', []),
        ("rust", 'fn a() { ("// no", r##"/* no */"##, \'"\', \'x\'); }\n', []),
        ("swift", r'let s = "count \(1 /* why */)"', ["swift"]),
        ("swift", r'let s = #"count \#(1 /* why */)"#', ["swift"]),
        ("swift", r'let s = "\("https://example.test")"', []),
        ("swift", r'let s = "\\(1 /* literal */)"', []),
        ("swift", "// why\nlet x = 1\n", ["swift"]),
        ("swift", "/// what\nlet x = 1\n", ["swift-doc"]),
        ("swift", "/* one /* two */ end */\nlet x = 1\n", ["swift"]),
        ("swift", '#if FIXTURE\n@MainActor let x = "// no"\n#endif\n', []),
        ("python", "x = 1 #! why\n# noqa: F401 because local\n", ["python", "python"]),
        ("python", "# why\nx = 1\n", ["python"]),
        ("python", 'x = "# no"\ny = """# no\n// no"""\n', []),
        ("python", "# type: ignore\nx = 1\n", []),
        ("shell", 'n=$((1 << bits))\n# why\nbits\n', ["shell"]),
        ("shell", "python3 -I - <<'EOF'\n# why\nEOF\n", ["python"]),
        ("shell", "cat <<'PY'\n# text\nPY\n", []),
        ("shell", "s='first\n# text\nlast' # why\n", ["shell"]),
        ("shell", "# shellcheck disable=SC2086 because local\n", ["shell"]),
        ("swift", 'let s = "\\("a\\(1 /* why */)")"', ["swift"]),
        ("swift", 'let s = """\nv \\(1 /* why */)\n"""', ["swift"]),
        ("shell", "bits=3\n(( n = 1 << bits ))\n# why\n", ["shell"]),
        ("shell", "python3 - <<'EOF'\n# why\nEOF\n", ["python"]),
        ("shell", "python3 app.py <<'PY'\n# text\nPY\n", []),
        ("shell", 's="a\nb" # why\n', ["shell"]),
        ("ruby", "x = 1 #! why\n", ["ruby"]),
        ("shell", "# why\necho ok\n", ["shell"]),
        ("shell", "#!/bin/sh\necho '#' \"# no\" ${#x} $#\n", []),
        ("shell", "python3 - <<'PY'\n# why\nx = 1\nPY\n", ["python"]),
        ("lean", "def c : Char := '\"'\n-- why\n", ["lean"]),
        ("lean", "-- why\ndef x := 1\n", ["lean"]),
        ("lean", "/-- what -/\ndef x := 1\n", ["lean-doc"]),
        ("lean", 'def x := "-- no"\n', []),
        ("tla", "\\* why\nx == 1\n", ["tla"]),
        ("tla", "(* what *)\nx == 1\n", ["tla"]),
        ("tla", 'x == "\\\\* no"\n', []),
        ("make", "# why\nall:\n\techo ok\n", ["make"]),
        ("make", "all:\n\techo '# no' # why\n", ["shell"]),
        ("ruby", "# why\nx = 1\n", ["ruby"]),
        ("ruby", 'x = "spka #{version}"\n', []),
        ("xml", "<plist><string><![CDATA[<!-- text -->]]></string></plist>", []),
        ("xml", "<?xml version=\"1.0\"?>\n<!-- why -->\n<plist/>\n", ["xml"]),
    ]
    for language, text, expected in cases:
        actual = [kind for _, kind, _ in lex_comments(language, text)]
        assert actual == expected, (language, text, actual, expected)
    with tempfile.TemporaryDirectory() as folder:
        root = pathlib.Path(folder)
        (root / "LICENSE").write_text("MIT License\n")
        (root / "src").mkdir()
        (root / "src" / "timeline.rs").write_text("// generated\n")
        (root / "vendor").mkdir()
        (root / "vendor" / "dep.rs").write_text("// upstream\n")
        (root / "ok.rs").write_text('#[derive(Default)]\nfn ok() { println!("# no"); }\n')
        scanned, violations = scan_root(root)
        assert scanned == 1 and violations == [], (scanned, violations)
        (root / "bad.swift").write_text("// why\nlet x = 1\n")
        scanned, violations = scan_root(root)
        assert scanned == 2 and violations == [("bad.swift", 1, "swift", "// why")], violations


def main(arguments):
    if arguments == ["--self-test"]:
        self_test()
        print("comments self-test passed")
        return 0
    if arguments:
        root = pathlib.Path(arguments[0])
    else:
        root = pathlib.Path(__file__).resolve().parent.parent
    if not root.is_dir():
        print("comments: expected a source directory", file=sys.stderr)
        return 2
    scanned, violations = scan_root(root)
    if violations:
        for name, line, kind, comment in violations:
            print(f"{name}:{line}: {kind} comment: {comment}", file=sys.stderr)
        print(f"comments: {len(violations)} explanatory or documentation comment lines", file=sys.stderr)
        return 1
    print(f"comments: 0 comment lines in {scanned} source files")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
