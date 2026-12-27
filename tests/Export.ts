import assert from "node:assert/strict";
import { chmodSync, copyFileSync, cpSync, existsSync, mkdirSync, readFileSync, readdirSync, renameSync, statSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { ffmpeg, json, output, probe, rejects, temporary } from "./Support.ts";

const session = "2026-12-17-06-04-46-633";
const cli = resolve("target/release/spka");
const root = temporary("export");
const at = (...parts: string[]) => join(root, ...parts);
const input = at("input");
const movie = at("input/recording.mp4");
const manifest = at("input/manifest.json");
const muted = at("muted.mp4");
const same = (a: string, b: string) => readFileSync(a).equals(readFileSync(b));
const noStaging = () => assert.deepEqual(readdirSync(root).filter((name) => name.startsWith(".spka-")), []);
process.env.SPKA_HOME = root;
process.env.SPKA_MEDIA = resolve("target/release/spka-capture");

function replaceDuringRead() {
  const { spawnSync } = process.getBuiltinModule("node:child_process");
  const { existsSync, renameSync, utimesSync } = process.getBuiltinModule("node:fs");
  const [operation, path] = process.argv.slice(2);
  if (operation === "review") utimesSync(`${process.env.SPKA_HOME}/input/events.jsonl`, 946684800, 946684800);
  const { status } = spawnSync(process.env.SPKA_MEDIA!, process.argv.slice(2), { stdio: "inherit" });
  if (status !== 0) process.exit(status ?? 1);
  if (process.env.SECOND_MOVIE) {
    if (operation === "frame" && path === process.env.SECOND_MOVIE) {
      const { resolve } = process.getBuiltinModule("node:path");
      const before = resolve(process.argv.at(-1)!, "../../before/evidence.json");
      const deadline = Date.now() + 5000;
      const signal = new Int32Array(new SharedArrayBuffer(4));
      while (!existsSync(before)) {
        if (Date.now() >= deadline) throw new Error("First side did not finish");
        Atomics.wait(signal, 0, 0, 5);
      }
      utimesSync(`${process.env.SPKA_HOME}/input/events.jsonl`, 946684901, 946684901);
    }
    return;
  }
  if (operation === "probe") renameSync(`${process.env.SPKA_HOME}/replacement`, path);
  else utimesSync(`${process.env.SPKA_HOME}/input/manifest.json`, 946684800, 946684800);
}

function checkChanges() {
  const events = at("input/events.jsonl");
  const destination = at("excerpt");
  const revision = (path: string): string => json(cli, ["inspect", path]).inputRevision;
  const save = (expected: string) => ["clip", input, "0", "500", destination, "--if-revision", expected];
  const refuse = (command: string, args: string[], reason: string) => {
    const error = rejects(command, args);
    assert.ok(error.includes(reason), error);
    noStaging();
    assert.ok(!existsSync(destination));
  };

  const original = revision(input);
  copyFileSync(movie, at("replacement"));
  renameSync(at("replacement"), movie);
  refuse(cli, save(original), "Recording changed");
  const frame = at("frame.png");
  assert.ok(rejects(cli, ["frame", input, "0", frame, "--if-revision", original]).includes("Recording changed"));
  assert.ok(!existsSync(frame));
  const viewed = revision(input);
  const standalone = revision(movie);
  const preview = json(cli, ["compare", input, muted, "100", "200"]);
  const second = revision(muted);
  assert.deepEqual([preview.beforeRevision, preview.afterRevision], [viewed, second]);
  const compare = [...preview.next.slice(0, -1), destination];
  copyFileSync(muted, at("replacement"));
  renameSync(at("replacement"), muted);
  refuse(cli, compare, "Recording changed");
  const retry = json(cli, ["compare", input, muted, "100", "200"]);
  writeFileSync(events, readFileSync(events, "utf8").replaceAll('"slide":18', '"slide":19'));
  refuse(cli, [...retry.next.slice(0, -1), destination], "Recording changed");
  assert.equal(revision(movie), standalone);
  refuse(cli, save(viewed), "Recording changed");

  const staged = at("spka");
  copyFileSync(cli, staged);
  chmodSync(staged, 0o700);
  writeFileSync(at("spka-capture"), `#!${process.execPath}\n(${replaceDuringRead})();\n`, { mode: 0o700 });
  const pages = at("pages");
  refuse(staged, ["review", input, "--if-revision", revision(input), "--all", "--out", pages],
    "Recording changed while extracting a page");
  assert.deepEqual(readdirSync(pages), ["source.json"]);
  for (const args of [["frame", input, "0"], ["overview", input], ["around", input, "200", "--out"]]) {
    refuse(staged, [...args, destination], "Recording changed while saving");
  }
  const comparison = [...json(cli, ["compare", input, muted, "100", "200"]).next.slice(0, -1), destination];
  const error = rejects(staged, comparison, { SECOND_MOVIE: muted });
  assert.ok(error.includes("Recording changed while comparing"), error);
  assert.ok(!existsSync(destination));
  noStaging();
  refuse(staged, save(revision(input)), "Recording changed while saving");
  const current = revision(input);
  assert.equal(json(cli, save(current)).inputRevision, current);
  output(cli, ["frame", input, "0", frame, "--if-revision", current]);
  assert.ok(existsSync(frame) && statSync(frame).size > 0);
  noStaging();
  assert.equal(JSON.parse(readFileSync(join(destination, "events.jsonl"), "utf8")).data.slide, 19);

  for (const operation of ["inspect", "timeline"]) {
    const selected = at("selected.mp4");
    copyFileSync(muted, selected);
    copyFileSync(movie, at("replacement"));
    assert.ok(rejects(staged, [operation, selected]).includes("Recording changed while opening"));
    assert.ok(same(selected, movie));
  }
}

function checkRecovery() {
  mkdirSync(at(session));
  const partial = at(session, "recording.partial.mp4");
  const recovered = at("recovered.mp4");
  copyFileSync(movie, partial);
  const result = json(cli, ["recover", session, recovered]);
  assert.ok(result.includesAudio);
  assert.equal(result.durationMs, 5000);
  assert.ok(existsSync(recovered) && same(partial, movie));
  assert.ok(!existsSync(at(session, "manifest.json")));
  assert.equal(json(cli, ["latest"]).latest, null);
}

function checkTracks() {
  const { microphone: _, ...undeclared } = JSON.parse(readFileSync(manifest, "utf8"));
  for (const [kind, name, info] of [["video", "video.mp4", { ...undeclared, microphone: false }], ["clip", "clip", undeclared]]) {
    writeFileSync(manifest, JSON.stringify(info));
    assert.equal(json(cli, [kind, input, "0", "500", at(name)]).includesAudio, false);
    assert.deepEqual(probe(kind === "clip" ? at(name, "recording.mp4") : at(name), "stream=codec_type"), ["video"]);
  }

  copyFileSync(muted, movie);
  writeFileSync(manifest, JSON.stringify({ ...undeclared, microphone: true, bytes: statSync(movie).size }));
  const silent = at("missing-audio.mp4");
  rejects(cli, ["video", input, "0", "500", silent]);
  assert.ok(!existsSync(silent));
  noStaging();
  assert.equal(json(cli, ["silent", input, "0", "500", silent]).includesAudio, false);
  assert.ok(existsSync(silent));
}

cpSync(join("docs/sample", session), input, { recursive: true });
ffmpeg("-i", movie, "-an", "-c:v", "copy", muted);
checkChanges();
checkRecovery();
checkTracks();
console.log("Exports, recovery and track choices verified");
