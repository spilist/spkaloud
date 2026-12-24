import { spawnSync } from "node:child_process";
import { writeFileSync } from "node:fs";
import { join } from "node:path";
import { ffmpeg, output, temporary } from "../tests/Support.ts";

const out = temporary("profile");
const seconds = process.argv[2] ?? "60";
const captions = join(out, "lines");
const frame = join(out, "frame.png");
Object.assign(process.env, { FIXTURE: join(out, "scroll.mov"), SPKA_HOME: join(out, "archive"), SYSTEM_STOP: "1" });
writeFileSync(captions, Array.from({ length: 65 }, (_, index) =>
  `Change ${index + 1}   Return to slide eighteen after closing the preview.   Expected 18   Observed 01\n`).join(""));
ffmpeg("-f", "lavfi", "-i", "color=white:s=2560x1440:r=10", "-f", "lavfi", "-i", "sine=frequency=440:sample_rate=48000",
  "-vf", `drawtext=fontfile=/System/Library/Fonts/SFNSMono.ttf:textfile=${captions}:fontsize=20:line_spacing=14:x=48:y=-mod(n*5\\,600)`,
  "-t", seconds, "-threads", "2", "-c:v", "libx264", "-preset", "veryfast", "-crf", "12", "-c:a", "pcm_s16le", process.env.FIXTURE!);
const capture = spawnSync("/usr/bin/time", ["-l", "target/test/spka", "start", "--app", "org.example.synthetic"], { stdio: "inherit" });
if (capture.status) process.exit(capture.status);
output("target/test/spka", ["frame", "latest", "30500", frame]);
const reading = spawnSync("tesseract", [frame, "stdout", "--psm", "6"], { encoding: "utf8" });
if (!reading.error) console.log(reading.stdout.split("Return to slide eighteen after closing the preview").length - 1);
