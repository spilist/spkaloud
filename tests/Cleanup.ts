import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { once } from "node:events";
import { setTimeout as delay } from "node:timers/promises";
import { output, temporary } from "./Support.ts";

interface Row { pid: number; parent: number; started: string; command: string }

const [ready, script] = process.argv.slice(2);

function processes(): Row[] {
  return output("ps", ["-axo", "pid=,ppid=,lstart=,command="]).split("\n").flatMap((line) => {
    const match = line.match(/^\s*(\d+)\s+(\d+)\s+((?:\S+\s+){4}\S+)\s+(.*)$/);
    return match ? [{ pid: Number(match[1]), parent: Number(match[2]), started: match[3], command: match[4] }] : [];
  });
}

function descendants(root: number): Row[] {
  const table = processes();
  const found: Row[] = [];
  const owners = [root];
  for (const owner of owners) {
    const children = table.filter((row) => row.parent === owner);
    found.push(...children);
    owners.push(...children.map((row) => row.pid));
  }
  return found;
}

function survivors(started: Row[]): Row[] {
  const table = processes();
  return started.filter((row) => table.some((now) => now.pid === row.pid && now.started === row.started));
}

async function stop(signal: "SIGHUP" | "SIGKILL") {
  const env = { ...process.env, TEST_HOME: temporary("cleanup"), TEST_HOLD: "1" };
  const runner = spawn(process.execPath, [script], { env, stdio: "ignore" });
  const ended = once(runner, "exit");
  let started: Row[] = [];
  try {
    const limit = performance.now() + 120_000;
    while (!started.some((row) => row.command.includes(ready))) {
      assert.equal(runner.exitCode, null, `${script} ended before starting ${ready}`);
      assert.ok(performance.now() < limit, `${script} never started ${ready}`);
      await delay(50);
      started = descendants(runner.pid!);
    }
    runner.kill(signal);
    await ended;
    const deadline = performance.now() + 30_000;
    while (survivors(started).length && performance.now() < deadline) await delay(100);
    assert.deepEqual(survivors(started), [], `${signal} left processes running`);
    console.log(`${signal} on ${script} stopped all ${started.length} processes`);
  } finally {
    runner.kill("SIGKILL");
    for (const row of survivors(started)) process.kill(row.pid, "SIGKILL");
  }
}

await stop("SIGHUP");
await stop("SIGKILL");
