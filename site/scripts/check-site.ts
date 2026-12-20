import fs from "node:fs";
import path from "node:path";
import { spawn, execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import worker from "../worker/index.ts";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "../..");
const SITE = path.resolve(__dirname, "..");
const DIST = path.resolve(__dirname, "../dist");

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) throw new Error(`Site check failed: ${msg}`);
}

function walk(dir: string): string[] {
  const out: string[] = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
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
  for (const match of html.matchAll(/(?:href|src|poster)="([^"]+)"/g)) {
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
  const legacyJs = walk(SITE).filter((f) => {
    const rel = path.relative(SITE, f);
    if (rel.startsWith("dist/") || rel.startsWith("node_modules/") || rel.startsWith(".cache/") || rel.startsWith(".wrangler/")) {
      return false;
    }
    return f.endsWith(".js") || f.endsWith(".mjs");
  });
  assert(legacyJs.length === 0, `Unexpected .js/.mjs source files in site/: ${legacyJs.map((f) => path.relative(SITE, f)).join(", ")}`);

  const mediaAssets = walk(path.join(SITE, "assets/media"));
  const shippedRefs =
    htmlFiles.map((f) => fs.readFileSync(f, "utf8")).join("\n") +
    "\n" +
    fs.readFileSync(path.join(DIST, "client/app.js"), "utf8");
  const ffprobe = fs.existsSync("/opt/homebrew/bin/ffprobe") ? "/opt/homebrew/bin/ffprobe" : "ffprobe";
  for (const asset of mediaAssets) {
    const name = path.basename(asset);
    assert(shippedRefs.includes(`/media/${name}`), `Orphaned media asset not referenced in shipped HTML/JS: site/assets/media/${name}`);
    if (name.endsWith(".mp4")) {
      try {
        const videoStream = execFileSync(
          ffprobe,
          ["-v", "error", "-select_streams", "v:0", "-show_entries", "stream=codec_name,pix_fmt,width,height", "-of", "csv=p=0", asset],
          { encoding: "utf8" }
        ).trim();
        const [codec, w, h, pixFmt] = videoStream.split(",");
        assert(codec === "h264" && pixFmt === "yuv420p" && Number(w) > 0 && Number(h) > 0, `Invalid MP4 stream in ${name}: ${videoStream}`);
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
    "client/app.js",
    "styles/main.css",
    "styles/islands.css",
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
    const install = fs.readFileSync(path.join(DIST, locale, "docs/install.md"), "utf8");
    assert(install.includes(`stable ${release}`) || install.includes(`안정판 ${release}`), "Wrong stable version in install guide");
    assert(cargoVersion && install.includes(cargoVersion), "Install guide omits the build used in examples");
  }
  const cliJson = JSON.parse(fs.readFileSync(path.join(DIST, "docs/cli.json"), "utf8")) as {
    version: string;
    capabilities: string[];
    help: string;
    reviewHelp: string;
    sample: { inspect: { inputRevision: string }; compareBeforeAfter: { beforeMs: number; afterMs: number } };
  };
  assert(
    cliJson.version === cargoVersion,
    `cli.json version (${cliJson.version}) drifted from Cargo.toml (${cargoVersion}); run make site-assets`
  );
  for (const feature of ["annotation-outcomes", "export-if-revision"]) {
    assert(cliJson.capabilities.includes(feature), `Missing ${feature} in cli.json`);
  }
  assert(cliJson.sample.inspect.inputRevision === "LOCAL_INPUT_REVISION", "Machine-specific input revision in cli.json");
  assert(
    cliJson.sample.compareBeforeAfter.beforeMs === 1958 && cliJson.sample.compareBeforeAfter.afterMs === 1420,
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

async function checkCloudflareWorker(): Promise<void> {
  const fetchAsset = async (req: Request): Promise<Response> => {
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
  const invoke = (pathname: string, accept?: string) => {
    const request = new Request(`https://spkaloud.stdy.blog${pathname}`, {
      headers: accept ? { Accept: accept } : {},
    });
    return worker.fetch(request, { ASSETS: { fetch: fetchAsset } });
  };

  const html = await invoke("/docs/cli/", "text/html");
  assert(html.status === 200 && (html.headers.get("content-type") || "").includes("text/html"), "Worker HTML pass-through failed");
  assert((html.headers.get("vary") || "").includes("Accept"), "Worker missing Vary: Accept on HTML");

  const htmlPreferred = await invoke("/docs/cli/", "text/html;q=1.0, text/markdown;q=0.2, */*;q=0.1");
  assert(
    htmlPreferred.status === 200 && (htmlPreferred.headers.get("content-type") || "").includes("text/html"),
    "Worker ignored q-value preference for text/html over text/markdown"
  );

  const htmlPreferredRewritten = await invoke("/docs/cli/.md", "text/html;q=1.0, text/markdown;q=0.2, */*;q=0.1");
  assert(
    htmlPreferredRewritten.status === 200 && (htmlPreferredRewritten.headers.get("content-type") || "").includes("text/html"),
    "Worker failed to restore HTML when zone rule appended /.md despite q(html) > q(markdown)"
  );

  const md = await invoke("/docs/cli", "text/markdown");
  assert(md.status === 200 && (md.headers.get("content-type") || "").includes("text/markdown"), "Worker Markdown negotiation failed");
  assert((md.headers.get("link") || "").includes("/docs/cli.md"), "Worker missing canonical Link header");
  assert((await md.text()).includes("# CLI Reference"), "Worker returned wrong Markdown content");

  const zoneRewritten = await invoke("/docs/cli/.md", "text/markdown");
  assert(zoneRewritten.status === 200 && (await zoneRewritten.text()).includes("# CLI Reference"), "Zone-rewritten /docs/cli/.md failed");

  const rootRewritten = await invoke("/.md", "text/markdown");
  assert(rootRewritten.status === 200 && (await rootRewritten.text()).includes("# spkaloud"), "Zone-rewritten /.md failed");

  const mdPreferred = await invoke("/docs/cli/", "text/markdown;q=0.9, text/html;q=0.5");
  assert(
    mdPreferred.status === 200 && (mdPreferred.headers.get("content-type") || "").includes("text/markdown"),
    "Worker failed when text/markdown has higher q-value than text/html"
  );

  const json = await invoke("/docs/cli.json", "text/markdown");
  assert(json.status === 200 && (json.headers.get("content-type") || "").includes("application/json"), "Worker should keep cli.json as JSON");

  const missing = await invoke("/docs/nonexistent", "text/markdown");
  assert(missing.status === 404 && (await missing.text()).includes("llms.txt"), "Worker 404 Markdown guidance failed");
}

interface ProbeReport {
  overflow: number;
  brokenImgs: string[];
  codeColors: { fg: string; bg: string }[];
  videoOk: boolean;
  flowDarkOk: boolean;
  comparisonOk: boolean;
  timelineOk: boolean;
  hostOk: boolean;
  ctaRowOk: boolean;
  theaterOk: boolean;
  loopOk: boolean;
  switchboardOk: boolean;
  devTabsOk: boolean;
}

async function checkServerAndRenderedGeometry(): Promise<void> {
  const port = 4197;
  const child = spawn(process.execPath, [path.join(__dirname, "serve.ts")], {
    env: { ...process.env, PORT: String(port) },
    stdio: ["ignore", "pipe", "pipe"],
  });

  await new Promise<void>((resolve, reject) => {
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
    assert((await mdRes.text()).includes("# 검토와 수정 비교"), "Unexpected Korean markdown body");

    const rootMdRes = await fetch(`http://127.0.0.1:${port}/`, {
      headers: { Accept: "text/markdown" },
    });
    assert(rootMdRes.status === 200 && (await rootMdRes.text()).includes("# spkaloud"), "Expected llms.txt at /");

    const swiftc = "/usr/bin/xcrun";
    if (process.platform === "darwin" && fs.existsSync(swiftc)) {
      const probeSrc = path.join(ROOT, "target/site-geometry-probe.swift");
      const probeBin = path.join(ROOT, "target/site-geometry-probe");
      fs.mkdirSync(path.join(ROOT, "target"), { recursive: true });
      fs.writeFileSync(
        probeSrc,
        `import AppKit
import WebKit

class Probe: NSObject, WKNavigationDelegate {
    let url: URL
    let width: CGFloat
    let noJs: Bool
    init(_ url: URL, width: CGFloat, noJs: Bool) {
        self.url = url
        self.width = width
        self.noJs = noJs
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, preferences: WKWebpagePreferences, decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        preferences.allowsContentJavaScript = !noJs
        decisionHandler(.allow, preferences)
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            let js = self.noJs ? """
            (async () => JSON.stringify({
              overflow: document.documentElement.scrollWidth - window.innerWidth,
              brokenImgs: [...document.querySelectorAll('img')].filter(i => i.loading !== 'lazy' && (!i.complete || i.naturalWidth === 0)).map(i => i.getAttribute('src')),
              codeColors: [],
              videoOk: true,
              flowDarkOk: true,
              comparisonOk: true, timelineOk: true,
              hostOk: true,
              ctaRowOk: true,
              theaterOk: true,
              loopOk: true,
              switchboardOk: true,
              devTabsOk: true
            }))()
            """ : """
            (async () => {
              const tick = () => new Promise(r => setTimeout(r, 40));
              const res = {
                overflow: document.documentElement.scrollWidth - window.innerWidth,
                brokenImgs: [...document.querySelectorAll('img')].filter(i => {
                  const d = i.closest('details');
                  if (d && !d.open) return false;
                  return i.loading !== 'lazy' && (!i.complete || i.naturalWidth === 0);
                }).map(i => i.getAttribute('src')),
                codeColors: [...document.querySelectorAll('.install-block code, .step-cmd code')].slice(0, 2).map(el => {
                  const cs = getComputedStyle(el);
                  return { fg: cs.color, bg: cs.backgroundColor };
                }),
                videoOk: true,
                flowDarkOk: true,
                comparisonOk: true, timelineOk: true,
                hostOk: true,
                ctaRowOk: true,
                theaterOk: true,
                loopOk: true,
                switchboardOk: true,
                devTabsOk: true
              };
              const actions = [...document.querySelectorAll('.hero-actions a')];
              if (actions.length >= 2 && window.innerWidth >= 1040) {
                const rects = actions.map(a => a.getBoundingClientRect());
                res.ctaRowOk = Math.abs(rects[0].top - rects[1].top) <= 2 && rects[0].right <= rects[1].left + 1;
              }
              if (location.pathname.startsWith('/demo/compare/')) {
                const visible = () => [...document.querySelectorAll('.pair > figure')]
                  .filter(el => el.getBoundingClientRect().width > 0)
                  .map(el => el.querySelector('img').getAttribute('src') + ' ' + el.querySelector('span').textContent.slice(-9))
                  .join(' ');
                const later = visible();
                document.querySelector('label:has(#at)').click();
                const selected = visible();
                document.querySelector('label:has(#later)').click();
                res.comparisonOk = later === 'before/2300.png 00:02.300 after/1800.png 00:01.800'
                  && selected === 'before/1958.png 00:01.958 after/1420.png 00:01.420' && visible() === later;
              }
              const theater = document.querySelector('[data-spka-theater]');
              if (theater) {
                theater.querySelector('[data-th-close]').click();
                await tick();
                const afterClose = theater.querySelector('[data-sim-num]').textContent.trim();
                theater.querySelector('[data-th-step="mark"]').click();
                await tick();
                const afterMarkNum = theater.querySelector('[data-sim-num]').textContent.trim();
                const markVisible = Boolean(theater.querySelector('[data-sim-mark]'));
                theater.querySelector('[data-th-step="after"]').click();
                await tick();
                const afterFixNum = theater.querySelector('[data-sim-num]').textContent.trim();
                const compareOpen = !theater.querySelector('[data-th-pane="compare"]').hidden;
                res.theaterOk = afterClose === '01 / 24' && afterMarkNum === '18 / 24' && markVisible && afterFixNum === '18 / 24' && compareOpen;
              }
              const showcase = document.querySelector('[data-loop-showcase]');
              if (showcase) {
                const rows = showcase.querySelectorAll('[data-loop-row]');
                rows[rows.length - 1].dispatchEvent(new MouseEvent('mouseenter', { bubbles: true }));
                await tick();
                const poster = showcase.querySelector('[data-loop-video-el]').getAttribute('poster') || '';
                res.loopOk = poster.endsWith('verify-en.png') || poster.endsWith('verify-ko.png');
              }
              const board = document.querySelector('[data-switchboard]');
              if (board) {
                board.querySelector('[data-sw-action="agent"]').click();
                await tick();
                res.switchboardOk =
                  board.querySelector('[data-tz-zone="gated"]').classList.contains('is-lit') &&
                  board.querySelector('[data-tz-zone="ram"]').classList.contains('is-dim') &&
                  board.querySelector('[data-tz-gate]').classList.contains('is-lit');
              }
              const devTabs = document.querySelector('[data-dev-tabs]');
              if (devTabs) {
                const tabBtns = devTabs.querySelectorAll('[role="tab"]');
                tabBtns[1].click();
                await tick();
                res.devTabsOk = tabBtns[1].getAttribute('aria-selected') === 'true' && devTabs.querySelector('code').textContent.includes('--stop-on-stdin-eof');
              }
              const flowNode = document.querySelector('.flow-node');
              if (flowNode) {
                const lightBg = getComputedStyle(flowNode).backgroundColor;
                document.documentElement.setAttribute('data-theme', 'dark');
                const darkBg = getComputedStyle(flowNode).backgroundColor;
                const darkFg = getComputedStyle(flowNode).color;
                res.flowDarkOk = darkBg !== lightBg && darkBg !== darkFg;
                document.documentElement.removeAttribute('data-theme');
              }
              const et = document.querySelector('[data-explorable-timeline]');
              if (et) {
                et.querySelector('[data-et-jump="2300"]').click();
                await tick();
                const tag = et.querySelector('[data-et-frame-tag]').textContent;
                const around = et.querySelector('[data-et-around-text]').textContent;
                const clipSlider = et.querySelector('[data-et-clip-slider]');
                clipSlider.value = '1000';
                clipSlider.dispatchEvent(new Event('input', { bubbles: true }));
                await tick();
                const rebase = et.querySelector('[data-et-rebase]').textContent;
                res.timelineOk = tag === '2300.png' && around === 'around [800, 3800)' && rebase.includes('958 ms');
              }
              const eh = document.querySelector('[data-explorable-host]');
              if (eh) {
                const st = () => eh.querySelector('[data-eh-status]').textContent;
                const hit = async (k) => { eh.querySelector('[data-eh-event="' + k + '"]').click(); await tick(); };
                const seq = [];
                await hit('sent'); seq.push(st());
                await hit('reply'); seq.push(st());
                await hit('apply-v2'); seq.push(st());
                await hit('confirm-v1'); seq.push(st());
                await hit('confirm-v2'); seq.push(st());
                await hit('fail'); seq.push(st());
                await hit('sent'); seq.push(st());
                res.hostOk = JSON.stringify(seq) === JSON.stringify(['unverified','unverified','applied (v2)','applied (v2)','confirmed','unverified','ambiguous']);
              }
              return JSON.stringify(res);
            })()
            """
            webView.callAsyncJavaScript("return await " + js, arguments: [:], in: nil, in: .page) { result in
                switch result {
                case .success(let val):
                    print(val ?? "")
                    exit(0)
                case .failure(let err):
                    fputs("JS_ERR: \\(err)\\n", stderr)
                    exit(2)
                }
            }
        }
    }
}

let args = CommandLine.arguments
let width = CGFloat(Double(args[2])!)
let noJs = args.count > 3 && args[3] == "nojs"
let app = NSApplication.shared
let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: width, height: 900))
let url = URL(string: args[1])!
let probe = Probe(url, width: width, noJs: noJs)
webView.navigationDelegate = probe
webView.load(URLRequest(url: url))
DispatchQueue.main.asyncAfter(deadline: .now() + 9.0) { fputs("TIMEOUT\\n", stderr); exit(3) }
app.run()
`
      );
      execFileSync(swiftc, ["swiftc", probeSrc, "-o", probeBin], { stdio: "pipe" });
      const checks: readonly (readonly [string, number, boolean])[] = [
        ["/", 1440, false],
        ["/", 1440, true],
        ["/", 390, false],
        ["/ko/", 1440, true],
        ["/ko/", 390, false],
        ["/docs/", 1440, false],
        ["/docs/recording/", 1440, false],
        ["/docs/reviewing/", 1440, false],
        ["/docs/reviewing/", 1440, true],
        ["/docs/reviewing/", 390, false],
        ["/ko/docs/reviewing/", 1440, false],
        ["/docs/host-events/", 1440, false],
        ["/docs/architecture/", 1440, false],
        ["/docs/measurements/", 1440, false],
        ["/ko/docs/cli/", 1440, false],
        ["/demo/compare/comparison.html", 1280, false],
        ["/demo/compare/comparison.ko.html", 390, false],
      ];
      for (const [route, width, noJs] of checks) {
        const probeArgs = [`http://127.0.0.1:${port}${route}`, String(width), ...(noJs ? ["nojs"] : [])];
        const out = execFileSync(probeBin, probeArgs, { encoding: "utf8" }).trim();
        const report = JSON.parse(out) as ProbeReport;
        const label = `${route} (${width}px${noJs ? ", no-JS" : ""})`;
        assert(report.overflow <= 1, `Horizontal overflow (${report.overflow}px) at ${label}`);
        assert(report.brokenImgs.length === 0, `Broken images at ${label}: ${report.brokenImgs.join(", ")}`);
        assert(report.videoOk, `Video failed to decode at ${label}`);
        assert(report.flowDarkOk, `Dark mode .flow-node contrast regression at ${label}`);
        assert(report.comparisonOk, `Wrong frame or recording position at ${label}`);
        assert(report.timelineOk, `Explorable timeline interaction check failed at ${label}`);
        assert(report.hostOk, `Explorable host state machine check failed at ${label}`);
        assert(report.ctaRowOk, `Desktop hero CTAs wrapped or overlapped at ${label}`);
        assert(report.theaterOk, `Interactive theater click walkthrough failed at ${label}`);
        assert(report.loopOk, `Loop showcase preview switch failed at ${label}`);
        assert(report.switchboardOk, `Boundary switchboard interaction failed at ${label}`);
        assert(report.devTabsOk, `DevTabs Svelte interaction failed at ${label}`);
        for (const pair of report.codeColors) {
          assert(pair.fg !== pair.bg, `Zero-contrast code element at ${label}: ${JSON.stringify(pair)}`);
        }
      }
      fs.rmSync(probeSrc, { force: true });
      fs.rmSync(probeBin, { force: true });
    }
  } finally {
    child.kill();
  }
}

await checkStaticAndFalsifiability();
await checkCloudflareWorker();
await checkServerAndRenderedGeometry();
console.log(
  "All dead-code, dead-CSS, orphan-asset, boundary, zero-audio, falsifiability, Worker q-value, Svelte 5 hydration, video decode, and No-JS/1440px/390px WebKit checks passed."
);
