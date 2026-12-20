#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CLI="${SPKA_CLI:-$ROOT/target/build/spkaloud.app/Contents/MacOS/spka}"
if [[ ! -x "$CLI" ]]; then
    CLI="$ROOT/target/release/spka"
fi
if [[ ! -x "$CLI" ]]; then
    echo "Build spka first (make bundle)" >&2
    exit 1
fi

ASSETS="$ROOT/site/assets"
TMP="$(mktemp -d "$ROOT/target/site-assets.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

MEDIA="$TMP/assets/media"
DEMO="$TMP/assets/demo"
mkdir -p "$MEDIA" "$DEMO"

xcrun swiftc -O -parse-as-library -target "$(uname -m)-apple-macosx15.0" \
    "$ROOT/native/Mark.swift" "$ROOT/site/scripts/RenderVideos.swift" \
    -o "$TMP/render-videos"

"$TMP/render-videos" --fixed-sample "$TMP/after-session"

export SPKA_HOME="$ROOT/docs/sample"

"$CLI" --version --json > "$TMP/version.json"
"$CLI" --help > "$TMP/help.txt"
"$CLI" review --help > "$TMP/review-help.txt"
"$CLI" inspect latest > "$TMP/inspect.json"
"$CLI" moments latest > "$TMP/moments.json"
"$CLI" timeline latest > "$TMP/timeline.json"
for lang in en ko; do
    "$ROOT/target/render-controls" "$lang" "$TMP" -AppleLanguages "($lang)" < "$TMP/timeline.json"
done
"$CLI" frame latest 2058 "$TMP/next.png"
"$CLI" around latest 1958 > "$TMP/around.json"
"$CLI" around latest 1958 --out "$TMP/incident" > "$TMP/incident.json"
"$CLI" events latest 1800 2200 > "$TMP/events.jsonl"
"$CLI" overview latest "$DEMO/overview.png" > "$TMP/overview.json"
"$CLI" frame latest 1800 "$DEMO/before-1800.png"
"$CLI" frame latest 2200 "$DEMO/after-2200.png"
"$CLI" review latest --all --out "$TMP/pages" > "$TMP/pages.jsonl"
"$CLI" clip latest 900 3600 "$TMP/excerpt" > "$TMP/clip.json"
mkdir -p "$TMP/before-session"
cp "$ROOT/docs/sample/2026-12-17-06-04-46-633/events.jsonl" "$TMP/before-session/events.jsonl"
ffmpeg -nostdin -y -v error \
    -i "$ROOT/docs/sample/2026-12-17-06-04-46-633/recording.mp4" \
    -c:v copy -an -movflags +faststart \
    "$TMP/before-session/recording.mp4"
python3 - "$ROOT/docs/sample/2026-12-17-06-04-46-633/manifest.json" "$TMP/before-session/recording.mp4" "$TMP/before-session/manifest.json" <<'PYTHON'
import json, pathlib, sys
src = json.loads(pathlib.Path(sys.argv[1]).read_text())
src["microphone"] = False
src["bytes"] = pathlib.Path(sys.argv[2]).stat().st_size
pathlib.Path(sys.argv[3]).write_text(json.dumps(src) + "\n")
PYTHON

LC_ALL=C "$CLI" compare "$TMP/before-session" "$TMP/after-session" --event closePreview --out "$DEMO/compare" > "$TMP/compare.json"
LC_ALL=ko_KR.UTF-8 "$CLI" compare "$TMP/before-session" "$TMP/after-session" --event closePreview --out "$TMP/ko" > /dev/null
cp "$TMP/ko/comparison.html" "$DEMO/compare/comparison.ko.html"

grep -q '"id":"2026-12-17-06-04-46-633"' "$TMP/inspect.json"
grep -q '"closePreview"' "$TMP/events.jsonl"
grep -q '"alignment":"closePreview"' "$TMP/compare.json"
grep -q '"beforeMs":1958' "$TMP/compare.json"
grep -q '"afterMs":1420' "$TMP/compare.json"
grep -q 'src="before/1958.png"' "$DEMO/compare/comparison.html"
grep -q 'src="after/1420.png"' "$DEMO/compare/comparison.html"
grep -Fq 'Position 00:02.300' "$DEMO/compare/comparison.html"
grep -Fq '녹화 시점 00:01.800' "$DEMO/compare/comparison.ko.html"
if grep -Fq "$ROOT" "$DEMO/compare/"*.html; then
    echo "Unexpected absolute path leaked into comparison.html" >&2
    exit 1
