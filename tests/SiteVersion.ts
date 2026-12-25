import assert from "node:assert/strict";
import { versioned } from "../site/scripts/versioned.ts";

const reply = (status: number, version?: string) => ({ status, headers: new Headers(version ? { "x-spkaloud-version": version } : {}) });

{
  const replies = [reply(200, "old"), reply(200, "new")];
  let calls = 0, clock = 0;
  const slept: number[] = [];
  const got = await versioned(async () => replies[calls++], 200, "new", 1000, { now: () => clock, sleep: async (ms) => { slept.push(ms); clock += ms; } });
  assert.equal(got.headers.get("x-spkaloud-version"), "new");
  assert.equal(calls, 2);
  assert.deepEqual(slept, [500]);
}

for (const failure of [reply(200), reply(503), reply(503, "old")]) {
  let calls = 0;
  const slept: number[] = [];
  const got = await versioned(async () => { calls++; return failure; }, 200, "new", 1000, { now: () => 0, sleep: async (ms) => { slept.push(ms); } });
  assert.equal(got, failure);
  assert.equal(calls, 1);
  assert.deepEqual(slept, []);
}

{
  let calls = 0, clock = 0;
  const slept: number[] = [];
  const got = await versioned(async () => { calls++; return reply(200, "old"); }, 200, "new", 1000, { now: () => clock, sleep: async (ms) => { slept.push(ms); clock += ms; } });
  assert.equal(got.headers.get("x-spkaloud-version"), "old");
  assert.equal(calls, 3);
  assert.deepEqual(slept, [500, 500]);
  assert.equal(clock, 1000);
}

console.log("Deployed version retry verifies old-to-new, errors and deadline.");
