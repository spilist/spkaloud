import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import type { ChildProcess, StdioOptions } from "node:child_process";
import { once } from "node:events";
import { appendFileSync, closeSync, existsSync, mkdirSync, openSync, readFileSync, readdirSync, realpathSync, renameSync, statSync, writeFileSync } from "node:fs";
import { createConnection } from "node:net";
import { basename, join, relative, resolve } from "node:path";
import { createInterface } from "node:readline";
import { setTimeout as delay } from "node:timers/promises";
import { ffmpeg, has, json, output, probe, rejects, rows, temporary } from "./Support.ts";
import type { Env } from "./Support.ts";

const cli = resolve("target/test/spka");
const release = resolve("target/release/spka");
const home = temporary("sessions", process.env.TEST_HOME);
const at = (...parts: string[]) => join(home, ...parts);
const text = (path: string) => readFileSync(path, "utf8");
const lines = (path: string) => text(path).split("\n").length - 1;
const replies = at(".owner-output");
const sessions = () => readdirSync(home).filter((name) => /^\d/.test(name)).sort();
Object.assign(process.env, {
  SPKA_TEST_OWNER: String(process.pid),
  FIXTURE: resolve("target/input.mov"),
  SPKA_HOME: home,
});

const exits = new Map<ChildProcess, Promise<number | null>>();

function capture(args: string[], stdio: StdioOptions, env: Env = {}) {
  const owner = spawn(cli, ["start", ...args], { env: { ...process.env, ...env }, stdio });
  exits.set(owner, once(owner, "exit").then(([code]) => code));
  return owner;
}

async function start(env: Env = {}) {
  const log = openSync(replies, "w");
  const owner = capture(["--display", "main"], ["ignore", log, "inherit"], env);
  closeSync(log);
  const deadline = performance.now() + 60_000;
  while (!existsSync(at(".control"))) {
    assert.ok(owner.exitCode === null && performance.now() < deadline, "Recording did not start");
    await delay(20);
  }
  return owner;
}

async function checkHostLoss() {
  const folder = realpathSync(temporary("host"));
  const env = { SPKA_HOME: folder };
  const args = ["--window", "123", "--stop-on-stdin-eof"];
  assert.deepEqual(json(cli, ["start", ...args], env), { cancelled: true });
  assert.deepEqual(readdirSync(folder), []);
  const owner = capture(args, ["pipe", "pipe", "pipe"], env);
  const reader = createInterface({ input: owner.stdout! });
  const [line] = await once(reader, "line");
  const { id } = JSON.parse(line);
  reader.close();
  owner.stdout!.destroy();
  owner.stderr!.destroy();
  assert.equal(json(cli, ["event", id, "slide", "{}"], env).session, id);
  owner.stdin!.end();
  assert.equal(await exits.get(owner), 0);
  const result = json(cli, ["inspect", id], env);
  assert.equal(result.id, id);
  assert.ok(result.durationMs > 0);
  assert.equal(result.events.host, 1);
  assert.ok(!existsSync(join(folder, ".control")));
}

async function splitStatus() {
  const socket = createConnection({ path: relative(".", at(".control")), allowHalfOpen: true });
  let reply = "";
  socket.setEncoding("utf8").on("data", (part) => { reply += part; });
  const closed = once(socket, "end");
  await once(socket, "connect");
  await new Promise((resolve) => socket.write('"sta', resolve));
  await delay(80);
  socket.end('tus"');
  await closed;
  return reply;
}

async function checkSavedNote() {
  const gate = at(".note");
  const owner = await start({ NOTE_GATE: gate });
  if (process.env.TEST_HOLD) await exits.get(owner);
  rejects(cli, ["start"]);
  let status = "";
  for (let tries = 0; tries < 20 && !status; tries++) status = await splitStatus().catch(() => "");
  has(status, "elapsedMs");
  const [id] = sessions();
  assert.match(id, /^\d{4}(-\d{2}){5}-\d{3}$/);
  has(output(cli, ["status"]), id, '"input":"off"');
  output(cli, ["event", id, "view", '{"id":"s2"}']);
  rejects(cli, ["annotate", "stale"]);
  has(output(cli, ["annotate", id]), '"annotation":"accepted"', '"request":1');
  rejects(cli, ["annotate", id]);
  writeFileSync(gate, "");
  rejects(cli, ["stop"]);
  const stopped = json(cli, ["stop", id]);
  assert.equal(await exits.get(owner), 0);
  has(text(replies), '"annotation":"saved"', '"request":1', '"savedAnnotationMs":1250');

  const inspected = json(cli, ["inspect", "latest"]);
  assert.equal(inspected.id, id);
  assert.equal(inspected.peakDbFS, -18);
  assert.equal(inspected.events.host, 1);
  assert.match(stopped.inputRevision, /^[0-9a-f]{64}$/);
  assert.equal(inspected.inputRevision, stopped.inputRevision);
  const recent = json(cli, ["recent"]).recent.find((row: { id: string }) => row.id === id);
  assert.equal(recent.inputRevision, inspected.inputRevision);
  assert.equal(rows(text(replies)).at(-1).inputRevision, stopped.inputRevision);
  assert.ok(!("inputRevision" in JSON.parse(text(at(id, "manifest.json")))));
  has(output(cli, ["events", id, "0", "5000"]), "s2");
  assert.equal(lines(at(id, "events.jsonl")), 2);
  has(output(cli, ["moments", id]), "annotation", '"sampled":true');
  has(output(cli, ["around", id, "1250"]), '"untilMs"', '"markedMs":2000', '"fromMs":0');
  return id;
}

