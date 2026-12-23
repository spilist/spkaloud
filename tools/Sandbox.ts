import { mkdirSync } from "node:fs";
import { join, resolve } from "node:path";
import { output } from "../tests/Support.ts";

const out = resolve("target/sandbox");
const app = join(out, "spkaloud.app");
const identifier = "com.spilist.spkaloud.sandbox";

function entitlements(name: string, ...capabilities: string[]) {
  const file = join(out, name);
  output("plutil", ["-create", "xml1", file]);
  for (const capability of capabilities) {
    output("/usr/libexec/PlistBuddy", ["-c", `Add :com.apple.security.${capability} bool true`, file]);
  }
  return file;
}

mkdirSync(out, { recursive: true });
output("ditto", ["target/build/spkaloud.app", app]);
output("plutil", ["-replace", "CFBundleIdentifier", "-string", identifier, join(app, "Contents/Info.plist")]);
const parent = entitlements("app.plist", "app-sandbox", "device.audio-input", "files.user-selected.read-write");
const child = entitlements("child.plist", "app-sandbox", "inherit");
for (const tool of ["spka", "spka-capture"]) {
  output("codesign", ["-f", "-s", "-", "--entitlements", child, "-i", `${identifier}.${tool}`, join(app, "Contents/MacOS", tool)]);
}
output("codesign", ["-f", "-s", "-", "--entitlements", parent, app]);
output("codesign", ["--verify", "--deep", "--strict", app]);
console.log("Sandbox signature and entitlements prepared. This does not test the running sandbox.");
