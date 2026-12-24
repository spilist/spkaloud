import assert from "node:assert/strict";
import { readdirSync, statSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { ffmpeg, json, output, temporary } from "../tests/Support.ts";

const length = 1_800_000;
const speech = [59, 173, 299, 431, 599, 751, 899, 1077, 1319, 1679];
const flashes = [101, 361, 681, 961, 1521];
const marks = [207, 505, 815, 1200, 1615];
const folder = temporary("listening");
const movie = join(folder, "recording.mp4");
const spka = "target/release/spka";
const [session] = readdirSync("docs/sample").filter((name) => /^\d/.test(name));

function createMovie() {
  const names = (prefix: string) => speech.map((_, index) => `[${prefix}${index}]`).join("");
  const audio = [
    `[1:a]asplit=${speech.length}${names("a")}`,
    ...speech.map((second, index) => `[a${index}]adelay=${second * 1000}:all=1[b${index}]`),
    `${names("b")}[2:a]amix=inputs=${speech.length + 1}:normalize=0,apad=whole_dur=1800[a]`,
  ];
  ffmpeg("-f", "lavfi", "-i", "color=black:s=160x90:r=5:d=1800", "-i", join("docs/sample", session, "recording.mp4"),
    "-f", "lavfi", "-i", "sine=duration=0.25", "-filter_complex", audio.join(";"), "-map", "0:v", "-map", "[a]",
    "-vf", flashes.map((second) => `drawbox=color=white:t=fill:enable='between(n,${5 * second},${5 * second})'`).join(","),
    "-c:v", "libx264", "-ar", "16000", "-c:a", "aac", movie);
}

function createArchive() {
  const analyze = (kind: string, ...args: string[]) => json("target/release/spka-capture", [kind, movie, ...args]);
  const levels = analyze("levels", "1000");
  assert.deepEqual(analyze("levels", "1000"), levels);
  writeFileSync(join(folder, "manifest.json"), JSON.stringify({
    bytes: statSync(movie).size,
    durationMs: length,
    changes: analyze("scan", "0", String(length)),
    microphone: true,
    audio: { seconds: levels },
  }));
  writeFileSync(join(folder, "events.jsonl"), marks.map((second) => `${JSON.stringify({
    ms: second * 1000,
    kind: "annotation",
    markedMs: second * 1000 + 3000,
    untilMs: second * 1000 + 6000,
    text: "Earlier frame",
  })}\n`).join(""));
}

function measure() {
  const times: number[] = [];
  let raw = "";
  for (let round = 0; round < 7; round++) {
    const start = performance.now();
    raw = output(spka, ["moments", folder]);
    times.push(performance.now() - start);
  }
  const result = JSON.parse(raw);
  const moments: { ms: number; signals: string[] }[] = result.moments;
  const sounds: [number, number][] = result.soundMs ?? [];
  console.log("median ms", times.sort((a, b) => a - b)[3].toFixed(2), "bytes", Buffer.byteLength(raw));
  console.log("flash timestamps", flashes.filter((second) =>
    moments.some(({ ms }) => second * 1000 <= ms && ms < second * 1000 + 200)).length);
  assert.deepEqual(moments.filter((row) => row.signals.includes("annotation")).map((row) => row.ms), marks.map((second) => second * 1000));
  console.log("notes", result.annotations);
  assert.deepEqual(result.soundMs, json(spka, ["timeline", folder]).soundMs);
  console.log("sound ranges including tone", sounds.length);

  const plain = new Uint8Array(length).fill(1);
  for (const [start, end] of result.outsideDefaultWindowsMs) plain.fill(0, start, end);
  const extended = plain.slice();
  for (const [start, end] of sounds) extended.fill(1, start, end);
  const clips = (plan: Uint8Array) => speech.map((second) => plan.subarray(second * 1000, second * 1000 + 5000));
  const sum = (plan: Uint8Array) => plan.reduce((total, value) => total + value, 0);
  assert.ok(clips(extended).every((clip) => clip.every(Boolean)));
  assert.ok(!clips(plain).some((clip) => clip.every(Boolean)));
  for (const [name, plan] of [["default", plain], ["with sound", extended]] as const) {
    const inside = (of: Uint8Array) => clips(of).reduce((total, clip) => total + sum(clip), 0);
    console.log(name, "whole clips", clips(plan).filter((clip) => clip.every(Boolean)).length, "planned ms", sum(plan),
      "extra ms outside clips", sum(plan) - sum(plain) - (inside(plan) - inside(plain)));
  }
}

createMovie();
createArchive();
measure();
