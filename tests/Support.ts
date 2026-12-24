import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, rmSync } from "node:fs";
import { join, resolve } from "node:path";

export type Env = Record<string, string | undefined>;

function run(command: string, args: string[], env: Env, cwd?: string) {
  const result = spawnSync(command, args, {
    cwd,
    env: { ...process.env, ...env },
    maxBuffer: 2 ** 28,
    stdio: ["ignore", "pipe", "pipe"],
  });
  if (result.error) throw result.error;
  return result;
}

function succeed(command: string, args: string[], env: Env, cwd?: string) {
  const result = run(command, args, env, cwd);
  assert.equal(result.status, 0, `${command} ${args.join(" ")} failed\n${result.stderr}`);
  return result;
}

export function bytes(command: string, args: string[], env: Env = {}, cwd?: string): Buffer {
  return succeed(command, args, env, cwd).stdout;
}

export function diagnostics(command: string, args: string[]): string {
  return succeed(command, args, {}).stderr.toString();
}

export function output(command: string, args: string[], env: Env = {}, cwd?: string): string {
  return bytes(command, args, env, cwd).toString();
}

export function json(command: string, args: string[], env: Env = {}, cwd?: string) {
  return JSON.parse(output(command, args, env, cwd));
}

export function rejects(command: string, args: string[], env: Env = {}, status?: number, cwd?: string): string {
  const result = run(command, args, env, cwd);
  assert.ok(result.status, `${command} ${args.join(" ")} should fail`);
  if (status !== undefined) assert.equal(result.status, status);
  assert.equal(result.stdout.toString(), "", "A failed command printed a result");
  return result.stderr.toString();
}

export function rows(text: string) {
  return text.trim().split("\n").filter(Boolean).map((line) => JSON.parse(line));
}

export function has(text: string, ...parts: (string | RegExp)[]) {
  const found = text.split("\n").some((line) =>
    parts.every((part) => typeof part === "string" ? line.includes(part) : part.test(line))
  );
  assert.ok(found, `No line has ${parts.join(" and ")} in\n${text}`);
}

export function probe(file: string, entries: string): string[] {
  return output("ffprobe", ["-v", "error", "-show_entries", entries, "-of", "csv=p=0", file]).trim().split("\n");
}

export function ffmpeg(...args: string[]) {
  output("ffmpeg", ["-nostdin", "-y", "-v", "error", ...args]);
}

export function temporary(name: string, parent = "target"): string {
  mkdirSync(parent, { recursive: true });
  const folder = mkdtempSync(join(resolve(parent), `${name}.`));
  process.on("exit", () => rmSync(folder, { recursive: true, force: true }));
  return folder;
}