function checkMarkedRegions(id: string) {
  const cut = at("cut");
  output(cli, ["clip", id, "1000", "2000", cut]);
  appendFileSync(join(cut, "events.jsonl"), '{"kind":"annotation","ms":250,"markedMs":500,"untilMs":580,"rect":[0,0,0.25,0.25]}\n');
  has(output(cli, ["around", cut, "250", "--out", at("marked")]),
    '"markedMs":1000', '"ms":250,"rect":[0.25,0.2,0.5,0.6],"source":"userNote","text":"여기"');
  assert.deepEqual(probe(at("marked/region-1.png"), "stream=width,height"), ["320,216"]);
  assert.deepEqual(probe(at("marked/region-2.png"), "stream=width,height"), ["160,90"]);
  has(output(cli, ["compare", cut, cut, "250", "250", "--out", at("marked-pair")]), "comparison.html");
  const page = text(at("marked-pair/comparison.html"));
  has(page, 'src="before/region-1.png"');
  has(page, 'src="after/region-2.png"');
  assert.ok(!page.includes("여기") && !page.includes(home));
}

function checkMovie(id: string) {
  const movie = at(id, "recording.mp4");
  const tracks = probe(movie, "stream=codec_name,duration").join("\n");
  has(tracks, /^hevc,5/);
  has(tracks, /^aac,5/);
  has(probe(movie, "format_tags=major_brand").join("\n"), /^(mp4[12]|iso[m0-9])/);
  const starts = probe(movie, "stream=start_time").map(Number);
  assert.equal(starts.length, 2);
  assert.ok(starts[0] === 0 && starts[1] >= 0 && starts[1] < 0.01, `${starts}`);
  output(release, ["frame", id, "4900", at("end.png")]);
  assert.ok(statSync(at("end.png")).size);
  rejects(release, ["frame", id, "0", at("end.png")]);
}

async function checkCancelledNote(first: string) {
  const owner = await start({ CANCEL_NOTE: "1" });
  const { id } = json(cli, ["status"]);
  has(output(cli, ["annotate", id]), '"annotation":"accepted"');
  rejects(cli, ["event", first, "view", "{}"]);
  rejects(cli, ["stop", first]);
  owner.kill("SIGINT");
  assert.equal(await exits.get(owner), 0);
  const log = text(replies);
  has(log, '"annotation":"cancelled"', '"request":1');
  assert.ok(!log.includes("savedAnnotationMs"));
  const events = at(id, "events.jsonl");
  assert.ok(!existsSync(events) || !statSync(events).size);
  assert.equal(output(cli, ["list"]).split("\n").filter((line) => line.includes("durationMs")).length, 2);
}

function checkCancelledStart() {
  rejects(cli, ["start", "--app", "org.example.synthetic", "--window", "1"]);
  rejects(cli, ["start", "--pick", "unknown"]);
  const before = readdirSync(home);
  for (const scope of ["app", "region"]) has(output(cli, ["start", "--pick", scope], { CANCEL: "1" }), "cancelled");
  has(output(cli, ["start", "--pick", "app"], { CANCEL_START: "1" }), "cancelled");
  rejects(cli, ["start", "--pick", "region"], { DISPLAY_CHANGE: "1" }, 22);
  assert.deepEqual(readdirSync(home), before);
}

function checkActions() {
  has(output(cli, ["start", "--pick", "window"], { SPKA_DEBUG: "1", SPKA_METER: "1", ACTIONS: "1", SYSTEM_STOP: "1" }), "durationMs");
  const folder = at(sessions().at(-1)!);
  const events = text(join(folder, "events.jsonl"));
  const diagnostics = text(join(folder, "diagnostics.jsonl"));
  assert.equal(lines(join(folder, "events.jsonl")), 3);
  has(diagnostics, '"received":5', '"savedPointer":1');
  assert.doesNotMatch(diagnostics, /secret|undo|typing|"x"|"y"/);
  has(events, '"action":"undo"');
  assert.doesNotMatch(events, /secret|other/);
  has(output(cli, ["inspect", "latest"]), '"pointer":1', '"commandsOrTyping":2');
  has(output(release, ["moments", "latest"]), '"source":"index"', "undo");
  appendFileSync(join(folder, "events.jsonl"), "{}\n");
  has(output(cli, ["inspect", "latest"]), "checkEventLog");
  rejects(cli, ["events", "latest"]);
}

