import { buildSync } from "esbuild";
import { deepStrictEqual } from "node:assert/strict";
import fs from "node:fs";
import crypto from "node:crypto";
import path from "node:path";
import { execFile, execFileSync, fork } from "node:child_process";
import { once } from "node:events";
import { setTimeout as delay } from "node:timers/promises";
import { fileURLToPath } from "node:url";
import { promisify } from "node:util";
import config from "../cloudflare.config.ts";
import { versioned } from "./versioned.ts";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "../..");
const SITE = path.resolve(__dirname, "..");
const DIST = path.resolve(__dirname, "../dist");

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) throw new Error(`Site check failed: ${msg}`);
}

function walk(dir: string, skip: string[] = []): string[] {
  const out: string[] = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (skip.includes(entry.name)) continue;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) out.push(...walk(full));
    else out.push(full);
  }
  return out;
}

function resolveLocal(href: string): string | null {
  const clean = href.split("#")[0].split("?")[0];
  if (!clean.startsWith("/")) return null;
  let candidate = path.join(DIST, clean);
  if (fs.existsSync(candidate) && fs.statSync(candidate).isDirectory()) {
    candidate = path.join(candidate, "index.html");
  }
  return candidate;
}

function validateHtmlDocument(html: string, file: string, idsByFile: Map<string, Set<string>>): void {
  const rel = path.relative(DIST, file);
  assert(!html.includes(ROOT), `Leaked local workspace path in ${rel}`);
  assert(!html.includes("::visual["), `Unrendered ::visual directive in ${rel}`);
  assert(!/\{#[a-zA-Z0-9_-]+\}/.test(html), `Unrendered heading anchor syntax in ${rel}`);
  const fileIds = idsByFile.get(file) ?? new Set<string>();
  for (const match of html.matchAll(/(?:href|src|poster|data-frame|data-copy-url)="([^"]+)"/g)) {
    const target = match[1];
    if (/^https?:\/\/|^mailto:/.test(target)) continue;
    if (target.startsWith("#")) {
      assert(fileIds.has(target.slice(1)), `Broken same-page anchor ${target} in ${rel}`);
      continue;
    }
    const [base, hash] = target.split("#");
    const resolved = resolveLocal(base);
    assert(resolved && fs.existsSync(resolved), `Broken link ${target} in ${rel}`);
    if (hash && idsByFile.has(resolved)) {
      assert(idsByFile.get(resolved)!.has(hash), `Broken cross-page anchor ${target} in ${rel}`);
    }
  }
  assert(html.includes('rel="alternate" type="text/markdown"'), `Missing markdown alternate link in ${rel}`);
}

function checkAssetsAndMedia(htmlFiles: string[]): void {
  const legacyJs = walk(SITE, ["dist", "node_modules", ".cache", ".cloudflare"])
    .filter((file) => file.endsWith(".js") || file.endsWith(".mjs"));
  assert(legacyJs.length === 0, `Unexpected .js/.mjs source files in site/: ${legacyJs.map((f) => path.relative(SITE, f)).join(", ")}`);

  const mediaAssets = [
    ...walk(path.join(SITE, "assets/media")),
    ...walk(path.join(ROOT, "docs/media")).filter((file) => path.basename(file).startsWith("guide-")),
  ];
  const shippedRefs =
    htmlFiles.map((f) => fs.readFileSync(f, "utf8")).join("\n") +
    "\n" +
    walk(path.join(DIST, "assets")).filter((f) => f.endsWith(".js")).map((f) => fs.readFileSync(f, "utf8")).join("\n");
  const ffprobe = fs.existsSync("/opt/homebrew/bin/ffprobe") ? "/opt/homebrew/bin/ffprobe" : "ffprobe";
  for (const asset of mediaAssets) {
    const name = path.basename(asset);
    assert(shippedRefs.includes(`/media/${name}`), `Orphaned media asset not referenced in shipped HTML/JS: ${name}`);
    if (name.endsWith(".mp4")) {
      try {
        const videoStream = execFileSync(
          ffprobe,
          ["-v", "error", "-count_frames", "-select_streams", "v:0", "-show_entries", "stream=codec_name,pix_fmt,width,height,nb_read_frames", "-of", "csv=p=0", asset],
          { encoding: "utf8" }
        ).trim();
        const [codec, w, h, pixFmt, frames] = videoStream.split(",");
        assert(codec === "h264" && pixFmt === "yuv420p" && Number(w) > 0 && Number(h) > 0 && Number(frames) > 0, `Invalid MP4 stream in ${name}: ${videoStream}`);
        const audioStreams = execFileSync(
          ffprobe,
          ["-v", "error", "-select_streams", "a", "-show_entries", "stream=index", "-of", "csv=p=0", asset],
          { encoding: "utf8" }
        ).trim();
        assert(audioStreams === "", `Unexpected audio track in web demo MP4 ${name} (must be silent)`);
      } catch (err) {
        if ((err as NodeJS.ErrnoException).code !== "ENOENT") throw err;
      }
    }
  }

  for (const report of ["comparison.html", "comparison.ko.html"]) {
    const html = fs.readFileSync(path.join(DIST, "demo/compare", report), "utf8");
    assert(html.includes("SAMPLE_BEFORE") && html.includes("SAMPLE_AFTER") && !/[0-9a-f]{64}/i.test(html), `Unexpected recording identifier in ${report}`);
    assert(!html.includes("<audio") && !html.includes("<script"), `Expected a silent, script-free demo in ${report}`);
    assert(!/\d+ ms\b/.test(html), `Unlabeled milliseconds in ${report}`);
    for (const image of html.matchAll(/(?:src|href)="([^"]+)"/g)) {
      assert(fs.existsSync(path.join(DIST, "demo/compare", image[1])), `Broken media in ${report}`);
    }
  }
}

