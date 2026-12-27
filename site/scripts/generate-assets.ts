import assert from "node:assert/strict";
import { copyFileSync, cpSync, existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from "node:fs";
import { basename, join, resolve } from "node:path";
import { spawnSync } from "node:child_process";
import { ffmpeg, has, json, output, rows, temporary } from "../../tests/Support.ts";

const root = resolve(import.meta.dirname, "../..");
const cli = [process.env.SPKA_CLI, "target/build/spkaloud.app/Contents/MacOS/spka", "target/release/spka"]
  .flatMap((path) => path ? [resolve(root, path)] : []).find(existsSync);
if (!cli) throw new Error("Build spka first (make bundle)");
const spka: string = cli;
const work = temporary("site-assets", join(root, "target"));
const at = (...parts: string[]) => join(work, ...parts);
const media = at("assets/media");
const demo = at("assets/demo");
const session = "2026-12-17-06-04-46-633";
const sample = join(root, "docs/sample", session);
const text = (path: string) => readFileSync(path, "utf8");
process.env.SPKA_HOME = join(root, "docs/sample");
mkdirSync(media, { recursive: true });
mkdirSync(demo);

function save(name: string, ...args: string[]) {
  const reply = output(spka, args);
  writeFileSync(at(name), reply);
  return reply;
}

function scrub(this: unknown, key: string, value: unknown) {
  if (key === "reviewCommand" && Array.isArray(value)) return ["spka", ...value.slice(1)];
  if (key.endsWith("Revision") || (Array.isArray(this) && this[Number(key) - 1] === "--if-revision")) return "LOCAL_INPUT_REVISION";
  return typeof value === "string" ? value.replaceAll(at("assets"), "./site/assets").replaceAll(root, ".") : value;
}

function hostExamples() {
  const actions: Record<string, [string, object]> = {
    "sent": ["request.sent", {}],
    "reply": ["reply.received", {}],
    "apply-v2": ["change.applied", { revision: "v2" }],
    "confirm-v1": ["change.confirmed", { revision: "v1" }],
    "confirm-v2": ["change.confirmed", { revision: "v2" }],
    "fail": ["change.failed", {}],
  };
  const prefixes: Record<string, string[]> = {
    start: [],
    unverified: ["sent"],
    applied: ["sent", "apply-v2"],
    confirmed: ["sent", "apply-v2", "confirm-v2"],
    ambiguous: ["sent", "sent"],
  };
  const folder = at("requests");
  mkdirSync(folder);
  copyFileSync(at("before-session/recording.mp4"), join(folder, "recording.mp4"));
  const events = Object.entries(prefixes).flatMap(([state, prefix]) =>
    (prefix.length ? Object.keys(actions) : ["sent"]).flatMap((key) =>
      [...prefix, key].map((event) => ({ kind: actions[event][0], data: { request: `${state}.${key}`, ...actions[event][1] } }))));
  writeFileSync(join(folder, "events.jsonl"), events.map((event, ms) => `${JSON.stringify({ ms, ...event })}\n`).join(""));
  const report = json(spka, ["events", folder, "--requests"]);
  assert.equal(report.unlinked, 0);
  assert.equal(report.requests.length, 25);
  const examples: Record<string, Record<string, string>> = Object.fromEntries(Object.keys(prefixes).map((state) => [state, {}]));
  for (const { request, status } of report.requests) {
    const [state, action] = request.split(".");
    assert.ok(status in prefixes);
    examples[state][action] = status;
  }
  return examples;
}

output("xcrun", ["swiftc", "-O", "-parse-as-library", "-target", `${output("uname", ["-m"]).trim()}-apple-macosx15.0`,
  join(root, "native/Mark.swift"), join(root, "site/scripts/RenderVideos.swift"), "-o", at("render-videos")]);
output(at("render-videos"), ["--fixed-sample", at("after-session")]);

const version = JSON.parse(save("version.json", "--version", "--json"));
const help = save("help.txt", "--help");
const reviewHelp = save("review-help.txt", "review", "--help");
const inspected = save("inspect.json", "inspect", "latest");
const moments = save("moments.json", "moments", "latest");
const timeline = save("timeline.json", "timeline", "latest");
for (const lang of ["en", "ko"]) {
  const controls = spawnSync(join(root, "target/render-controls"), [lang, work, "-AppleLanguages", `(${lang})`],
    { input: timeline, stdio: ["pipe", "inherit", "inherit"] });
  assert.equal(controls.status, 0, "Could not render the review controls");
}
save("next.txt", "frame", "latest", "2058", at("next.png"));
const around = save("around.json", "around", "latest", "1958");
const incident = JSON.parse(save("incident.json", "around", "latest", "1958", "--out", at("incident")));
const events = save("events.jsonl", "events", "latest", "1800", "2200");
save("overview.json", "overview", "latest", join(demo, "overview.png"));
save("before.txt", "frame", "latest", "1800", join(demo, "before-1800.png"));
save("after.txt", "frame", "latest", "2200", join(demo, "after-2200.png"));
const page = JSON.parse(save("pages.jsonl", "review", "latest", "--all", "--out", at("pages")));
save("clip.json", "clip", "latest", "900", "3600", at("excerpt"));
assert.deepEqual([incident.fromMs, incident.toMs], [458, 3458]);
assert.deepEqual(page.pageMs, [0, 5000]);
assert.equal(basename(page.audio), "voice.wav");
assert.ok(readFileSync(page.sheet).equals(readFileSync(join(demo, "overview.png"))));
assert.deepEqual(rows(text(at("excerpt/events.jsonl"))).map((event) => event.ms), [1058, 1221]);

mkdirSync(at("before-session"));
copyFileSync(join(sample, "events.jsonl"), at("before-session/events.jsonl"));
ffmpeg("-i", join(sample, "recording.mp4"), "-c:v", "copy", "-an", "-movflags", "+faststart", at("before-session/recording.mp4"));
writeFileSync(at("before-session/manifest.json"), `${JSON.stringify({
  ...JSON.parse(text(join(sample, "manifest.json"))),
  microphone: false,
  bytes: statSync(at("before-session/recording.mp4")).size,
})}\n`);
const preview = json(spka, ["compare", at("before-session"), at("after-session"), "--event", "closePreview"]);
const pair = preview.next.slice(0, -1);
process.env.LC_ALL = "C";
const comparison = save("compare.json", ...pair, join(demo, "compare"));
process.env.LC_ALL = "ko_KR.UTF-8";
save("compare.ko.json", ...pair, at("ko"));
delete process.env.LC_ALL;
copyFileSync(at("ko/comparison.html"), join(demo, "compare/comparison.ko.html"));
assert.notEqual(preview.beforeRevision, preview.afterRevision);
for (const name of ["comparison.json", "comparison.html", "comparison.ko.html"]) {
  const path = join(demo, "compare", name);
  writeFileSync(path, text(path)
    .replaceAll(preview.beforeRevision, "SAMPLE_BEFORE")
    .replaceAll(preview.afterRevision, "SAMPLE_AFTER"));
}

has(inspected, `"id":"${session}"`);
has(events, '"closePreview"');
has(comparison, '"alignment":"closePreview"');
has(comparison, '"beforeMs":1958');
has(comparison, '"afterMs":1420');
const english = text(join(demo, "compare/comparison.html"));
const korean = text(join(demo, "compare/comparison.ko.html"));
has(english, 'src="before/1958.png"');
has(english, 'src="after/1420.png"');
has(english, "Position 00:02.338");
has(korean, "녹화 시점 00:01.800");
assert.ok(!english.includes(root) && !korean.includes(root), "A comparison page names a local path");

writeFileSync(join(demo, "cli.json"), `${JSON.stringify({
  version: version.version,
  capabilities: version.capabilities,
  help,
  reviewHelp,
  sample: {
    hostExamples: hostExamples(),
    inspect: JSON.parse(inspected),
    moments: JSON.parse(moments),
    around: JSON.parse(around),
    events: rows(events),
    compareBeforeAfter: JSON.parse(comparison),
  },
}, scrub, 2)}\n`);

output(at("render-videos"), [media, demo, work]);
output(process.execPath, [join(root, "site/scripts/generate-og.ts"), at("assets")]);

const guides = readdirSync(media).filter((name) => name.startsWith("guide-"));
for (const name of guides) copyFileSync(join(media, name), join(root, "docs/media", name));
for (const [from, name] of [[media, "media"], [demo, "demo"]]) {
  cpSync(from, join(root, "site/assets", name), { recursive: true, filter: (path) => !basename(path).startsWith("guide-") });
}
for (const name of ["controls-en.png", "controls-ko.png"]) copyFileSync(at(name), join(root, "docs/media", name));
copyFileSync(join(demo, "overview.png"), join(root, "docs/media/overview.png"));
output("chmod", ["-R", "a+rX", join(root, "site/assets")]);
console.log("Site demo assets generated and verified.");
