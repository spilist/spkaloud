import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const SITE = path.resolve(__dirname, "..");
const MEDIA_OUT = path.join(SITE, "assets/media");
const DEMO = path.join(SITE, "assets/demo/compare");
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";

interface CardSpec {
  file: string;
  lang: "en" | "ko";
  kicker: string;
  title: string;
  sub: string;
  beforeLabel: string;
  afterLabel: string;
  url: string;
}

function dataUri(filePath: string): string {
  const b64 = fs.readFileSync(filePath).toString("base64");
  return `data:image/png;base64,${b64}`;
}

const beforeImg = dataUri(path.join(DEMO, "before/2300.png"));
const afterImg = dataUri(path.join(DEMO, "after/1800.png"));

const CARDS: CardSpec[] = [
  {
    file: "og-en.png",
    lang: "en",
    kicker: "macOS 15+ · MIT · 1.66 MB · Local-first",
    title: "Record your Mac screen & voice.<br>Show your agent before and after.",
    sub: "One local timeline of HEVC video, voice, 5s-rewind marks & host events — with /llms.txt and Accept: text/markdown.",
    beforeLabel: "Before · 2300 ms (01 / 24 bug)",
    afterLabel: "After · 1800 ms (18 / 24 fixed)",
    url: "spkaloud.stdy.blog",
  },
  {
    file: "og-ko.png",
    lang: "ko",
    kicker: "macOS 15+ · MIT · 1.66 MB · 로컬 우선",
    title: "Mac 화면과 목소리를 녹화하고,<br>에이전트와 수정 전후를 검증하세요.",
    sub: "HEVC 영상, 목소리, 5초 되돌림 메모, 외부 앱 이벤트를 로컬 타임라인 하나에 담고 /llms.txt · 마크다운 협상을 지원합니다.",
    beforeLabel: "수정 전 · 2300 ms (01 / 24 버그)",
    afterLabel: "수정 후 · 1800 ms (18 / 24 수정)",
    url: "spkaloud.stdy.blog/ko",
  },
];

function renderCardHtml(card: CardSpec): string {
  return `<!doctype html>
<html lang="${card.lang}">
<head>
<meta charset="utf-8">
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  html, body {
    width: 1200px;
    height: 630px;
    overflow: hidden;
    background: #f6f6f3;
    color: #121418;
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "Apple SD Gothic Neo", sans-serif;
    -webkit-font-smoothing: antialiased;
  }
  .wrap {
    width: 1200px;
    height: 630px;
    padding: 52px 58px 46px;
    display: flex;
    flex-direction: column;
    justify-content: space-between;
  }
  .top {
    display: flex;
    align-items: center;
    justify-content: space-between;
  }
  .brand {
    display: inline-flex;
    align-items: center;
    gap: 12px;
    font-size: 28px;
    font-weight: 750;
    letter-spacing: -0.025em;
  }
  .kicker {
    font-family: "SF Mono", ui-monospace, Menlo, monospace;
    font-size: 16px;
    font-weight: 600;
    color: #5b6372;
    background: #eceef2;
    padding: 8px 14px;
    border-radius: 999px;
    border: 1px solid #d5dae3;
  }
  .mid {
    display: grid;
    grid-template-columns: 1.05fr 0.95fr;
    gap: 36px;
    align-items: center;
  }
  h1 {
    font-size: ${card.lang === "ko" ? "44px" : "46px"};
    line-height: ${card.lang === "ko" ? "1.22" : "1.12"};
    letter-spacing: -0.032em;
    font-weight: 800;
    margin-bottom: 18px;
    word-break: keep-all;
  }
  .sub {
    font-size: 20px;
    line-height: 1.5;
    color: #4a5260;
    word-break: keep-all;
  }
  .pair {
    display: flex;
    flex-direction: column;
    gap: 14px;
  }
  .card {
    background: #ffffff;
    border-radius: 14px;
    overflow: hidden;
    border: 2px solid #dfe2e9;
    box-shadow: 0 8px 24px rgba(18, 20, 24, 0.08);
  }
  .card.bug { border-color: rgba(201, 54, 44, 0.48); }
  .card.fixed { border-color: rgba(25, 130, 69, 0.48); }
  .tag {
    font-family: "SF Mono", ui-monospace, Menlo, monospace;
    font-size: 14px;
    font-weight: 700;
    padding: 8px 14px;
    border-bottom: 1px solid #dfe2e9;
  }
  .card.bug .tag { background: rgba(201, 54, 44, 0.1); color: #c9362c; }
  .card.fixed .tag { background: rgba(25, 130, 69, 0.12); color: #198245; }
  .card img {
    width: 100%;
    height: 168px;
    object-fit: contain;
    background: #ffffff;
    display: block;
  }
  .bottom {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding-top: 16px;
    border-top: 1px solid #dfe2e9;
    font-family: "SF Mono", ui-monospace, Menlo, monospace;
    font-size: 17px;
    color: #4a5260;
  }
  .url {
    color: #121418;
    font-weight: 700;
  }
</style>
</head>
<body>
  <div class="wrap">
    <div class="top">
      <div class="brand">
        <svg width="34" height="30" viewBox="0 0 20 18" fill="none">
          <path d="M7.75 14 L4.5 16.7 L4.5 13.8 C2.25 13.15 1.4 11.7 1.4 9.4 L1.4 6 C1.4 2.85 3.1 1.5 6.5 1.5 L13.5 1.5 C16.9 1.5 18.6 2.85 18.6 6 L18.6 9.5 C18.6 12.5 16.9 14 13.5 14 Z" fill="#C9362C" stroke="#C9362C" stroke-width="1.4" stroke-linejoin="round" stroke-linecap="round"/>
          <path d="M5.35 7.45 V8.05 M8.45 6.45 V9.05 M11.55 5.35 V10.15 M14.65 6.8 V8.7" stroke="#ffffff" stroke-width="1.9" stroke-linecap="round"/>
        </svg>
        <span>spkaloud</span>
      </div>
      <div class="kicker">${card.kicker}</div>
    </div>
    <div class="mid">
      <div>
        <h1>${card.title}</h1>
        <p class="sub">${card.sub}</p>
      </div>
      <div class="pair">
        <div class="card bug">
          <div class="tag">${card.beforeLabel}</div>
          <img src="${beforeImg}" alt="">
        </div>
        <div class="card fixed">
          <div class="tag">${card.afterLabel}</div>
          <img src="${afterImg}" alt="">
        </div>
      </div>
    </div>
    <div class="bottom">
      <span class="url">${card.url}</span>
      <span>brew install spilist/spkaloud/spkaloud</span>
    </div>
  </div>
</body>
</html>`;
}

fs.mkdirSync(MEDIA_OUT, { recursive: true });
for (const card of CARDS) {
  const tmpHtml = path.join(MEDIA_OUT, `.${card.file}.tmp.html`);
  const outPng = path.join(MEDIA_OUT, card.file);
  fs.writeFileSync(tmpHtml, renderCardHtml(card));
  try {
    execFileSync(
      CHROME,
      [
        "--headless=new",
        "--disable-gpu",
        "--force-device-scale-factor=1",
        "--window-size=1200,630",
        `--screenshot=${outPng}`,
        `file://${tmpHtml}`,
      ],
      { stdio: "pipe" }
    );
  } finally {
    fs.rmSync(tmpHtml, { force: true });
  }
  console.log(`Generated ${outPng} (${fs.statSync(outPng).size} bytes)`);
}
