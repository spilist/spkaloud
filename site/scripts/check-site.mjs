import fs from "node:fs";
import path from "node:path";
import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";
import { onRequest } from "../functions/_middleware.js";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "../..");
const DIST = path.resolve(__dirname, "../dist");

function assert(cond, msg) {
  if (!cond) throw new Error(`Site check failed: ${msg}`);
}

function walk(dir) {
  const out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) out.push(...walk(full));
    else out.push(full);
  }
  return out;
}

function resolveLocal(href) {
  const clean = href.split("#")[0].split("?")[0];
  if (!clean.startsWith("/")) return null;
  let candidate = path.join(DIST, clean);
  if (fs.existsSync(candidate) && fs.statSync(candidate).isDirectory()) {
    candidate = path.join(candidate, "index.html");
  }
  return candidate;
}

async function checkStatic() {
  for (const required of [
    "index.html",
    "ko/index.html",
    "docs/index.html",
    "ko/docs/index.html",
    "docs/cli.md",
    "docs/cli.json",
    "ko/docs/cli.md",
    "llms.txt",
    "ko/llms.txt",
    "llms-full.txt",
    "ko/llms-full.txt",
    "SKILL.md",
    "demo/compare/comparison.html",
    "media/guide-en.mp4",
    "media/guide-ko.mp4",
    "media/sample-h264.mp4",
    "media/annotate-en.mp4",
    "media/annotate-ko.mp4",
    "media/review-en.mp4",
    "media/review-ko.mp4",
    "media/share-en.mp4",
    "media/share-ko.mp4",
    "media/verify-en.mp4",
    "media/verify-ko.mp4",
  ]) {
    const full = path.join(DIST, required);
    assert(fs.existsSync(full) && fs.statSync(full).size > 0, `Missing or empty ${required}`);
  }

  const llmsFull = fs.readFileSync(path.join(DIST, "llms-full.txt"), "utf8");
  const skillMatches = llmsFull.match(/# Connect a host/g) || [];
  assert(skillMatches.length === 1, `Expected SKILL.md once in llms-full.txt, got ${skillMatches.length}`);

  const cliJson = JSON.parse(fs.readFileSync(path.join(DIST, "docs/cli.json"), "utf8"));
  assert(cliJson.capabilities.includes("annotation-outcomes"), "Missing capabilities in cli.json");
  assert(
    cliJson.sample.compareBeforeAfter.beforeMs === 1958 && cliJson.sample.compareBeforeAfter.afterMs === 1420,
    "Unexpected real Before/After compare timestamps"
  );

  const files = walk(DIST);
  const htmlFiles = files.filter((f) => f.endsWith(".html") && !f.includes(`${path.sep}demo${path.sep}`));
  const idsByFile = new Map();
  for (const file of htmlFiles) {
    const html = fs.readFileSync(file, "utf8");
    idsByFile.set(file, new Set([...html.matchAll(/\bid="([^"]+)"/g)].map((m) => m[1])));
  }

  for (const file of htmlFiles) {
    const html = fs.readFileSync(file, "utf8");
    const rel = path.relative(DIST, file);
    assert(!html.includes(ROOT), `Leaked local workspace path in ${rel}`);
    assert(!/\{#[a-zA-Z0-9_-]+\}/.test(html), `Unrendered heading anchor syntax in ${rel}`);
    for (const match of html.matchAll(/(?:href|src|poster)="([^"]+)"/g)) {
      const target = match[1];
      if (/^https?:\/\/|^mailto:/.test(target)) continue;
      if (target.startsWith("#")) {
        assert(idsByFile.get(file).has(target.slice(1)), `Broken same-page anchor ${target} in ${rel}`);
        continue;
      }
      const [base, hash] = target.split("#");
      const resolved = resolveLocal(base);
      assert(resolved && fs.existsSync(resolved), `Broken link ${target} in ${rel}`);
      if (hash && idsByFile.has(resolved)) {
        assert(idsByFile.get(resolved).has(hash), `Broken cross-page anchor ${target} in ${rel}`);
      }
    }
    assert(html.includes('rel="alternate" type="text/markdown"'), `Missing markdown alternate link in ${rel}`);
  }
}

async function checkCloudflareMiddleware() {
  const fetchAsset = async (req) => {
    const pathname = new URL(req.url).pathname;
    let filePath = path.join(DIST, pathname);
    if (fs.existsSync(filePath) && fs.statSync(filePath).isDirectory()) {
      filePath = path.join(filePath, "index.html");
    }
    if (!fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
      return new Response("Not Found", { status: 404 });
    }
    const ct = filePath.endsWith(".html")
      ? "text/html; charset=utf-8"
      : filePath.endsWith(".json")
        ? "application/json; charset=utf-8"
        : "text/plain; charset=utf-8";
    return new Response(fs.readFileSync(filePath), { status: 200, headers: { "Content-Type": ct } });
  };
  const invoke = (pathname, accept) => {
    const request = new Request(`https://spkaloud.stdy.blog${pathname}`, {
      headers: accept ? { Accept: accept } : {},
    });
    return onRequest({
      request,
      env: { ASSETS: { fetch: fetchAsset } },
      next: () => fetchAsset(request),
    });
  };

  const html = await invoke("/docs/cli/", "text/html");
  assert(html.status === 200 && (html.headers.get("content-type") || "").includes("text/html"), "Middleware HTML pass-through failed");
  assert((html.headers.get("vary") || "").includes("Accept"), "Middleware missing Vary: Accept on HTML");

  const md = await invoke("/docs/cli", "text/markdown");
  assert(md.status === 200 && (md.headers.get("content-type") || "").includes("text/markdown"), "Middleware Markdown negotiation failed");
  assert((md.headers.get("link") || "").includes("/docs/cli.md"), "Middleware missing canonical Link header");
  assert((await md.text()).includes("# CLI Reference"), "Middleware returned wrong Markdown content");

  const json = await invoke("/docs/cli.json", "text/markdown");
  assert(json.status === 200 && (json.headers.get("content-type") || "").includes("application/json"), "Middleware should keep cli.json as JSON");

  const missing = await invoke("/docs/nonexistent", "text/markdown");
  assert(missing.status === 404 && (await missing.text()).includes("llms.txt"), "Middleware 404 Markdown guidance failed");
}

async function checkServer() {
  const port = 4197;
  const child = spawn(process.execPath, [path.join(__dirname, "serve.mjs")], {
    env: { ...process.env, PORT: String(port) },
    stdio: ["ignore", "pipe", "pipe"],
  });

  await new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error("Server did not start in time")), 5000);
    child.stdout.on("data", (chunk) => {
      if (String(chunk).includes(String(port))) {
        clearTimeout(timer);
        resolve();
      }
    });
    child.on("exit", (code) => {
      clearTimeout(timer);
      reject(new Error(`Server exited early: ${code}`));
    });
  });

  try {
    const mdRes = await fetch(`http://127.0.0.1:${port}/ko/docs/reviewing/`, {
      headers: { Accept: "text/markdown" },
    });
    assert(mdRes.status === 200 && (mdRes.headers.get("content-type") || "").includes("text/markdown"), "Expected Korean markdown");
    assert((await mdRes.text()).includes("검토 워크플로"), "Unexpected Korean markdown body");

    const rootMdRes = await fetch(`http://127.0.0.1:${port}/`, {
      headers: { Accept: "text/markdown" },
    });
    assert(rootMdRes.status === 200 && (await rootMdRes.text()).includes("# spkaloud"), "Expected llms.txt at /");
  } finally {
    child.kill();
  }
}

await checkStatic();
await checkCloudflareMiddleware();
await checkServer();
console.log("All static links, anchors, EN/KO mirrors, videos, Cloudflare _middleware.js, and dev server checks passed.");
