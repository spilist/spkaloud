import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { join, resolve } from "node:path";
import { setTimeout as delay } from "node:timers/promises";
import config from "../cloudflare.config.ts";

const site = resolve(import.meta.dirname, "..");
const cf = join(site, "node_modules/.bin/cf");
const git = (...args: string[]) => execFileSync("git", args, { encoding: "utf8" }).trim();
const query = (...args: string[]) => JSON.parse(execFileSync(cf, args, { cwd: site, encoding: "utf8" }));
const { name } = config.worker;
const revision = git("rev-parse", "HEAD");

function active() {
  const worker = query("workers", "get", name);
  assert.equal(worker.name, name);
  assert.equal(worker.subdomain.enabled, false);
  assert.equal(worker.subdomain.previews_enabled, false);
  const [deployment] = query("workers", "deployments", "list", "--worker", name, "--per-page", "1").deployments;
  assert.equal(deployment.versions.length, 1, "Check the traffic split before publishing");
  const [current] = deployment.versions;
  assert.equal(current.percentage, 100);
  return query("workers", "versions", "get", current.version_id, "--worker", name);
}

assert.equal(git("status", "--porcelain"), "", "Commit the site before tagging a deployment");
execFileSync("make", ["site-check"], { stdio: "inherit" });
const previous = active();
assert.equal(git("rev-parse", "HEAD"), revision);
assert.equal(git("status", "--porcelain"), "", "Site inputs changed while checking");
execFileSync(cf, ["deploy", "--prebuilt", "--no-provision", "--tag", revision], { cwd: site, stdio: "inherit" });
const current = active();
assert.notEqual(current.id, previous.id);
assert.equal(current.annotations["workers/tag"], revision);
console.log("Checking", current.id, "for", revision);
const deadline = Date.now() + 60_000;
for (let attempt = 1; ; attempt++) {
  try {
    const output = execFileSync(process.execPath, [join(import.meta.dirname, "check-site.ts"), "--deployed", current.id], {
      encoding: "utf8",
      stdio: ["ignore", "pipe", "pipe"],
    });
    if (output) process.stdout.write(output);
    break;
  } catch (error) {
    const failure = error as { stdout?: string; stderr?: string };
    const output = `${failure.stdout ?? ""}\n${failure.stderr ?? ""}`;
    const pending = /Unexpected release|Expected .* but received/.test(output);
    if (!pending || Date.now() >= deadline) {
      if (failure.stdout) process.stdout.write(failure.stdout);
      if (failure.stderr) process.stderr.write(failure.stderr);
      throw error;
    }
    console.log(`Deployed version not visible everywhere yet; checking again (${attempt}).`);
    await delay(2_000);
  }
}
