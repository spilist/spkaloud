import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { join, resolve } from "node:path";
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
execFileSync(process.execPath, [join(import.meta.dirname, "check-site.ts"), "--deployed", current.id], { stdio: "inherit" });
