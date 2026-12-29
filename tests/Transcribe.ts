import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import { chmodSync, readdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { once } from "node:events";
import { ffmpeg, json, output, rejects, rows, temporary } from "./Support.ts";

const folder = temporary("transcribe");
const cli = resolve("target/release/spka");
const sample = resolve("docs/sample/2026-12-17-06-04-46-633");
const revision = json(cli, ["inspect", sample]).inputRevision;
const a = "a".repeat(64);
const b = "b".repeat(64);

function adapter(name: string, body: string) {
  const path = join(folder, name);
  writeFileSync(path, `#!${process.execPath}\n${body}`, { mode: 0o700 });
  chmodSync(path, 0o700);
  return path;
}

const ready = adapter("ready.cjs", `
const fs = require("fs");
const args = process.argv.slice(2);
if (args[0] === "status") process.exit(0);
if (args[0] === "prepare") { console.log("prepare noise"); process.exit(0); }
if (args[0] !== "run" || !fs.existsSync(args[1])) process.exit(2);
const job = JSON.parse(fs.readFileSync(0, "utf8"));
const wav = fs.readFileSync(args[1]);
const fmt = wav.indexOf(Buffer.from("fmt "));
const rate = fmt >= 0 ? wav.readUInt32LE(fmt + 12) : 0;
const first = { ms: 100, until: 400, digest: "${a}", text: job.cached.includes("${a}") ? null : "rate=" + rate };
const second = { ms: 600, until: 900, digest: "${b}", text: "second" };
console.log(JSON.stringify(first));
console.log(JSON.stringify(second));
`);

const missing = adapter("missing.cjs", `process.exit(42);`);

const malformed = adapter("malformed.cjs", `
if (process.argv[2] === "status" || process.argv[2] === "prepare") process.exit(0);
if (process.argv[2] === "run") console.log(JSON.stringify({ ms: 0, until: 2001, digest: "extra", text: "outside" }));
`);

const crossing = adapter("crossing.cjs", `
if (process.argv[2] === "status" || process.argv[2] === "prepare") process.exit(0);
if (process.argv[2] === "run") console.log(JSON.stringify({ ms: 400, until: 600, digest: "${a}", text: "cross" }));
`);

const flaky = adapter("flaky.cjs", `
if (process.argv[2] === "status" || process.argv[2] === "prepare") process.exit(0);
if (process.argv[2] === "run") {
  console.log(JSON.stringify({ ms: 100, until: 400, digest: "${a}", text: "saved before failure" }));
  process.exit(1);
}
`);

const isolated = adapter("isolated.cjs", `
if (process.argv[2] === "status" || process.argv[2] === "prepare") process.exit(0);
if (process.argv[2] === "run") {
  const clean = !process.env.SECRET && process.cwd() === "/";
  console.log(JSON.stringify({ ms: 0, until: 500, digest: "${a}", text: clean ? "clean" : "leaked" }));
}
`);

const slow = adapter("slow.cjs", `
if (process.argv[2] === "status" || process.argv[2] === "prepare") process.exit(0);
if (process.argv[2] === "run") setTimeout(() => process.exit(0), 10000);
`);

const readyStatus = json(cli, ["transcribe", "--adapter", ready, "--status"]);
assert.equal(readyStatus.status, "ready");
assert.equal(readyStatus.cacheIdentity.length, 64);
assert.equal(json(cli, ["transcribe", "--adapter", missing, "--status"]).status, "missing");
const prepared = json(cli, ["transcribe", "--adapter", ready, "--prepare"]);
assert.equal(prepared.status, "ready");
assert.equal(output(cli, ["transcribe", "--adapter", ready, "--prepare"]).includes("prepare noise"), false);

const full = json(cli, ["transcribe", sample, "--if-revision", revision, 0, 2000, "--adapter", ready]);
assert.equal(full.inputRevision, revision);
assert.equal(full.cacheIdentity, readyStatus.cacheIdentity);
assert.deepEqual(full.segments, [
  { ms: 100, until: 400, digest: a, text: "rate=16000" },
  { ms: 600, until: 900, digest: b, text: "second" },
]);
assert.ok(full.sourceSamples > 0);

const afterBounds = json(cli, ["transcribe", sample, "0", "2000", "--if-revision", revision, "--adapter", ready]);
assert.deepEqual(afterBounds.segments, full.segments);

const later = json(cli, ["transcribe", sample, "--if-revision", revision, 1000, 3000, "--adapter", ready]);
assert.deepEqual(later.segments, [
  { ms: 1100, until: 1400, digest: a, text: "rate=16000" },
  { ms: 1600, until: 1900, digest: b, text: "second" },
]);

const streamed = spawnSync(cli, ["transcribe", sample, "0", "2000", "--adapter", ready, "--job-stdin"], {
  input: JSON.stringify({ boundaries: [500, 1500], cached: [a] }),
  encoding: "utf8",
});
assert.equal(streamed.status, 0, streamed.stderr);
const lines = rows(streamed.stdout);
assert.deepEqual(lines[0], { type: "segment", ms: 100, until: 400, digest: a, text: null });
assert.deepEqual(lines[1], { type: "segment", ms: 600, until: 900, digest: b, text: "second" });
assert.equal(lines[2].type, "complete");
assert.deepEqual(lines[2].result.segments, [
  { ms: 100, until: 400, digest: a, text: null },
  { ms: 600, until: 900, digest: b, text: "second" },
]);
assert.equal(lines[2].result.fromMs, 0);
assert.equal(lines[2].result.toMs, 2000);

const crossingRun = spawnSync(cli, ["transcribe", sample, "0", "2000", "--adapter", crossing, "--job-stdin"], {
  input: JSON.stringify({ boundaries: [500], cached: [] }),
  encoding: "utf8",
});
assert.equal(crossingRun.status, 1);
assert.match(crossingRun.stderr, /crosses an answer boundary/);
assert.equal(crossingRun.stdout, "");

const failed = spawnSync(cli, ["transcribe", sample, "0", "2000", "--adapter", flaky, "--job-stdin"], {
  input: JSON.stringify({ boundaries: [], cached: [] }),
  encoding: "utf8",
});
assert.equal(failed.status, 1);
const partial = rows(failed.stdout);
assert.equal(partial.length, 1);
assert.equal(partial[0].text, "saved before failure");
assert.match(failed.stderr, /adapter failed/);

assert.match(rejects(cli, ["transcribe", sample, "0", "2000", "--adapter", malformed]), /digest/i);
assert.match(rejects(cli, ["transcribe", sample, "0", "2000", "--adapter", "relative.mjs"]), /absolute/i);
assert.match(rejects(cli, ["transcribe", sample, "0", "2000", "--adapter", missing], {}, 42), /--prepare/);
assert.match(rejects(cli, ["transcribe", sample, "0", "2000", "--if-revision", "stale", "--adapter", ready]), /changed/i);
assert.match(rejects(cli, ["transcribe", sample, "--unknown"]), /Unknown option/);

const envResult = json(cli, ["transcribe", sample, "0", "2000", "--adapter", isolated], { SECRET: "leak" });
assert.equal(envResult.segments[0].text, "clean");

const eight = join(folder, "eight.wav");
ffmpeg("-f", "lavfi", "-i", "sine=frequency=440:sample_rate=8000:duration=2", "-c:a", "pcm_s16le", eight);
assert.equal(json(cli, ["transcribe", eight, "--adapter", ready]).segments[0].text, "rate=16000");
const m4a = join(folder, "audio.m4a");
ffmpeg("-f", "lavfi", "-i", "sine=frequency=440:sample_rate=44100:duration=2", "-c:a", "aac", m4a);
assert.equal(json(cli, ["transcribe", m4a, "--adapter", ready]).segments[0].text, "rate=16000");

const baseline = new Set(readdirSync(tmpdir()).filter(name => name.startsWith("spka-transcribe-")));
const child = spawn(cli, ["transcribe", sample, "0", "2000", "--adapter", slow, "--job-stdin"], { stdio: ["pipe", "pipe", "pipe"] as const });
let stderr = "";
child.stderr.setEncoding("utf8");
child.stderr.on("data", (part: Buffer | string) => { stderr += part; });
child.stdin.end(JSON.stringify({ boundaries: [], cached: [] }));
let created = "";
const deadline = Date.now() + 10000;
while (!created && Date.now() < deadline) {
  await new Promise(resolve => setTimeout(resolve, 25));
  created = readdirSync(tmpdir()).find(name => name.startsWith("spka-transcribe-") && !baseline.has(name)) ?? "";
}
assert.ok(created, "private transcription folder was not created");
child.kill("SIGINT");
const [code] = await once(child, "exit", { signal: AbortSignal.timeout(10000) });
assert.equal(code, 130, stderr);
assert.equal(readdirSync(tmpdir()).some(name => name === created), false, "private transcription folder survived cancellation");

const runtime = json(cli, ["--version", "--json"]);
assert.ok(runtime.capabilities.includes("transcribe-adapter"));
assert.ok(runtime.capabilities.includes("transcribe-adapter-v2"));
console.log(output(cli, ["transcribe", "--help"]).split("\n")[0].trim());