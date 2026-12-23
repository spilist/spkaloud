import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { extname } from "node:path";

const double = /"(?:\\[\s\S]|[^"\\])*"/;
const single = /'[^'\n]*'/;
const languages: Record<string, [RegExp[], RegExp]> = {
  ".lean": [[/r(#+)"[\s\S]*?"\1/, double, /'(?:\\[^']+|[^'\\])'/], /--|\/-/],
  ".tla": [[double], /\\\*|\(\*/],
  ".cfg": [[double], /\\\*|\(\*/],
  ".toml": [[double, single], /#/],
  "Makefile": [[double, single], /(?<!\S)#/],
};

const patterns = Object.keys(languages).map((name) => name.startsWith(".") ? `*${name}` : name);
const list = ["ls-files", "-z", "--cached", "--others", "--exclude-standard"];
const files = execFileSync("git", [...list, ...patterns], { encoding: "utf8" }).split("\0").filter(existsSync);
const scripts = execFileSync("git", [...list, "*.py", "*.sh"], { encoding: "utf8" }).split("\0").filter(existsSync);
const problems = scripts.map((file) => `${file} should be TypeScript or Rust`);
for (const file of files) {
  const [strings, comment] = languages[extname(file) || file];
  const token = new RegExp([...strings.map((pattern) => pattern.source), `(?<comment>${comment.source})`].join("|"), "g");
  const source = readFileSync(file, "utf8");
  for (const match of source.matchAll(token)) {
    if (match.groups?.comment) problems.push(`${file}:${source.slice(0, match.index).split("\n").length} has a source comment`);
  }
}
if (problems.length) {
  console.error(problems.join("\n"));
  process.exitCode = 1;
}
