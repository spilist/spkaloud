import assert from "node:assert/strict";
import { copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, statSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs";
import { basename, join, resolve } from "node:path";
import { bytes, diagnostics, ffmpeg, has, json, output, probe, rejects, rows, temporary } from "./Support.ts";
import type { Env } from "./Support.ts";

const out = temporary("review");
const at = (...parts: string[]) => join(out, ...parts);
const spka = resolve("target/release/spka");
const text = (path: string) => readFileSync(path, "utf8");
const sample = resolve("docs/sample");
process.env.SPKA_HOME = sample;

function checkHandoff() {
  const cli = resolve("target/build/spkaloud.app/Contents/MacOS/spka");
  const link = at("host cli");
  symlinkSync(cli, link);
  const runtime = json(link, ["--version", "--json"]);
  assert.equal(runtime.executable, cli);
  assert.equal(runtime.home, sample);
  assert.ok(runtime.capabilities.includes("stop-on-stdin-eof"));
  assert.ok(runtime.capabilities.includes("open-if-revision"));
  assert.ok(runtime.capabilities.includes("compare-if-revision"));
  assert.ok(runtime.capabilities.includes("compare-manifest-revisions"));
  assert.equal(runtime.build.length, 64);
  const record = json(link, ["inspect", "latest"]);
  assert.equal(record.events.host, 3);
  assert.deepEqual(record.notes, []);
  const { recent } = json(link, ["recent"]);
  assert.equal(recent.length, 1);
  assert.equal(recent[0].id, record.id);
  assert.equal(recent[0].bytes, record.bytes);
  assert.equal(record.bytes, statSync(record.video).size);
  unlinkSync(link);
  const env: Env = { PATH: "/usr/bin:/bin", SPKA_HOME: at("wrong home") };
  const [command, ...args] = record.reviewCommand;
  const directory = at("host pages");
  const guard = ["--if-revision", record.inputRevision, "--all", "--out"];
  const page = json(command, [...args, "--out", directory], env, out);
  const resume = json(command, ["review", record.id, ...guard, directory]);
  assert.equal(resume.reused, true);
  assert.equal(resume.manifest, page.manifest);
  assert.equal(resume.source.id, undefined);
  const named = at("named pages");
  const first = json(command, ["review", record.id, ...guard, named]);
  const next = json(command, ["review", args[1], ...guard, named], env, out);
  assert.equal(next.reused, true);
  assert.equal(next.manifest, first.manifest);
  assert.equal(next.source.id, record.id);
  const source = join(named, "source.json");
  writeFileSync(source, JSON.stringify({ ...next.source, id: "2000-01-01-00-00-00-000" }));
  has(rejects(command, ["review", args[1], ...guard, named], env, 1, out), "another recording");
  assert.equal(basename(page.id), record.id);
  assert.equal(page.next, null);
  assert.ok(statSync(page.audio).isFile() && statSync(page.sheet).isFile());
  assert.equal(json(cli, ["inspect", record.video]).reviewCommand[2], record.video);
  assert.equal(json(cli, ["--version", "--json"], env).build, runtime.build);
}

function writeHostEvents(file: string) {
  const guide = text("docs/HostEvents.md");
  const command = JSON.parse(guide.split("\n").find((line) => line.trim().startsWith('["event",'))!);
  const [, kind, payload] = guide.match(/\.args\(\["event", session, "([^"]+)", r#"(.*?)"#/)!;
  assert.deepEqual(command.slice(2), [kind, payload]);
  const data = JSON.parse(payload);
  const { request } = data;
  const event = (ms: number, name: string, fields: object) => ({ kind: name, ms, data: fields });
  writeFileSync(file, [
    event(10, "request.sent", { request: "a" }),
    event(20, "reply.received", { request: "a" }),
    event(30, "request.sent", { request }),
    event(40, kind, data),
    event(50, "change.confirmed", { request, revision: "v1" }),
    event(60000, "change.confirmed", data),
    event(60100, "annotation", { request: "irrelevant", text: "hidden payload" }),
    { kind: "annotation", ms: 60000, markedMs: 60001, untilMs: 64000, text: "Boundary" },
    { kind: "annotation", ms: 32793, markedMs: 32900, untilMs: 57445, text: "Shortcut", rect: [0, 0, 1, 1] },
  ].map((row) => `${JSON.stringify(row)}\n`).join(""));
}

function checkPages() {
  const input = at("review");
  mkdirSync(input);
  ffmpeg("-f", "lavfi", "-i", "color=black:s=320x180:d=65:r=2", "-itsoffset", "2", "-f", "lavfi", "-i",
    "sine=sample_rate=44100:duration=16", "-c:v", "libx264", "-c:a", "aac", at("review/recording.mp4"));
  writeHostEvents(at("review/events.jsonl"));

  const near = json(spka, ["around", input, "--crop", "0,0,5000,5000", "33000"]);
  assert.equal(near.actionCount, null);
  assert.equal(near.ms, 33000);
  assert.equal(near.toMs, 34500);
  assert.equal(near.actions[0].source, "userNote");
  assert.equal(near.actions[0].untilMs, 57445);
  assert.equal(near.annotations.length, 1);
  const [link] = near.annotations;
  assert.deepEqual(near.next, link.exact);
  assert.deepEqual(link.context.slice(-5), ["0", "65000", "--all", "--out", "NEW_DIR"]);
  const exact = json(spka, link.exact);
  assert.equal(exact.ms, 32793);
  assert.equal(exact.toMs, 58945);
  assert.deepEqual(exact.next, link.context);
  assert.deepEqual(exact.frames.at(-1).slice(2, 5), ["--crop", "0,0,5000,5000", "57745"]);
  const direct = at("links");
  mkdirSync(direct);
  output(spka, exact.frames.at(-1), {}, direct);
  assert.deepEqual(probe(join(direct, "57745.png"), "stream=width,height"), ["160,90"]);
  const voice = json(spka, ["around", input, "4000", "3500", "4500"]);
  assert.equal(json(spka, voice.audio, {}, direct).durationMs, 1000);
  assert.deepEqual(probe(join(direct, "voice.wav"), "stream=duration"), ["1.000000"]);
  const bound = json(spka, ["around", input, "33000", "32000", "35000"]);
  assert.deepEqual(bound.annotations[0].context.slice(-5, -3), ["32000", "35000"]);
  assert.ok(bound.actions[0].truncated);
  const held = json(spka, ["around", input, "--crop", "0,0,5000,5000", "45000"]);
  assert.deepEqual(held.annotations, [link]);
  assert.deepEqual([held.fromMs, held.toMs, held.eventCount], [43500, 46500, 0]);
  assert.doesNotMatch(JSON.stringify(held), /Shortcut/);
  const incident = json(spka, ["around", input, "--crop", "0,0,5000,5000", "45000", "--out", at("held")]);
  assert.deepEqual(incident.annotations, [link]);
  assert.equal(incident.sourceSamples, 0);
  assert.deepEqual(incident.paddedMs, [[43500, 46500]]);
  assert.equal(incident.audio, null);
  assert.ok(!existsSync(at("held/voice.wav")));
  assert.doesNotMatch(text(at("held/evidence.json")), /Shortcut|32793|57445|annotations/);
  assert.deepEqual(probe(at("held/45000.png"), "stream=width,height"), ["160,90"]);
  const pair = json(spka, ["compare", input, input, "2000", "45000", "--out", at("gaps")], { LC_ALL: "ko_KR.UTF-8" });
  const side = JSON.parse(text(at("gaps/before/evidence.json")));
  assert.ok(side.sourceSamples > 0);
  assert.equal(side.paddedMs[0][0], 500);
  assert.deepEqual(probe(at("gaps/before/voice.wav"), "stream=sample_rate,duration"), ["44100,3.000000"]);
  has(text(pair.page), "오디오 누락", "00:43.500 – 00:46.500", "before/voice.wav");
  assert.ok(!text(pair.page).includes("after/voice.wav"));
  const noSamples = text(pair.page).split('id="after-timing"')[1];
  assert.ok(noSamples);
  assert.ok(!noSamples.includes('class="cue"'));
  has(text(pair.page), "이 화면은 재생 00:01.500 지점");
  const limited = json(spka, ["around", input, "45000", "32000", "50000"]);
  assert.equal(limited.annotations[0].untilMs, 50000);
  assert.deepEqual(limited.next, limited.annotations[0].exact);
  assert.deepEqual(limited.next.slice(-3), ["32793", "32000", "50000"]);
  assert.deepEqual(json(spka, ["around", input, "45000", "40000", "50000"]).annotations, []);
  assert.deepEqual(json(spka, ["around", input, "57445"]).annotations, []);

  has(output(spka, ["events", input, "0", "60", "--requests"]), '"status":"unverified"', '"status":"applied"');
  const report = json(spka, ["events", input, "--requests"]);
  const pages = rows(output(spka, ["review", input, "--all", "--out", at("pages")], { LC_ALL: "C" }));
  const compact = json(spka, ["review", input, "--flac", "--out", at("pages")]);
  assert.equal(pages.length, 2);
  const [first, second] = pages;
  assert.deepEqual(first.pageMs, [0, 60000]);
  assert.deepEqual(second.pageMs, [60000, 65000]);
  assert.equal(first.paddedMs[0][0], 0);
  assert.ok(first.paddedMs[0][1] > 1900 && first.paddedMs[0][1] <= 2000);
  assert.equal(second.audio, null);
  assert.equal(second.sourceSamples, 0);
  assert.deepEqual(second.paddedMs, [second.contextMs]);
  assert.ok(compact.audio.endsWith("/voice.flac"));
  assert.equal(compact.next.at(-3), "--flac");
  assert.deepEqual(compact.paddedMs, first.paddedMs);
  assert.equal(compact.sourceSamples, first.sourceSamples);
  const wav = readFileSync(first.audio);
  assert.equal(wav.readUInt32LE(wav.indexOf("fmt ") + 12), 16000);
  const start = wav.indexOf("data") + 8;
  const pcm = wav.subarray(start, start + wav.readUInt32LE(start - 4));
  assert.equal(pcm.length, 62 * 16000 * 2);
  assert.ok(pcm.some(Boolean));
  assert.ok(pcm.equals(bytes("ffmpeg", ["-v", "error", "-i", compact.audio, "-f", "s16le", "-"])));
  assert.ok(new Set(second.timeline.cell).size < second.timeline.cell.length);
  assert.ok(!("hostReport" in first));
  assert.deepEqual(second.hostReport, report);
  assert.deepEqual(report.requests.map((row: { status: string }) => row.status), ["unverified", "confirmed"]);
  assert.deepEqual(pages.flatMap((page) => page.userNotes.map((note: { text: string }) => note.text)), ["Shortcut", "Boundary"]);
  assert.ok(!JSON.stringify(pages).includes("hidden payload"));
  assert.ok(!("userNotes" in compact));
  assert.ok(first.next.includes("--all"));
  const inspection = json(spka, ["inspect", input]);
  const revision = inspection.inputRevision;
  const sampled = json(spka, inspection.next);
  const guard = ["--if-revision", revision];
  assert.equal(first.source.inputRevision, revision);
  const build = json(spka, ["--version", "--json"]).build;
  const translated = json(spka, first.next, { LC_ALL: "ko_KR.UTF-8" });
  assert.equal(translated.reused, false);
  assert.ok(!readFileSync(translated.sheet).equals(readFileSync(second.sheet)));
  assert.equal(json(spka, first.next, { LC_ALL: "C" }).reused, true);
  assert.deepEqual(json(spka, compact.requests), report);
  assert.equal(output(spka, first.events), output(spka, ["events", input, ...first.contextMs.map(String)]));
  const events = at("review/events.jsonl");
  assert.equal(output(spka, ["events", input, ...guard]), output(spka, ["events", input]));
  const launcher = at("spka");
  copyFileSync(spka, launcher);
  symlinkSync(resolve("target/release/spka-capture"), at("spka-capture"));
  writeFileSync(at("spkaloud"), '#!/bin/sh\n[ "$1" = --review ] && cat >> opened.json\n', { mode: 0o700 });
  output(launcher, ["open", input, ...guard, "33000"], {}, out);
  const opened = text(at("opened.json"));
  const window = JSON.parse(opened);
  assert.deepEqual([window.id, window.inputRevision, window.focusMs], [inspection.id, revision, 33000]);
  writeFileSync(events, text(events).replace("Shortcut", "Replaced"));
  assert.ok(rejects(launcher, ["open", input, ...guard], {}, 1, out).includes("Recording changed"));
  assert.equal(text(at("opened.json")), opened);
  for (const command of [
    inspection.next, inspection.sequential, sampled.next, sampled.sequential,
    first.next, first.events, compact.requests, ...first.annotations,
    near.next, exact.next, exact.frames[0], exact.audio, limited.next,
  ]) {
    assert.ok(rejects(spka, command, {}, 1, out).includes("Recording changed"), command[0]);
  }
  assert.ok(rejects(spka, ["events", input, ...guard]).includes("Recording changed"));
  assert.ok(rejects(spka, ["review", input, "--out", at("pages")]).includes("another recording"));
  assert.ok(rejects(spka, ["review", input, ...guard, "--all", "--out", at("stale")]).includes("Recording changed"));
  assert.ok(!existsSync(at("stale")));
  for (const page of pages) {
    const saved = JSON.parse(text(page.manifest));
    assert.equal(saved.rendererBuild, build);
    assert.ok(!("userNotes" in saved) && !("hostReport" in saved));
    for (const [key, values] of Object.entries(page.timeline)) {
      assert.deepEqual(values, saved.windows.map((window: any) => (key in window ? window[key] : window.frame[key]) ?? null));
    }
  }
}

function checkLastSamples() {
  const movie = at("tail.mov");
  ffmpeg("-f", "lavfi", "-i", "color=black:s=160x90:d=1:r=10", "-f", "lavfi", "-i",
    "anullsrc=r=48000:cl=mono:d=1", "-af", "atrim=end_sample=24012", "-movie_timescale", "48000",
    "-c:v", "libx264", "-c:a", "pcm_s16le", movie);
  const incident = json(spka, ["around", movie, "500", "500", "501", "--out", at("tail")]);
  const args = ["review", movie, "500", "501", "--out", at("last-page")];
  const page = json(spka, args);
  assert.ok(json(spka, args).reused);
  for (const report of [incident, page]) {
    assert.equal(report.sourceSamples, 12);
    assert.deepEqual(report.paddedMs, [[500, 501]]);
    assert.ok(report.audio);
  }
  assert.ok(existsSync(at("tail/voice.wav")));
  assert.ok(existsSync(page.audio));
  const saved = JSON.parse(text(page.manifest));
  writeFileSync(page.manifest, JSON.stringify({ ...saved, sourceSamples: 0 }));
  has(rejects(spka, args), "Cannot reuse this page");
  rejects(spka, ["audio", movie, "501", "502", at("missing.wav")]);
  assert.ok(!existsSync(at("missing.wav")));
}

function checkComparisons() {
  has(output(spka, ["events", "latest", "1800", "2200"]), "closePreview");
  const bounded = json(spka, ["moments", "latest", "1900", "2100"]);
  assert.deepEqual(bounded.next.slice(-3), ["1958", "1900", "2100"]);
  const scene = json(spka, bounded.next);
  assert.deepEqual(scene.next, bounded.sequential);
  const reviewed = json(spka, scene.next);
  assert.deepEqual(reviewed.contextMs, [1900, 2100]);
  assert.equal(reviewed.next, null);
  has(output(spka, ["around", "latest", "1958", "1900", "2100", "--out", at("narrow")]),
    '"frames":["1900.png","1958.png","2000.png","2099.png"');
  has(output(spka, ["compare", "latest", "latest", "1958", "1958"]), "before-voice.wav", "after-voice.wav");
  const selected = json(spka, ["compare", "latest", "latest", "--event", "closePreview"]);
  const { id, inputRevision } = json(spka, ["inspect", "latest"]);
  assert.deepEqual(selected.next, ["compare", id, id, "--if-revision", inputRevision, inputRevision, "--event", "closePreview", "--out", "NEW_DIR"]);
  assert.equal(selected.alignmentMode, "event");
  const pair = json(spka, [...selected.next.slice(0, -1), at("pair")], { LC_ALL: "C" });
  const report = text(pair.page);
  has(report, "same recording at the same time");
  has(report, inputRevision);
  assert.equal(JSON.parse(text(pair.manifest)).beforeRevision, inputRevision);
  for (const key of ["alignment", "alignmentMode", "beforeMs", "afterMs", "beforeRevision", "afterRevision", "laterOffsetMs"]) assert.equal(pair[key], selected[key]);
  for (const name of ["1958.png", "voice.wav"]) {
    assert.ok(readFileSync(at("pair/before", name)).equals(readFileSync(at("pair/after", name))));
  }
  const explicit = json(spka, ["compare", "latest", "latest", "00:01.958", "00:02.200", "--out", at("explicit-pair")], { LC_ALL: "C" });
  assert.equal(explicit.alignmentMode, "explicit-times");
  assert.equal(JSON.parse(text(explicit.manifest)).alignmentMode, explicit.alignmentMode);
  const page = text(explicit.page);
  has(page, "different times in one recording");
  for (const part of ['src="before/1958.png"', 'src="after/2200.png"', 'src="after/voice.wav"', 'href="before/evidence.json"',
    "+0.400s · Position 00:02.358", "+0.400s · Position 00:02.600", "00:00.458 – 00:03.458"]) has(page, part);
  assert.ok(!page.includes(sample));
  assert.ok(statSync(at("explicit-pair/after/2200.png")).size);
  rejects(spka, ["compare", "latest", "latest", "1958", "9999", "--out", at("broken")]);
  assert.ok(!existsSync(at("broken")));
  const ambiguous = rejects(spka, ["compare", "latest", "latest", "--out", at("ambiguous")]);
  has(ambiguous, "Review each timeline independently.", "closePreview (ms) · before 1 at [1958] · after 1 at [1958] · matching payloads 1");
  assert.ok(!existsSync(at("ambiguous")));
}

function checkExcerpts() {
  const [session] = readdirSync(sample).filter((name) => /^\d/.test(name));
  has(output(spka, ["overview", join(sample, session, "recording.mp4")]), '"actions":null');
  output(spka, ["frame", "latest", "1800", at("before.png")]);
  output(spka, ["frame", "latest", "2200", at("after.png")]);
  assert.ok(!readFileSync(at("before.png")).equals(readFileSync(at("after.png"))));
  has(output(spka, ["overview", "latest", at("overview.png")]), '"firstEventMs":1958', '"hostEvents":1', '"actions":null');
  assert.ok(statSync(at("overview.png")).size);
  output(spka, ["frame", "latest", "--crop", "2500,2000,5000,6000", "1800", at("zoom.png")]);
  assert.deepEqual(probe(at("zoom.png"), "stream=width,height"), ["320,216"]);
  rejects(spka, ["review", "latest", "--crop", "7500,0,5000,5000", "--out", at("wide")]);
  assert.ok(!existsSync(at("wide")));

  output(spka, ["clip", "latest", "0:01.958", "2121", at("clip")]);
  const events = text(at("clip/events.jsonl"));
  assert.equal(output(spka, ["events", at("clip")]), events);
  const automatic = json(spka, ["compare", "latest", at("clip")]);
  assert.deepEqual([automatic.alignment, automatic.beforeMs, automatic.afterMs], ["closePreview", 1958, 0]);
  assert.equal(automatic.laterOffsetMs, 162);
  const aligned = json(spka, [...automatic.next.slice(0, -1), at("clipped-pair")], { LC_ALL: "C" });
  assert.equal(aligned.laterOffsetMs, automatic.laterOffsetMs);
  const report = text(aligned.page);
  has(report, "+0.162s · Position 00:02.120");
  has(report, "+0.162s · Position 00:00.162");
  has(report, 'loading="lazy" src="before/2300.png"');
  for (const side of ["before", "after"]) {
    const files = JSON.parse(text(at("clipped-pair", side, "evidence.json"))).frames;
    assert.deepEqual(automatic[side].frames.map((args: string[]) => args[2] + ".png"), files);
    for (const name of files) assert.ok(statSync(at("clipped-pair", side, name)).size);
  }
  rejects(spka, ["events", at("clip/recording.mp4")]);
  assert.ok(!events.includes("session"));
  const tracks = probe(at("clip/recording.mp4"), "stream=codec_name,duration").map((row) => Number(row.split(",")[1]));
  assert.ok(tracks.length === 2 && tracks.every((seconds) => seconds >= 0.161 && seconds <= 0.165), `${tracks}`);
  output(spka, ["video", "latest", "1000", "4000", at("static-end.mp4")]);
  const ends = probe(at("static-end.mp4"), "stream=duration").map(Number);
  assert.ok(ends.length === 2 && ends.every((seconds) => seconds >= 2.995 && seconds <= 3.005), `${ends}`);
  output(spka, ["frame", at("static-end.mp4"), "2980", at("last.png")]);
  output(spka, ["audio", "latest", "1805", "2201", at("audio.wav")]);
  has(probe(at("audio.wav"), "stream=codec_name,duration").join("\n"), /^pcm_s16le,0\.396000/);
  rejects(spka, ["clip", "latest", "1000", "1010", at("clip")]);
  rejects(spka, ["clip", "latest", "1", "5001", at("new")]);
  assert.ok(!existsSync(at("new")));
}

function checkBoundary() {
  const edge = at("meter.mov");
  ffmpeg("-f", "lavfi", "-i", "color=black:s=160x90:r=10:d=0.5",
    "-f", "lavfi", "-i", "aevalsrc='if(eq(n,7200)+eq(n,16799),0.5,0)':s=48000:d=0.5",
    "-c:v", "libx264", "-c:a", "pcm_s16le", edge);
  const timeline = json(spka, ["timeline", edge]);
  assert.deepEqual(timeline.soundMs, [[150, 200], [300, 350]]);

  const id = "2026-01-01-00-00-00-000";
  const folder = at("boundary", id);
  const movie = join(folder, "recording.mp4");
  process.env.SPKA_HOME = at("boundary");
  mkdirSync(folder, { recursive: true });
  ffmpeg("-f", "lavfi", "-i", "color=white:s=320x180:r=10:d=3,drawbox=color=black:t=fill:enable='between(t,1,1.99)'",
    "-f", "lavfi", "-i", "sine=frequency=900:sample_rate=48000:duration=3",
    "-af", "volume=enable='between(t,0.96,1.99)':volume=0", "-c:v", "libx264", "-c:a", "aac", "-shortest", movie);
  writeFileSync(join(folder, "events.jsonl"), '{"ms":1200,"kind":"move","data":null}\n');
  writeFileSync(join(folder, "manifest.json"), JSON.stringify({ id, bytes: statSync(movie).size, durationMs: 3000, microphone: true }));

  output(spka, ["clip", "latest", "1000", "2000", at("middle")]);
  const levels = diagnostics("ffmpeg", ["-nostdin", "-ignore_editlist", "1", "-i", at("middle/recording.mp4"),
    "-vf", "signalstats,metadata=print", "-af", "volumedetect", "-f", "null", "-"]);
  const values = (name: string) => [...levels.matchAll(new RegExp(`${name}=([\\d.]+)`, "g"))].map(([, value]) => Number(value));
  const averages = values("YAVG");
  const peaks = values("YMAX");
  assert.ok(averages.length && averages.length === peaks.length);
  assert.ok(averages.every((value) => value >= 15.95 && value <= 16.05) && peaks.every((value) => value <= 20));
  const [, volume] = levels.match(/max_volume: (\S+)/)!;
  assert.ok(volume === "-inf" || Number(volume) < -80, volume);
  assert.ok(!existsSync(at("middle/selected.wav")));
  has(output(spka, ["compare", folder, at("middle")]), '"alignment":"move"', '"ms":200');

  output(spka, ["silent", movie, "0", "950", at("silent.mp4")]);
  assert.deepEqual(probe(at("silent.mp4"), "stream=codec_type"), ["video"]);
  has(output(spka, ["compare", at("silent.mp4"), at("silent.mp4"), "100", "500", "--out", at("silent-pair")], { LC_ALL: "ko_KR.UTF-8" }),
    "comparison.html");
  const page = text(at("silent-pair/comparison.html"));
  has(page, "오디오 미포함");
  assert.ok(!page.includes("<audio"));
  const [before, quiet, after] = json("target/release/spka-capture", ["levels", movie, "1000"]);
  assert.ok(Math.min(before, after) > -50 && quiet < -80);
  has(output(spka, ["moments", movie]), '"ms":1000');
  has(output(spka, ["compare", "latest", movie, "1000", "0:01"]), '"alignment":"explicit times"');
}

checkHandoff();
checkPages();
checkLastSamples();
checkComparisons();
checkExcerpts();
checkBoundary();
console.log("Review, comparisons and excerpts verified");
