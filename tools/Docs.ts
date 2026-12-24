import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";

const records = "docs/records/";
const month = "(?:January|February|March|April|May|June|July|August|September|October|November|December)";
const date = new RegExp(
  String.raw`\b20\d\d[-./]\d\d?[-./]\d\d?\b(?!-\d\d-)|\b${month} \d\d?\b|\b\d\d? ${month}\b|\b${month},? 20\d\d\b|\d\d?월 ?\d\d?일|20\d\d년`,
);

const prose = (source: string) => source.replace(/^```[\s\S]*?^```/gm, (block) => block.replace(/[^\n]/g, ""));

function anchors(path: string) {
  const counts = new Map<string, number>();
  return new Set([...prose(readFileSync(path, "utf8")).matchAll(/^#{1,6} (.+)$/gm)].map(([, heading]) => {
    const name = heading.trim().toLowerCase()
      .replace(/\[([^\]]*)\]\([^)]*\)/g, "$1")
      .replace(/[^\p{L}\p{N}\p{M}\s_-]/gu, "")
      .replace(/\s/g, "-");
    const count = counts.get(name) ?? 0;
    counts.set(name, count + 1);
    return count ? `${name}-${count}` : name;
  }));
}

const problems: string[] = [];
const files = execFileSync("git", ["ls-files", "-z", "--cached", "--others", "--exclude-standard", "*.md"], { encoding: "utf8" });
for (const file of files.split("\0").filter(existsSync)) {
  const source = readFileSync(file, "utf8");
  for (const [index, line] of source.split("\n").entries()) {
    const found = file.startsWith(records) ? null : date.exec(line);
    if (found) problems.push(`${file}:${index + 1} has a date (${found[0]}). Say what is true now, or move it to ${records}`);
  }
  for (const [index, line] of prose(source).split("\n").entries()) {
    for (const [, bracketed, plain] of line.matchAll(/\]\((?:<([^>]+)>|([^)\s]+))\)/g)) {
      const [link, anchor] = (bracketed ?? plain).split("#");
      if (!anchor || link.includes(":") || (link && !link.endsWith(".md"))) continue;
      const page = link ? join(dirname(file), decodeURIComponent(link)) : file;
      if (existsSync(page) && !anchors(page).has(decodeURIComponent(anchor))) {
        problems.push(`${file}:${index + 1} links to a missing heading: ${link}#${anchor}`);
      }
    }
  }
}
if (problems.length) {
  console.error(problems.join("\n"));
  process.exitCode = 1;
}
