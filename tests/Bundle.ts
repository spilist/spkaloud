import assert from "node:assert/strict";
import { appendFileSync, existsSync, mkdirSync, readdirSync, statSync, symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { output, rejects, temporary } from "./Support.ts";

const folder = temporary("bundle");
const app = join(folder, "Applications/spkaloud.app");
const publish = (destination: string, id: string): [string, string[]] =>
  ["target/release/examples/bundle", [destination, id, "-", "0", "install"]];
const identifier = () => output("plutil", ["-extract", "CFBundleIdentifier", "raw", join(app, "Contents/Info.plist")]).trim();
const settled = () => assert.deepEqual(readdirSync(join(folder, "Applications")), ["spkaloud.app"]);

output(...publish(app, "org.example.first"));
output("codesign", ["--verify", "--deep", "--strict", app]);
assert.equal(identifier(), "org.example.first");
const { ino } = statSync(app);
output(...publish(app, "org.example.first"));
assert.equal(statSync(app).ino, ino, "An identical build replaced the app");
appendFileSync(join(app, "Contents/MacOS/spka"), "damaged");
assert.match(rejects(...publish(app, "org.example.second")), /codesign/);
assert.equal(identifier(), "org.example.first");
settled();

const plain = join(folder, "plain");
mkdirSync(plain);
writeFileSync(join(plain, "note"), "keep");
symlinkSync(app, join(folder, "link.app"));
for (const destination of [plain, join(folder, "link.app")]) {
  assert.match(rejects(...publish(destination, "org.example.first")), /Unexpected bundle destination/);
}
assert.ok(existsSync(join(plain, "note")));

const stale = join(folder, "Upgrade/spkaloud.app");
output(...publish(stale, "org.example.first"));
output(...publish(stale, "org.example.second"));
assert.equal(output("plutil", ["-extract", "CFBundleIdentifier", "raw", join(stale, "Contents/Info.plist")]).trim(), "org.example.second");
assert.deepEqual(readdirSync(join(folder, "Upgrade")), ["spkaloud.app"]);
console.log("Bundle creation, replacement and refusals verified");
