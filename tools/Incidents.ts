import { mkdirSync, statSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { diagnostics, ffmpeg, json, temporary } from "../tests/Support.ts";

const out = temporary("incidents");
const spka = "target/release/spka";
const flash = "drawbox=x=342:y=80:w=80:h=38:color=white:t=fill:enable='lt(mod(n+26,30),2)'";
const cursor = "drawbox=x=200:y=440:w=17:h=18:color=black:t=fill:enable='lt(mod(n+4,10),3)'";
const steps = (from: number, step: number) => Array.from({ length: Math.ceil((60000 - from) / step) }, (_, index) => from + index * step);

for (const [scene, filter] of [["still", "null"], ["flash", flash], ["blinking", `${flash},${cursor}`]]) {
  const folder = join(out, scene);
  const movie = join(folder, "recording.mp4");
  mkdirSync(folder);
  ffmpeg("-f", "lavfi", "-i", "color=gray:size=1280x720:rate=10:duration=60", "-vf", filter, "-c:v", "libx264",
    "-threads", "2", "-preset", "veryfast", movie);
  console.log(diagnostics("/usr/bin/time", ["-l", spka, "moments", movie]).split("\n").slice(0, 2).join("\n"));
  const rows: { ms: number }[] = json(spka, ["moments", movie]).moments;
  const changes = json("target/release/spka-capture", ["scan", movie, "0", "60000"]);
  writeFileSync(join(folder, "manifest.json"), JSON.stringify({ bytes: statSync(movie).size, durationMs: 60000, changes }));
  const samples: number[] = json(spka, ["review", folder]).windows.map((window: { sampleMs: number }) => window.sampleMs);
  const expected = scene === "still" ? [] : steps(400, 3000);
  for (const [name, times] of [["probes", steps(0, 1250)], ["sheet plan", samples], ["moments", rows.map((row) => row.ms)]] as const) {
    const hits = expected.filter((start) => times.some((time) => start <= time && time < start + 200)).length;
    console.log(scene, name, hits, "of", expected.length, "sampled,", times.length - hits, "other timestamps");
  }
}