async function checkStaticAndFalsifiability(): Promise<void> {
  for (const required of [
    "index.html",
    "ko/index.html",
    "404.html",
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
    "demo/compare/comparison.ko.html",
    "media/guide-en.mp4",
    "media/guide-ko.mp4",
    "media/annotate-en.mp4",
    "media/annotate-ko.mp4",
    "media/review-en.mp4",
    "media/review-ko.mp4",
    "media/share-en.mp4",
    "media/share-ko.mp4",
    "media/verify-en.mp4",
    "media/verify-ko.mp4",
    "media/og-en.png",
    "media/og-ko.png",
  ]) {
    const full = path.join(DIST, required);
    assert(fs.existsSync(full) && fs.statSync(full).size > 0, `Missing or empty ${required}`);
  }

  const llmsFull = fs.readFileSync(path.join(DIST, "llms-full.txt"), "utf8");
  const skillMatches = llmsFull.match(/# Connect a host/g) || [];
  assert(skillMatches.length === 1, `Expected SKILL.md once in llms-full.txt, got ${skillMatches.length}`);

  const cargo = fs.readFileSync(path.join(ROOT, "Cargo.toml"), "utf8");
  const cargoVersion = cargo.match(/^version\s*=\s*"([^"]+)"/m)?.[1];
  const formula = fs.readFileSync(path.join(ROOT, "Formula/spkaloud.rb"), "utf8");
  for (const locale of ["", "ko"]) {
    const landing = fs.readFileSync(path.join(DIST, locale, "index.html"), "utf8");
    const release = landing.match(/\/releases\/tag\/v([\d.]+)"/)?.[1];
    assert(release && formula.includes(`tag: "v${release}"`), "Release link differs from the Homebrew tag");
    if (cargoVersion && !cargoVersion.includes("-")) {
      assert(cargoVersion === release, "Stable Cargo version differs from the Homebrew tag");
    }
    const sizes = fs.readFileSync(path.join(DIST, locale, "docs/measurements/index.html"), "utf8");
    const markdown = fs.readFileSync(path.join(DIST, locale, "docs/measurements.md"), "utf8");
    for (const page of [landing, sizes, markdown]) {
      const content = page.replace(/<[^>]+>/g, " ");
      for (const size of ["2.2 MB", "5.7 MB", "55.2 MB", "166 MB", "331 MB"]) {
        assert(content.includes(size), `Missing ${size} on ${locale || "English"} storage guide`);
      }
      assert(content.includes(locale ? "예상치" : "estimates"), "Missing distinction between recordings and estimates");
      assert(content.includes(release), "Storage guide does not name the release");
      assert(!/measurements &|proof boundaries|bench-card|bar-list|Lean 4|TLA\+|검증 경계|1958 ms/i.test(content), "Technical data on a user page");
      assert(!page.includes("data-island="), "Developer interaction loaded on home or storage page");
    }
    assert(/class="hero-meta-inline".*href="#measurements".*2\.2 MB/.test(landing), "Storage missing from the first screen");
    const styles = fs.readFileSync(path.join(SITE, "styles/main.css"), "utf8");
    assert(/\.hero-meta-inline a\s*\{[^}]*text-decoration:\s*underline/.test(styles), "Storage inline link needs a non-color cue");
    assert(!fs.existsSync(path.join(DIST, "styles")) && !fs.existsSync(path.join(DIST, "client")), "Legacy mutable asset aliases must not be emitted");
    const assets = [...landing.matchAll(/\/assets\/(?:main\.[a-f0-9]{12}\.css|islands\.[a-f0-9]{12}\.css|client-[a-f0-9]{12}\/app\.js)/g)].map(match => match[0]);
    assert(new Set(assets).size === 3, "Landing assets are not fingerprinted");
    for (const asset of assets) {
      const file = path.join(DIST, asset);
      assert(fs.existsSync(file), `Missing fingerprinted asset ${asset}`);
      const hash = crypto.createHash("sha256").update(fs.readFileSync(file)).digest("hex").slice(0, 12);
      assert(asset.includes(hash), `Fingerprint mismatch for ${asset}`);
    }

    assert(landing.includes("spka menu") && landing.includes("brew install"), "Missing start command on landing page");
    assert(landing.includes(locale ? "/demo/compare/comparison.ko.html" : "/demo/compare/comparison.html"), "Wrong report language");
    for (const guide of ["", "install/", "recording/", "reviewing/"]) {
      const article = fs.readFileSync(path.join(DIST, locale, "docs", guide, "index.html"), "utf8");
      assert(!/data-island=|class="rail-card"|Lean 4|TLA\+|1958 ms/.test(article), `Technical data in ${locale} ${guide}`);
    }
    for (const guide of ["", "install/", "recording/", "reviewing/", "cli/", "host-events/", "agent-skill/"]) {
      const article = fs.readFileSync(path.join(DIST, locale, "docs", guide, "index.html"), "utf8");
      for (const pre of article.matchAll(/<pre\b([^>]*)>/g)) assert(pre[1].includes('class="wrap-code')||pre[1].includes('tabindex="0"'), `Scrollable code in ${locale} ${guide} needs keyboard focus`);
    }
    const cliGuide = fs.readFileSync(path.join(DIST, locale, "docs/cli.md"), "utf8");
    const sample = cliGuide.match(/\(\n  export SPKA_HOME[^]*?\n\)/)?.[0];
    const readme = fs.readFileSync(path.join(ROOT, locale ? "README.ko.md" : "README.md"), "utf8");
    assert(readme.includes(`/releases/tag/v${release})`), "README release link differs from the Homebrew tag");
    assert(sample && readme.includes(sample), "The CLI example differs from the README");
    const install = fs.readFileSync(path.join(DIST, locale, "docs/install.md"), "utf8");
    assert(install.includes(`stable ${release}`) || install.includes(`안정판 ${release}`), "Wrong stable version in install guide");
    assert(cargoVersion && install.includes(cargoVersion), "Install guide omits the build used in examples");
  }
  const cliText = fs.readFileSync(path.join(DIST, "docs/cli.json"), "utf8");
  assert(!cliText.includes(ROOT) && !cliText.includes("target/site-assets."), "Local paths in cli.json");
  const cliJson = JSON.parse(cliText) as {
    version: string;
    capabilities: string[];
    help: string;
    reviewHelp: string;
    sample: { inspect: { inputRevision: string; reviewCommand: string[] }; compareBeforeAfter: { beforeMs: number; afterMs: number; laterOffsetMs: number } };
  };
  assert(
    cliJson.version === cargoVersion,
    `cli.json version (${cliJson.version}) drifted from Cargo.toml (${cargoVersion}); run make site-assets`
  );
  for (const feature of ["annotation-outcomes", "export-if-revision", "open-if-revision", "compare-if-revision", "compare-manifest-revisions"]) {
    assert(cliJson.capabilities.includes(feature), `Missing ${feature} in cli.json`);
  }
  assert(cliJson.sample.inspect.inputRevision === "LOCAL_INPUT_REVISION", "Machine-specific input revision in cli.json");
  assert(cliJson.sample.inspect.reviewCommand[0] === "spka", "Local CLI path in the sample review command");
  assert(!/[0-9a-f]{64}/i.test(cliText), "Machine-specific revision in a CLI example");
  assert(
    cliJson.sample.compareBeforeAfter.beforeMs === 1958 && cliJson.sample.compareBeforeAfter.afterMs === 1420 &&
      cliJson.sample.compareBeforeAfter.laterOffsetMs === 380,
    "Unexpected real Before/After compare timestamps"
  );

  for (const candidate of [
    path.join(ROOT, "target/build/spkaloud.app/Contents/MacOS/spka"),
    path.join(ROOT, "target/release/spka"),
  ]) {
    if (fs.existsSync(candidate)) {
      const liveVersion = JSON.parse(execFileSync(candidate, ["--version", "--json"], { encoding: "utf8" })) as {
        version: string;
        capabilities: string[];
      };
      assert(cliJson.version === liveVersion.version, "Local spka version differs from cli.json");
      const liveHelp = execFileSync(candidate, ["--help"], { encoding: "utf8" });
      const liveReviewHelp = execFileSync(candidate, ["review", "--help"], { encoding: "utf8" });
      assert(
        JSON.stringify(cliJson.capabilities) === JSON.stringify(liveVersion.capabilities),
        "cli.json capabilities drifted from built spka; run make site-assets"
      );
      assert(cliJson.help === liveHelp, "cli.json --help drifted from built spka; run make site-assets");
      assert(cliJson.reviewHelp === liveReviewHelp, "cli.json review --help drifted from built spka; run make site-assets");
      break;
    }
  }

  const files = walk(DIST);
  const htmlFiles = files.filter((f) => f.endsWith(".html") && !f.includes(`${path.sep}demo${path.sep}`));
  const idsByFile = new Map<string, Set<string>>();
  for (const file of htmlFiles) {
    const html = fs.readFileSync(file, "utf8");
    idsByFile.set(file, new Set([...html.matchAll(/\bid="([^"]+)"/g)].map((m) => m[1])));
  }

  for (const file of htmlFiles) {
    validateHtmlDocument(fs.readFileSync(file, "utf8"), file, idsByFile);
  }

  for (const file of files.filter((f) => f.endsWith(".md") || f.endsWith(".txt"))) {
    const text = fs.readFileSync(file, "utf8");
    const rel = path.relative(DIST, file);
    assert(!text.includes("::visual["), `Leaked ::visual directive in ${rel}`);
    assert(!text.includes(ROOT), `Leaked local workspace path in ${rel}`);
  }

  checkAssetsAndMedia(htmlFiles);

  let rejectedBrokenAnchor = false;
  try {
    validateHtmlDocument(
      '<link rel="alternate" type="text/markdown" href="/llms.txt"><a href="/docs/cli/#deliberately-missing">bad</a>',
      path.join(DIST, "index.html"),
      idsByFile
    );
  } catch {
    rejectedBrokenAnchor = true;
  }
  assert(rejectedBrokenAnchor, "Falsifiability self-test failed: broken anchor was not rejected");
}

const deployed = "https://" + config.worker.domains[0];

function checkOutput() {
  const output = path.join(SITE, ".cloudflare/output/v1/workers/default");
  const worker = JSON.parse(fs.readFileSync(path.join(output, "worker.config.json"), "utf8"));
  assert(worker.name === "spkaloud" && worker.assets.runWorkerFirst === true, "Expected the spkaloud Worker on every route");
  assert(worker.workersDev === false && worker.previewUrls === false, "Unexpected alternative site");
  deepStrictEqual(worker.domains, ["spkaloud.stdy.blog"]);
  deepStrictEqual(worker.env, { ASSETS: { type: "assets" }, VERSION: { type: "version-metadata" } });
  execFileSync("diff", ["-qr", DIST, path.join(output, "assets")], { stdio: "inherit" });
}

async function visit(url: string, init: RequestInit) {
  for (let attempt = 0; ; attempt++) {
    try {
      return await fetch(url, { ...init, redirect: "manual", signal: AbortSignal.timeout(15000) });
    } catch (error) {
      const reset = error instanceof TypeError && (error.cause as NodeJS.ErrnoException)?.code === "ECONNRESET";
      if (!reset || attempt === 2) throw new Error("Could not load " + url, { cause: error });
      console.warn("Connection reset before response", url);
      await delay(500 * (attempt + 1));
    }
  }
}

async function checkWorker(base: string, version?: string) {
  const deadline = Date.now() + 60_000;
  if (base === deployed) {
    if (version) {
      const home = await versioned(() => visit(base + "/", { method: "HEAD" }), 200, version, deadline);
      assert(home.status === 200, "Home page returned " + home.status);
      assert(home.headers.get("x-spkaloud-version") === version, "Unexpected release at /");
    } else {
      const home = await visit(base + "/", { method: "HEAD" });
      assert(home.status === 200, "Home page returned " + home.status);
      const observed = home.headers.get("x-spkaloud-version");
      assert(observed, "Home page returned no release version");
      version = observed;
    }
  }
  const md = "text/markdown";
  const request = async (route: string, accept: string, type: string, status = 200, extra = {}) => {
    const headers = { Accept: accept, ...extra };
    const label = route + " (" + accept + ")";
    const follow = async () => {
      let response = await visit(base + route, { headers });
      if (response.status === 307 && !route.endsWith("/")) {
        assert(new URL(response.headers.get("location")!, base).href === base + route + "/", "Unexpected redirect at " + label);
        response = await visit(base + route + "/", { headers });
      }
      return response;
    };
    const response = await versioned(follow, status, version, deadline);
    assert(response.status === status, label + " returned " + response.status);
    if (version) assert(response.headers.get("x-spkaloud-version") === version, "Unexpected release at " + label);
    const mime = response.headers.get("content-type") || "";
    assert(mime.startsWith(type), label + " should return " + type);
    if (mime.startsWith("text/html")) assert(response.headers.get("cache-control")?.includes("no-transform"), "Mutable HTML at " + route);
    if (mime.startsWith(md) || mime.startsWith("text/html")) {
      assert(response.headers.get("vary")?.toLowerCase().split(/,\s*/).includes("accept"), label + " must vary by Accept");
    }
    return response;
  };
  async function compare(route: string, file: string, accept: string, type: string) {
    const response = await request(route, accept, type);
    if (type === md) assert(response.headers.get("link") === "<" + file + '>; rel="canonical"', "Wrong canonical link at " + route);
    const cache = response.headers.get("cache-control") ?? "";
    if (file.startsWith("/assets/")) {
      assert(cache.includes("max-age=31536000") && cache.includes("immutable"), "Missing immutable cache at " + route);
    }
    assert(fs.readFileSync(path.join(DIST, file)).equals(Buffer.from(await response.arrayBuffer())), route + " should serve " + file);
  }
  const files = walk(DIST).filter(file => path.basename(file) !== "_headers");
  const types: Record<string, string> = {
    ".html": "text/html", ".js": "text/javascript", ".css": "text/css", ".md": md,
    ".json": "application/json", ".mp4": "video/mp4",
  };
  for (let i = 0; i < files.length; i += 4) {
    const batch = await Promise.allSettled(files.slice(i, i + 4).map(async entry => {
      const file = "/" + path.relative(DIST, entry);
      const route = file.replace(/\/index\.html$/, "/").replace(/\.html$/, "");
      if (base === deployed) {
        const response = await visit(base.replace("https:", "http:") + route, { method: "HEAD" });
        assert(response.status === 301 && response.headers.get("location") === base + route, "Wrong HTTPS redirect at " + route);
      }
      await compare(route, file, "*/*", types[path.extname(file)] || "");
    }));
    for (const result of batch) if (result.status === "rejected") throw result.reason;
  }
  for (const dir of ["", "/ko", "/docs", "/ko/docs", "/docs/cli", "/ko/docs/reviewing"]) {
    const canonical = dir + (dir.endsWith("/docs") ? "/index.md" : dir.includes("/docs/") ? ".md" : "/llms.txt");
    for (const route of new Set([dir || "/", dir + "/", dir + "/.md", (dir || "/index") + ".md"])) {
      await compare(route, canonical, md, md);
      await compare(route, dir + "/index.html", "text/html;q=1, text/markdown;q=0.2", "text/html");
    }
  }
  await compare("/docs/cli.md", "/docs/cli.md", "text/html", md);
  await compare("/docs/cli/", "/docs/cli.md", "text/markdown;q=0.9, text/html;q=0.5", md);
  await compare("/docs/cli.json", "/docs/cli.json", md, "application/json");
  const missing = await request("/docs/nonexistent", md, md, 404);
  assert((await missing.text()).includes("llms.txt"), "Missing guide should point to the index");

  const movie = "/media/guide-ko.mp4";
  const file = fs.readFileSync(path.join(DIST, movie));
  for (const [range, start, end] of [["0-1", 0, 2], ["25-", 25, file.length], ["-6", file.length - 6, file.length]] as const) {
    const part = await request(movie, "*/*", "video/mp4", 206, { Range: "bytes=" + range });
    assert(part.headers.get("content-range") === `bytes ${start}-${end - 1}/${file.length}`, "Wrong movie range");
    assert(file.subarray(start, end).equals(Buffer.from(await part.arrayBuffer())), "Wrong bytes after seeking");
  }
  const past = await request(movie, "*/*", "", 416, { Range: "bytes=" + file.length + "-" });
  assert(past.headers.get("content-range") === "bytes */" + file.length, "Missing movie size");
}

async function checkRenderedGeometry(base: string) {
  const script = buildSync({
    entryPoints: [path.join(__dirname, "browser-check.ts")],
    write: false,
    bundle: true,
    format: "iife",
    globalName: "page",
    target: "es2022",
  }).outputFiles[0].text;
  const checks: readonly (readonly [string, number, boolean])[] = [
    ["/", 1440, false],
    ["/", 1440, true],
    ["/", 390, false],
    ["/ko/", 1440, true],
    ["/ko/", 390, false],
    ["/", 320, false],
    ["/ko/", 860, false],
    ["/docs/", 1440, false],
    ["/ko/docs/", 390, true],
    ["/docs/install/", 320, false],
    ["/ko/docs/recording/", 390, false],
    ["/docs/recording/", 1440, false],
    ["/docs/reviewing/", 1440, false],
    ["/docs/reviewing/", 1440, true],
    ["/docs/reviewing/", 390, false],
    ["/ko/docs/reviewing/", 1440, false],
    ["/docs/host-events/", 1440, false],
    ["/ko/docs/host-events/", 390, false],
    ["/docs/architecture/", 1440, false],
    ["/docs/measurements/", 1440, false],
    ["/ko/docs/measurements/", 390, false],
    ["/docs/measurements/", 320, true],
    ["/ko/docs/cli/", 1440, false],
    ["/docs/cli/", 390, false],
    ["/ko/docs/cli/", 390, true],
    ["/demo/compare/comparison.html", 1280, false],
    ["/demo/compare/comparison.ko.html", 390, false],
  ];
  if (process.platform === "darwin") {
    const probeSrc = path.join(__dirname, "Probe.swift");
    const probeBin = path.join(ROOT, "target/site-geometry-probe");
    fs.mkdirSync(path.dirname(probeBin), { recursive: true });
    execFileSync("/usr/bin/xcrun", ["swiftc", probeSrc, "-o", probeBin], { stdio: "pipe" });
    for (const [route, width, noJs] of checks) {
      const probeArgs = [`${base}${route}`, String(width), ...(noJs ? ["nojs"] : [])];
      const probe = promisify(execFile)(probeBin, probeArgs);
      probe.child.stdin?.end(`${script}\nreturn await page.check(noJs);`);
      const { stdout } = await probe;
      assert(stdout.trim() === "ok", `Browser checks failed at ${route} (${width}px)`);
    }
    fs.rmSync(probeBin, { force: true });
    return;
  }

  const { chromium, webkit } = await import("playwright-core");
  for (const engine of [webkit, chromium]) {
    const browser = await engine.launch();
    try {
      for (const [route, width, noJs] of checks) {
        const tab = await browser.newPage({ viewport: { width, height: 900 }, javaScriptEnabled: !noJs });
        const label = `${engine.name()} ${route} ${width}px${noJs ? " without JavaScript" : ""}`;
        try {
          await tab.goto(base + route);
          const result = await Promise.race([
            tab.evaluate(`(async noJs => { ${script}\nreturn await page.check(noJs); })(${noJs})`),
            delay(60_000, "timeout", { ref: false }),
          ]);
          assert(result === "ok", String(result));
        } catch (error) {
          throw new Error(label, { cause: error });
        } finally {
          await tab.close();
        }
      }
      console.log(engine.name(), checks.length, "browser checks passed");
    } finally {
      await browser.close();
    }
  }
}

if (process.argv[2] === "--deployed") {
  await checkWorker(deployed, process.argv[3]);
  console.log("Deployed files, guides and video ranges match this build.");
} else {
  checkOutput();
  await checkStaticAndFalsifiability();
  const server = fork(new URL("./serve.ts", import.meta.url), { cwd: SITE });
  const closed = once(server, "exit");
  try {
    const [base] = await Promise.race([once(server, "message"), closed]);
    assert(typeof base === "string", "The built Worker did not start");
    const origin = new URL(base).origin;
    await checkWorker(origin);
    await checkRenderedGeometry(origin);
  } finally {
    if (server.connected) server.disconnect();
    await closed;
  }
  console.log("Site links, bilingual guides, media, CLI, built Worker and WebKit interactions passed.");
}
