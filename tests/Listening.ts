import assert from "node:assert/strict";
import { mkdirSync, statSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { ffmpeg, json, output, rows, temporary } from "./Support.ts";

const cli = resolve("target/test/spka");
const home = temporary("listening");
Object.assign(process.env, { SPKA_HOME: home, SPKA_TEST_OWNER: String(process.pid) });

function checkSoundGaps() {
  const folder = join(home, "player");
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
  assert.ok(json(cli, ["around", folder, "500"]).recordingGapLocationUnknown);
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
  assert.deepEqual(json(cli, ["around", folder, "1350", "1100", "1999"]).captureGapsMs, narrow.captureGapsMs);
  assert.equal(narrow.soundMs, null);
  assert.deepEqual(narrow.moments, []);
}

checkSoundGaps();
console.log(output("target/test/menu-flow", ["--listening"]).trim());
