import { setTimeout as delay } from "node:timers/promises";

type Reply = Pick<Response, "status" | "headers">;

export async function versioned<T extends Reply>(
  response: () => Promise<T>,
  expectedStatus: number,
  version: string | undefined,
  deadline: number,
  timing: { now?: () => number; sleep?: (ms: number) => Promise<void> } = {},
): Promise<T> {
  const now = timing.now ?? Date.now;
  const sleep = timing.sleep ?? delay;
  let result = await response();
  for (let attempt = 0;
    version &&
    result.status === expectedStatus &&
    result.headers.get("x-spkaloud-version") !== null &&
    result.headers.get("x-spkaloud-version") !== version;
    attempt++
  ) {
    const remaining = deadline - now();
    if (remaining <= 0) return result;
    await sleep(Math.min(500 * 2 ** attempt, remaining));
    result = await response();
  }
  return result;
}
