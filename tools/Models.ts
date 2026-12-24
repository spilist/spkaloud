import { execFile } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, readdirSync, renameSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { temporary } from "../tests/Support.ts";
import { faults } from "./ModelFaults.ts";

const release = "https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar";
const digest = "936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88";
const work = temporary("models");

async function checker() {
  if (process.env.TLA_JAR) return process.env.TLA_JAR;
  const path = join(process.cwd(), "target/tla2tools.jar");
  if (!existsSync(path)) {
    console.log("Downloading TLC 1.7.4 once.");
    const response = await fetch(release);
    if (!response.ok) throw Error(`Could not download TLC: ${response.status}`);
    const partial = `${path}.${process.pid}`;
    writeFileSync(partial, new Uint8Array(await response.arrayBuffer()));
    renameSync(partial, path);
  }
  if (createHash("sha256").update(readFileSync(path)).digest("hex") !== digest) {
    throw Error(`${path} is not TLC 1.7.4. Remove it and try again.`);
  }
  return path;
}

const jar = await checker();

function check(id: string, model: string, source: string, settings: string) {
  const folder = join(work, id);
  mkdirSync(folder);
  writeFileSync(join(folder, `${model}.tla`), source);
  writeFileSync(join(folder, `${model}.cfg`), settings);
  const args = ["-XX:+UseParallelGC", `-Djava.io.tmpdir=${folder}`, "-cp", jar, "tlc2.TLC", "-workers", "1", "-metadir", join(folder, "states"), "-config", `${model}.cfg`, `${model}.tla`];
  return new Promise<string>((done, fail) => {
    execFile("java", args, { cwd: folder, maxBuffer: 2 ** 26 }, (error, stdout, stderr) => {
      if (error?.code === "ENOENT") fail(Error("Install Java to check the TLA+ models."));
      else done(stdout + stderr);
    });
  });
}

const models = readdirSync("proofs").filter((file) => file.endsWith(".tla")).map((file) => file.slice(0, -4));
const tasks = models.flatMap((model) => {
  const source = readFileSync(`proofs/${model}.tla`, "utf8");
  const settings = readFileSync(`proofs/${model}.cfg`, "utf8");
  const promises = settings.split("\n").filter((line) => line.startsWith("INVARIANT ")).map((line) => line.slice(10));
  const known = Object.keys(faults[model] ?? {});
  if (!promises.length || promises.toSorted().join() !== known.toSorted().join()) {
    throw Error(`${model} needs one fault for each promise. Promises: ${promises.join(", ")}. Faults: ${known.join(", ")}.`);
  }
  const intact = async () => {
    const log = await check(model, model, source, settings);
    const states = log.match(/([\d,]+) distinct states found, 0 states left/)?.[1];
    if (!states || !log.includes("No error has been found.")) throw Error(`${model} failed\n${log}`);
    console.log(`${model}: ${states} states. ${promises.join(", ")}.`);
  };
  const broken = Object.entries(faults[model]).map(([promise, [guard, fault]]) => async () => {
    if (source.split(guard).length !== 2) throw Error(`${model} must contain this guard once: ${guard}`);
    const only = settings.split("\n").filter((line) => !line.startsWith("INVARIANT ")).concat(`INVARIANT ${promise}`, "").join("\n");
    const log = await check(`${model}-${promise}`, model, source.replace(guard, () => fault), only);
    if (!log.includes(`Invariant ${promise} is violated`)) throw Error(`${promise} did not catch its fault in ${model}\n${log}`);
  });
  return [intact, ...broken];
});
const queue = tasks.values();
await Promise.all(Array.from({ length: 4 }, async () => {
  for (const task of queue) await task();
}));
console.log(`${models.length} models hold. Each of ${tasks.length - models.length} promises caught its deliberate fault.`);