function checkSoundGaps() {
  const folder = at("player");
  const movie = join(folder, "recording.mp4");
  mkdirSync(folder);
  const gray = (seconds: number) => ["-f", "lavfi", "-i", `color=gray:s=160x90:r=10:d=${seconds}`];
  const silence = (seconds: number) => ["-f", "lavfi", "-i", `anullsrc=channel_layout=mono:sample_rate=16000:d=${seconds}`];
  ffmpeg(...gray(181), ...silence(181), "-c:v", "libx264", "-c:a", "aac", movie);
  ffmpeg("-i", movie, "-an", "-c:v", "copy", join(folder, "noaudio.mp4"));
  ffmpeg(...gray(1), "-itsoffset", "0.25", ...silence(0.5), "-c:v", "libx264", "-c:a", "pcm_s16le", join(folder, "partial.mov"));

  const write = (audio: object) => writeFileSync(join(folder, "manifest.json"),
    JSON.stringify({ durationMs: 181000, bytes: statSync(movie).size, changes: [], microphone: true, peakDbFS: -3, audio }));
  const moments = (from: number, to: number) => json(cli, ["moments", folder, String(from), String(to)]);
  write({ gapMs: 600 });
  const unknown = moments(0, 1000);
  assert.equal(unknown.captureGapsMs, null);
  assert.ok(unknown.recordingGapLocationUnknown);
  write({ gapsMs: [[61000, 63000], [57000, 61500]] });
  assert.deepEqual(rows(output(cli, ["review", folder, "--all"])).map((page) => page.captureGapsMs),
    [[[57000, 62000]], [[58000, 63000]], [], []]);
  write({ seconds: [-4, -3, -100, -4, -3, ...Array(176).fill(-100)], gapsMs: [[1020, 1400]], gapMs: 380 });
  const wide = moments(1, 4500);
  assert.deepEqual(wide.captureGapsMs, [[1020, 1400]]);
  assert.deepEqual(wide.soundMs, [[1000, 1020], [1400, 2000], [3000, 4000]]);
  assert.deepEqual(wide.moments.map((cue: { ms: number }) => cue.ms), [1000, 1400, 3000]);
  const narrow = moments(1100, 1999);
  assert.deepEqual(narrow.captureGapsMs, [[1100, 1400]]);
  assert.equal(narrow.soundMs, null);
  assert.deepEqual(narrow.moments, []);
}

async function checkFailure(first: string) {
  const silent = at(sessions().at(-1)!);
  const id = basename(silent);
  assert.deepEqual(probe(join(silent, "recording.mp4"), "stream=codec_name"), ["hevc"]);
  assert.ok(!existsSync(join(silent, "diagnostics.jsonl")));
  const last = output(cli, ["latest"]);
  has(last, id);
  process.env.FAIL = "1";
  const owner = await start();
  rejects(cli, ["event", first, "view", "{}"]);
  rejects(cli, ["stop", first]);
  owner.kill("SIGINT");
  assert.notEqual(await exits.get(owner), 0);
  has(output(cli, ["list"]), '"incomplete":true');
  assert.equal(output(cli, ["latest"]), last);
  renameSync(join(silent, "recording.mp4"), join(silent, "moved.mp4"));
  rejects(cli, ["inspect", id]);
  has(output(cli, ["list"]), id, "incomplete");
  assert.notEqual(output(cli, ["latest"]), last);
  renameSync(join(silent, "moved.mp4"), join(silent, "recording.mp4"));
}

ffmpeg("-f", "lavfi", "-i", "testsrc2=size=640x360:rate=10", "-f", "lavfi", "-i", "sine=frequency=440:sample_rate=48000",
  "-t", "5", "-c:v", "libx264", "-c:a", "pcm_s16le", process.env.FIXTURE!);
if (!process.env.TEST_HOLD) await checkHostLoss();
const first = await checkSavedNote();
checkMarkedRegions(first);
checkMovie(first);
await checkCancelledNote(first);
checkCancelledStart();
checkActions();
checkSoundGaps();
console.log(output("target/test/menu-flow", []).trim());
await checkFailure(first);
console.log(output("target/test/menu-flow", [], { REOPEN: "1", MIC_DENIED: "1", NO_PERMISSION: "1" }).trim());
