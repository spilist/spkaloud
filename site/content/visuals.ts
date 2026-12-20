import { MEASURED, type Locale } from "./i18n.ts";
import type { IslandName } from "../ssr.ts";

export type IslandRenderer = (name: IslandName, lang: Locale) => string;

export function renderVisual(name: string, lang: Locale, renderIsland: IslandRenderer): string {
  const ko = lang === "ko";
  switch (name) {
    case "jtbd-flow":
      return `<figure class="visual-block">
  <div class="flow-grid" role="list">
    <a class="flow-node" href="${ko ? "/ko/docs/recording/" : "/docs/recording/"}">
      <span class="flow-step">01</span>
      <strong>${ko ? "범위 선택 · 녹화" : "Start"}</strong>
      <span class="flow-sub">${ko ? "창·앱·영역 고정" : "Window, app, region"}</span>
      <code>spka start</code>
    </a>
    <a class="flow-node" href="${ko ? "/ko/docs/recording/#annotations" : "/docs/recording/#annotations"}">
      <span class="flow-step">02</span>
      <strong>${ko ? "정지 · 영역 메모" : "Annotate"}</strong>
      <span class="flow-sub">${ko ? "5초 되돌려 표시" : "Freeze, rewind 5s"}</span>
      <code>⌃⌥A</code>
    </a>
    <a class="flow-node" href="${ko ? "/ko/docs/reviewing/" : "/docs/reviewing/"}">
      <span class="flow-step">03</span>
      <strong>${ko ? "페이지 · 원음 검토" : "Review"}</strong>
      <span class="flow-sub">${ko ? "1분 화면판 + ±2초" : "1-min sheets + audio"}</span>
      <code>spka review</code>
    </a>
    <a class="flow-node" href="${ko ? "/ko/docs/cli/#export" : "/docs/cli/#export"}">
      <span class="flow-step">04</span>
      <strong>${ko ? "구간 발췌 · 공유" : "Share"}</strong>
      <span class="flow-sub">${ko ? "0ms 재정렬 · 트랙 선택" : "Rebased cut, local only"}</span>
      <code>spka clip</code>
    </a>
    <a class="flow-node" href="${ko ? "/ko/docs/reviewing/#compare" : "/docs/reviewing/#compare"}">
      <span class="flow-step">05</span>
      <strong>${ko ? "전후 나란히 검증" : "Verify"}</strong>
      <span class="flow-sub">${ko ? "동작 + 직후 결과 대조" : "Action + outcome HTML"}</span>
      <code>spka compare</code>
    </a>
  </div>
  <figcaption>${ko ? "JTBD 5단계 파이프라인 — 각 단계는 같은 로컬 spka 명령과 산출물을 공유합니다." : "Five-stage JTBD pipeline — each stage links directly to its command, artifact and doc."}</figcaption>
</figure>`;

    case "permissions-visual":
      return `<figure class="visual-block">
  <img class="doc-img" src="/media/${ko ? "permissions-ko.png" : "permissions-en.png"}" alt="${ko ? "화면 필수, 마이크·입력 모니터링 선택 권한 안내" : "Screen required; microphone and Input Monitoring optional"}" loading="lazy">
  <figcaption>${ko ? "화면 권한만 필수입니다. 마이크와 입력 모니터링은 필요할 때만 켭니다." : "Only screen capture is required. Microphone and Input Monitoring stay optional."}</figcaption>
</figure>`;

    case "recording-videos":
      return `<figure class="visual-block">
  <div class="media-pair">
    <div>
      <video class="doc-video" muted loop playsinline controls preload="metadata" poster="/media/${ko ? "guide-ko.png" : "guide-en.png"}">
        <source src="/media/${ko ? "guide-ko.mp4" : "guide-en.mp4"}" type="video/mp4">
      </video>
      <div class="media-caption">${ko ? "01 · 창 선택, 녹화, 중지 (12초)" : "01 · Pick scope, narrate, stop (12s)"}</div>
    </div>
    <div>
      <video class="doc-video" muted loop playsinline controls preload="metadata" poster="/media/${ko ? "annotate-ko.png" : "annotate-en.png"}">
        <source src="/media/${ko ? "annotate-ko.mp4" : "annotate-en.mp4"}" type="video/mp4">
      </video>
      <div class="media-caption">${ko ? "02 · ⌃⌥A 장면 정지, 5초 되돌리기, 메모 저장 (8초)" : "02 · ⌃⌥A freeze, 5s rewind, synced mark (8s)"}</div>
    </div>
  </div>
</figure>`;

    case "controls-visual":
      return `<figure class="visual-block">
  <img class="doc-img" src="/media/${ko ? "controls-ko.png" : "controls-en.png"}" alt="${ko ? "음량 파형, 재생 표시와 구간 손잡이가 있는 검토 창" : "Review window with audio peaks, a playback mark and selection handles"}" loading="lazy">
  <figcaption>${ko ? "0.9초부터 3.6초까지 선택한 합성 예제입니다. 파란 밑줄은 2초까지 재생한 구간입니다." : "The synthetic example selects 0.9–3.6 s. The blue line shows playback through 2 s."}</figcaption>
</figure>`;

    case "explorable-timeline":
      return renderIsland("timeline", lang);

    case "boundary-switchboard":
      return renderIsland("switchboard", lang);

    case "page-overlap-diagram":
      return `<figure class="visual-block">
  <svg class="diagram-svg" viewBox="0 0 680 156" role="img" aria-label="${ko ? "1분 페이지 분할과 앞뒤 2초 문맥 겹침 다이어그램" : "One-minute page partition with 2-second context overlap"}">
    <text x="12" y="22" font-size="11" font-weight="600" fill="var(--ink)" font-family="ui-monospace, monospace">${ko ? "페이지 1 · pageMs [0, 60000)" : "Page 1 · pageMs [0, 60000)"}</text>
    <rect x="12" y="30" width="320" height="22" rx="4" fill="var(--blue)" opacity="0.22" stroke="var(--blue)" stroke-width="1.2"/>
    <rect x="332" y="30" width="44" height="22" rx="4" fill="var(--amber)" opacity="0.22" stroke="var(--amber)" stroke-dasharray="3 2"/>
    <text x="172" y="45" font-size="10.5" fill="var(--ink)" text-anchor="middle" font-family="ui-monospace, monospace">0 – 60,000 ms (owned)</text>
    <text x="354" y="45" font-size="9.5" fill="var(--amber)" text-anchor="middle" font-family="ui-monospace, monospace">+2s</text>

    <text x="332" y="76" font-size="11" font-weight="600" fill="var(--ink)" font-family="ui-monospace, monospace">${ko ? "페이지 2 · pageMs [60000, 120000)" : "Page 2 · pageMs [60000, 120000)"}</text>
    <rect x="288" y="84" width="44" height="22" rx="4" fill="var(--amber)" opacity="0.22" stroke="var(--amber)" stroke-dasharray="3 2"/>
    <rect x="332" y="84" width="320" height="22" rx="4" fill="var(--blue)" opacity="0.22" stroke="var(--blue)" stroke-width="1.2"/>
    <text x="310" y="99" font-size="9.5" fill="var(--amber)" text-anchor="middle" font-family="ui-monospace, monospace">-2s</text>
    <text x="492" y="99" font-size="10.5" fill="var(--ink)" text-anchor="middle" font-family="ui-monospace, monospace">60,000 – 120,000 ms (owned)</text>

    <line x1="332" y1="24" x2="332" y2="124" stroke="var(--red)" stroke-width="1.8"/>
    <circle cx="332" cy="95" r="4.5" fill="var(--red)"/>
    <text x="332" y="140" font-size="10.5" font-weight="600" fill="var(--red)" text-anchor="middle" font-family="ui-monospace, monospace">${ko ? "60,000 ms 메모 → 페이지 2만 소유 (중복 없음, 앞 2초 음성은 contextMs에 포함)" : "Note at 60,000 ms → owned by Page 2 only (never duplicated; -2s lead-in in contextMs)"}</text>
  </svg>
</figure>`;

    case "small-multiples-compare":
      return `<figure class="visual-block">
  <div class="multiples-grid">
    <div class="multiple-cell">
      <div class="multiple-tag">Before · 1958 ms (${ko ? "동작 정렬" : "aligned action"})</div>
      <img src="/demo/compare/before/1958.png" alt="Before at 1958 ms" loading="lazy">
    </div>
    <div class="multiple-cell">
      <div class="multiple-tag">After · 1420 ms (${ko ? "동작 정렬" : "aligned action"})</div>
      <img src="/demo/compare/after/1420.png" alt="After at 1420 ms" loading="lazy">
    </div>
    <div class="multiple-cell is-bug">
      <div class="multiple-tag is-red">Before · 2300 ms (${ko ? "직후: 01 / 24 버그" : "outcome: 01 / 24 bug"})</div>
      <img src="/demo/compare/before/2300.png" alt="Before outcome at 2300 ms" loading="lazy">
    </div>
    <div class="multiple-cell is-fixed">
      <div class="multiple-tag is-green">After · 1800 ms (${ko ? "직후: 18 / 24 수정" : "outcome: 18 / 24 fixed"})</div>
      <img src="/demo/compare/after/1800.png" alt="After outcome at 1800 ms" loading="lazy">
    </div>
  </div>
  <figcaption>${ko ? "실제 spka compare --event closePreview 출력의 Small Multiples 대조. " : "Small multiples from real spka compare --event closePreview output. "}<a href="/demo/compare/comparison.html" target="_blank" rel="noopener">${ko ? "전체 comparison.html 열기 ↗" : "Open full comparison.html ↗"}</a></figcaption>
</figure>`;

    case "explorable-host-state":
      return `${renderIsland("host", lang)}
<figure class="visual-block">
  <svg class="diagram-svg" viewBox="0 0 680 114" role="img" aria-label="${ko ? "stdin EOF 호스트 수명 전이 다이어그램" : "Host stdin EOF lifetime diagram"}">
    <rect x="12" y="32" width="108" height="40" rx="8" fill="var(--surface-subtle)" stroke="var(--border-strong)"/>
    <text x="66" y="56" font-size="11.5" font-weight="600" fill="var(--ink)" text-anchor="middle" font-family="ui-monospace, monospace">spka start</text>
    <line x1="120" y1="52" x2="176" y2="52" stroke="var(--ink-muted)" stroke-width="1.5"/>
    <rect x="176" y="32" width="120" height="40" rx="8" fill="var(--amber-soft)" stroke="var(--amber)"/>
    <text x="236" y="56" font-size="11.5" font-weight="600" fill="var(--ink)" text-anchor="middle" font-family="ui-monospace, monospace">Startup</text>
    <line x1="236" y1="72" x2="236" y2="94" stroke="var(--red)" stroke-width="1.5"/>
    <text x="236" y="107" font-size="10" fill="var(--red)" text-anchor="middle" font-family="ui-monospace, monospace">${ko ? "EOF → 즉시 취소 (파일 없음)" : "EOF → Abort (nothing saved)"}</text>
    <line x1="296" y1="52" x2="366" y2="52" stroke="var(--ink-muted)" stroke-width="1.5"/>
    <text x="331" y="43" font-size="10" fill="var(--green)" text-anchor="middle" font-family="ui-monospace, monospace">ready</text>
    <rect x="366" y="32" width="124" height="40" rx="8" fill="var(--green-soft)" stroke="var(--green)"/>
    <text x="428" y="56" font-size="11.5" font-weight="600" fill="var(--ink)" text-anchor="middle" font-family="ui-monospace, monospace">Recording</text>
    <line x1="490" y1="52" x2="578" y2="52" stroke="var(--ink-muted)" stroke-width="1.5"/>
    <text x="534" y="43" font-size="10" fill="var(--blue)" text-anchor="middle" font-family="ui-monospace, monospace">stop / EOF</text>
    <rect x="578" y="32" width="90" height="40" rx="8" fill="var(--blue-soft)" stroke="var(--blue)"/>
    <text x="623" y="56" font-size="11.5" font-weight="600" fill="var(--ink)" text-anchor="middle" font-family="ui-monospace, monospace">Publish</text>
  </svg>
</figure>`;

    case "architecture-diagram":
      return `<figure class="visual-block">
  <svg class="diagram-svg" viewBox="0 0 680 218" role="img" aria-label="${ko ? "spkaloud 프로세스 책임과 형식 검증 경계" : "spkaloud process ownership and proof boundaries"}">
    <rect x="12" y="20" width="112" height="36" rx="7" fill="var(--surface-subtle)" stroke="var(--border-strong)"/>
    <text x="68" y="42" font-size="11.5" font-weight="600" fill="var(--ink)" text-anchor="middle">Menu (AppKit)</text>
    <rect x="12" y="74" width="112" height="36" rx="7" fill="var(--surface-subtle)" stroke="var(--border-strong)"/>
    <text x="68" y="96" font-size="11.5" font-weight="600" fill="var(--ink)" text-anchor="middle">Shell / Agent</text>
    <rect x="12" y="128" width="112" height="36" rx="7" fill="var(--surface-subtle)" stroke="var(--border-strong)"/>
    <text x="68" y="150" font-size="11.5" font-weight="600" fill="var(--ink)" text-anchor="middle">Optional Host</text>

    <path d="M124 38 H156 V92 H182 M124 92 H182 M124 146 H156 V92" fill="none" stroke="var(--ink-muted)" stroke-width="1.4"/>

    <rect x="182" y="18" width="212" height="150" rx="10" fill="var(--blue-soft)" stroke="var(--blue)" stroke-width="1.3"/>
    <text x="200" y="42" font-size="12.5" font-weight="700" fill="var(--ink)">spka (Rust)</text>
    <text x="200" y="64" font-size="10.5" fill="var(--ink-secondary)" font-family="ui-monospace, monospace">• lock, clock, .control</text>
    <text x="200" y="84" font-size="10.5" fill="var(--ink-secondary)" font-family="ui-monospace, monospace">• atomic archive &amp; seals</text>
    <text x="200" y="104" font-size="10.5" fill="var(--ink-secondary)" font-family="ui-monospace, monospace">• review, moments, compare</text>
    <text x="200" y="124" font-size="10.5" fill="var(--ink-secondary)" font-family="ui-monospace, monospace">• Lean 4 generated rules</text>
    <text x="200" y="144" font-size="10.5" fill="var(--blue)" font-family="ui-monospace, monospace">• TLA+ checked ordering</text>

    <line x1="394" y1="92" x2="438" y2="92" stroke="var(--ink-muted)" stroke-width="1.5"/>

    <rect x="438" y="18" width="230" height="150" rx="10" fill="var(--surface-subtle)" stroke="var(--border-strong)" stroke-dasharray="5 3"/>
    <text x="456" y="42" font-size="12.5" font-weight="700" fill="var(--ink)">spka-capture (Swift)</text>
    <text x="456" y="64" font-size="10.5" fill="var(--ink-secondary)" font-family="ui-monospace, monospace">• ScreenCaptureKit HEVC</text>
    <text x="456" y="84" font-size="10.5" fill="var(--ink-secondary)" font-family="ui-monospace, monospace">• AVFoundation AAC / FLAC</text>
    <text x="456" y="104" font-size="10.5" fill="var(--ink-secondary)" font-family="ui-monospace, monospace">• 128×72 visual index</text>
    <text x="456" y="124" font-size="10.5" fill="var(--ink-secondary)" font-family="ui-monospace, monospace">• AppKit annotation/review</text>
    <text x="456" y="144" font-size="10.5" fill="var(--amber)" font-family="ui-monospace, monospace">• OS / hardware boundary</text>

    <text x="340" y="198" font-size="10.5" fill="var(--ink-muted)" text-anchor="middle" font-family="ui-monospace, monospace">${ko ? "상주 데몬 없음 · 실선 = 형식 증명 규칙(Lean 4 / TLA+) · 점선 = 합성·실기기 검증 경계" : "No background daemon · Solid = proved pure rules (Lean 4 / TLA+) · Dashed = synthetic &amp; Mac boundary"}</text>
  </svg>
</figure>`;

    case "measurements-bars":
      return `<figure class="visual-block">
  <div class="bar-list">
    <div class="bar-row">
      <div class="bar-label">${ko ? "캐시 페이지 재검증 vs 첫 생성" : "Cached page retry vs fresh render"}</div>
      <div class="bar-track-group">
        <div class="bar-item"><span class="bar-fill is-blue" style="width:3.03%"></span><span class="mono">42 ms (reused: true · 33×)</span></div>
        <div class="bar-item"><span class="bar-fill is-muted" style="width:100%"></span><span class="mono">1,384 ms (fresh 60s page)</span></div>
      </div>
    </div>
    <div class="bar-row">
      <div class="bar-label">${ko ? "CLI 응답 지연 (50회씩 5세트)" : "CLI latency (5 runs of 50 calls)"}</div>
      <div class="bar-track-group">
        <div class="bar-item"><span class="bar-fill is-blue" style="width:${100 * MEASURED.statusMs / MEASURED.eventMs}%"></span><span class="mono">${MEASURED.statusMs.toFixed(2)} ms · spka status</span></div>
        <div class="bar-item"><span class="bar-fill is-red" style="width:100%"></span><span class="mono">${MEASURED.eventMs.toFixed(2)} ms · spka event (disk fsync)</span></div>
      </div>
    </div>
    <div class="bar-row">
      <div class="bar-label">${ko ? "번들 크기 vs 1440p 1분 녹화" : "Bundle footprint vs 1-min 1440p movie"}</div>
      <div class="bar-track-group">
        <div class="bar-item"><span class="bar-fill is-green" style="width:${100 * MEASURED.bundleMB / MEASURED.movieMB}%"></span><span class="mono">${MEASURED.bundleMB} MB · ${ko ? "앱 번들" : "App bundle"} ${MEASURED.version}</span></div>
        <div class="bar-item"><span class="bar-fill is-muted" style="width:100%"></span><span class="mono">${MEASURED.movieMB.toFixed(2)} MB · 2560×1440 @ 10 fps + 48 kHz ${ko ? "합성음" : "tone"}</span></div>
      </div>
    </div>
  </div>
  <figcaption>${ko ? "Apple M1 Max에서 측정했습니다. 각 쌍에서 긴 막대가 기준입니다." : "Measured on an Apple M1 Max. Bar lengths are relative to the larger value in each pair."}</figcaption>
</figure>`;

    case "overview-sheet":
      return `<figure class="visual-block">
  <img class="doc-img" src="/demo/overview.png" alt="${ko ? "spka overview가 생성한 타임스탬프 화면판" : "Timestamped contact sheet generated by spka overview"}" loading="lazy">
  <figcaption>${ko ? "spka overview latest가 docs/sample에서 실제 생성한 타임스탬프 화면판 (1.5초 18장 → 2.0초 1장 전환, 3–4초 동일 프레임 ×2 병합)." : "Actual contact sheet generated by spka overview latest on docs/sample (slide 18 at 1.5 s → slide 1 at 2.0 s, repeated frames collapsed ×2)."}</figcaption>
</figure>`;

    case "ledger-recording":
      return `<dl class="ledger">
  <div class="ledger-row"><dt>${ko ? "입력" : "In"}</dt><dd>${ko ? "고른 창·앱·화면·영역 + 선택적 마이크 음성 + ⌃⌥A 장면 메모" : "Chosen window, app, display or region + optional mic + ⌃⌥A marks"}</dd></div>
  <div class="ledger-row"><dt>${ko ? "동작" : "Do"}</dt><dd>${ko ? "로컬 HEVC·모노 AAC 녹화, 말하는 중 5초 되돌려 영역 표시" : "Local HEVC + mono AAC capture, freeze & rewind 5s to mark while speaking"}</dd></div>
  <div class="ledger-row"><dt>${ko ? "결과" : "Out"}</dt><dd>${ko ? "~/Movies/spkaloud/SESSION_ID/ (영상 · 이벤트 · 매니페스트)" : "~/Movies/spkaloud/SESSION_ID/ (movie, events, manifest)"}<span class="ledger-note">${ko ? "자동 조작 기록에는 입력한 글자와 클립보드 내용이 남지 않습니다. 화면에 보이는 글자는 영상에도 남을 수 있습니다." : "Automatic events omit typed text and clipboard contents. The movie can show text visible on screen."}</span></dd></div>
</dl>`;

    case "ledger-reviewing":
      return `<dl class="ledger">
  <div class="ledger-row"><dt>${ko ? "입력" : "In"}</dt><dd>${ko ? "로컬 녹화 ID 또는 수정 전·후 두 녹화 경로" : "One local recording ID, or before/after recording pair"}</dd></div>
  <div class="ledger-row"><dt>${ko ? "동작" : "Do"}</dt><dd>${ko ? "1분 화면판 + ±2초 문맥 음성 추출, 특정 시점(around) 또는 전후 정렬(compare)" : "1-min contact sheets + ±2s audio, exact moment around, or aligned compare"}</dd></div>
  <div class="ledger-row"><dt>${ko ? "결과" : "Out"}</dt><dd>${ko ? "봉인된 page.json·화면판·voice.wav/flac 또는 로컬 comparison.html" : "Sealed page.json + sheets + voice.wav/flac, or local comparison.html"}<span class="ledger-note">${ko ? "원본 녹화 불변 · 메모 원문과 절대 경로는 공유 파일에서 제외" : "Original stays untouched · raw note text & absolute paths kept out of shared HTML"}</span></dd></div>
</dl>`;

    case "ledger-host":
      return `<dl class="ledger">
  <div class="ledger-row"><dt>${ko ? "입력" : "In"}</dt><dd>${ko ? "호스트 앱이 인자 배열로 보낸 짧은 불투명 이벤트 ID + 전용 stdin 파이프" : "Short opaque event IDs via argv + dedicated stdin EOF pipe"}</dd></div>
  <div class="ledger-row"><dt>${ko ? "동작" : "Do"}</dt><dd>${ko ? "디스크 fsync 후 응답, 호스트 종료 시 자동 취소/마무리, Lean 4 요청 상태 추적" : "fsync before ack, auto-abort/finalize on EOF, Lean 4 request state machine"}</dd></div>
  <div class="ledger-row"><dt>${ko ? "결과" : "Out"}</dt><dd>${ko ? "녹화 타임라인에 정렬된 호스트 이벤트와 hostReport 상태 판정" : "Timeline-aligned host events and hostReport status per request"}<span class="ledger-note">${ko ? "호스트 없이도 spkaloud 단독 동작 · 답글만으로 수정 완료 단정 금지" : "Optional integration — spkaloud works standalone · reply never proves a fix"}</span></dd></div>
</dl>`;

    default:
      return "";
  }
}
