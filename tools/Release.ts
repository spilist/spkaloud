import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { cpSync, existsSync, readFileSync } from "node:fs";
import { homedir } from "node:os";
import { dirname, join } from "node:path";
import { type Env, output, temporary } from "../tests/Support.ts";

const [title, notes] = process.argv.slice(2);
const folder = temporary("release");
const git = (...args: string[]) => output("git", args).trim();
const version = readFileSync("Cargo.toml", "utf8").match(/^version = "(.+)"/m)![1];
const tag = `v${version}`;
const stop = new AbortController();

async function step(name: string, command: string, args: string[], cwd = ".", env: Env = process.env) {
  const start = performance.now();
  const child = spawn(command, args, { cwd, env, signal: stop.signal, stdio: ["ignore", "pipe", "pipe"] });
  let log = "";
  for (const stream of [child.stdout, child.stderr]) stream.on("data", (part) => log += part);
  const code = await new Promise((done, fail) => child.once("error", fail).once("close", done));
  assert.equal(code, 0, `${name} failed\n${log}`);
  assert.doesNotMatch(log, /\bSKIPPED\b/, `${name} skipped a check\n${log.match(/.*\bSKIPPED\b.*/)?.[0]}`);
  console.log(`✓ ${name} · ${Math.round((performance.now() - start) / 1000)} s`);
}

async function repository() {
  await step("Checks and models", "make", ["-j4", "check"]);
  await step("Website", "make", ["site-check"]);
  await step("Offline use", "make", ["offline"]);
  await step("Sandboxed use", "make", ["sandbox"]);
}

async function installation() {
  const clone = join(folder, "clone");
  const home = join(folder, "home");
  const app = join(home, "Applications/spkaloud.app");
  const installed = join(homedir(), "Applications/spkaloud.app");
  git("clone", "--quiet", ".", clone);
  const cargo = dirname(output("/usr/bin/which", ["cargo"]).trim());
  const bare = { HOME: homedir(), PATH: `${cargo}:/usr/bin:/bin:/usr/sbin:/sbin` };
  await step("Build with only Rust and Swift", "make", ["bundle"], clone, bare);
  if (existsSync(installed)) cpSync(installed, app, { recursive: true, verbatimSymlinks: true });
  await step("Certificate-signed upgrade", "make", ["install", `INSTALL_HOME=${home}`], clone, bare);
  assert.doesNotMatch(output("/bin/sh", ["-c", 'codesign -dv "$0" 2>&1', app]), /Signature=adhoc/, "No Apple Development identity signed the app");
  assert.equal(output(join(home, ".local/bin/spka"), ["--version"]).trim(), `spka ${version}`);
}

assert.equal(git("status", "--porcelain"), "", "Commit or remove local changes first");
const head = git("rev-parse", "HEAD");
if (title || notes) {
  assert.ok(title && notes && existsSync(notes), "Use make release TITLE='…' NOTES=file");
  assert.doesNotMatch(version, /-/, "A development version cannot be released");
  assert.equal(git("ls-remote", "--tags", "origin", tag), "", `${tag} is already published`);
}
const failure = (error: unknown) => {
  stop.abort();
  return error;
};
const failures = (await Promise.all([repository().then(() => null, failure), installation().then(() => null, failure)])).filter(Boolean);
if (failures.length) throw failures.find((error) => (error as Error).name !== "AbortError") ?? failures[0];
assert.equal(git("rev-parse", "HEAD") + git("status", "--porcelain"), head, "The checkout changed during the checks");
if (title) {
  await step("Push", "git", ["push", "--atomic", "origin", `${head}:refs/heads/main`, `${head}:refs/tags/${tag}`], ".", { ...process.env, RELEASE_CHECKED: "1" });
  await step("GitHub release", "gh", ["release", "create", tag, "--verify-tag", "--title", title, "--notes-file", notes]);
  await step("Published main and About", "make", ["public-check"]);
}
console.log(title ? `Released ${tag}. Test the published tap next.` : `${tag} at ${head.slice(0, 7)} is ready to release.`);