fi

python3 - "$TMP" "$DEMO/cli.json" "$ROOT" "$CLI" <<'PYTHON'
import json, pathlib, shutil, subprocess, sys
tmp = pathlib.Path(sys.argv[1])
out = pathlib.Path(sys.argv[2])
root = sys.argv[3]
def scrub(value):
    if isinstance(value, str):
        return value.replace(str(tmp / "assets"), "./site/assets").replace(root, ".")
    if isinstance(value, list):
        return [scrub(v) for v in value]
    if isinstance(value, dict):
        return {k: "LOCAL_INPUT_REVISION" if k == "inputRevision" else scrub(v) for k, v in value.items()}
    return value
version_info = json.loads((tmp / "version.json").read_text())
incident = json.loads((tmp / "incident.json").read_text())
assert (incident["fromMs"], incident["toMs"]) == (458, 3458)
page = json.loads((tmp / "pages.jsonl").read_text())
assert page["pageMs"] == [0, 5000]
assert pathlib.Path(page["audio"]).name == "voice.wav"
assert pathlib.Path(page["sheet"]).read_bytes() == (out.parent / "overview.png").read_bytes()
events = (tmp / "excerpt" / "events.jsonl").read_text().splitlines()
assert [json.loads(line)["ms"] for line in events] == [1058, 1221]
def host_examples():
    actions = {
        "sent": ("request.sent", {}),
        "reply": ("reply.received", {}),
        "apply-v2": ("change.applied", {"revision": "v2"}),
        "confirm-v1": ("change.confirmed", {"revision": "v1"}),
        "confirm-v2": ("change.confirmed", {"revision": "v2"}),
        "fail": ("change.failed", {}),
    }
    prefixes = {
        "start": [],
        "unverified": ["sent"],
        "applied": ["sent", "apply-v2"],
        "confirmed": ["sent", "apply-v2", "confirm-v2"],
        "ambiguous": ["sent", "sent"],
    }
    folder = tmp / "requests"
    folder.mkdir()
    shutil.copyfile(tmp / "before-session/recording.mp4", folder / "recording.mp4")
    rows = []
    for state, prefix in prefixes.items():
        for key in actions if prefix else ["sent"]:
            for event in [*prefix, key]:
                kind, data = actions[event]
                rows.append(json.dumps(dict(ms=len(rows), kind=kind, data=dict(request=f"{state}.{key}", **data))))
    (folder / "events.jsonl").write_text("\n".join(rows) + "\n")
    report = json.loads(subprocess.check_output([sys.argv[4], "events", folder, "--requests"]))
    assert report["unlinked"] == 0 and len(report["requests"]) == 25
    examples = {state: {} for state in prefixes}
    for result in report["requests"]:
        state, action = result["request"].split(".")
        assert result["status"] in prefixes
        examples[state][action] = result["status"]
    return examples

cli_doc = {
    "version": version_info["version"],
    "capabilities": version_info["capabilities"],
    "help": (tmp / "help.txt").read_text(),
    "reviewHelp": (tmp / "review-help.txt").read_text(),
    "sample": {
        "hostExamples": host_examples(),
        "inspect": scrub(json.loads((tmp / "inspect.json").read_text())),
        "moments": scrub(json.loads((tmp / "moments.json").read_text())),
        "around": scrub(json.loads((tmp / "around.json").read_text())),
        "events": [json.loads(line) for line in (tmp / "events.jsonl").read_text().splitlines() if line.strip()],
        "compareBeforeAfter": scrub(json.loads((tmp / "compare.json").read_text())),
    },
}
out.write_text(json.dumps(cli_doc, indent=2) + "\n")
PYTHON

"$TMP/render-videos" "$MEDIA" "$DEMO" "$TMP"

node "$ROOT/site/scripts/generate-og.ts" "$TMP/assets"

mkdir -p "$ASSETS"
mv "$MEDIA"/guide-* "$ROOT/docs/media/"
cp -R "$MEDIA" "$DEMO" "$ASSETS/"
cp "$TMP/controls-en.png" "$TMP/controls-ko.png" "$ROOT/docs/media/"

cp "$DEMO/overview.png" "$ROOT/docs/media/overview.png"
chmod -R a+rX "$ASSETS"
du -sh "$ASSETS"
echo "Site demo assets generated and verified."
