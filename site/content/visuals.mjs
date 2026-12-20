export function renderVisual(name, lang) {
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
  <img class="doc-img" src="/media/${ko ? "controls-ko.png" : "controls-en.png"}" alt="${ko ? "네이티브 검토 창 타임라인: 음량 파형, 파란 조작 점, 구간 손잡이" : "Native review window timeline: audio peaks, action dots, range handles"}" loading="lazy">
  <figcaption>${ko ? "검토 창 타임라인: 회색 음량 파형, 파란 조작 점, 구간 손잡이(0.9–3.6초) 및 트랙 선택기." : "Review timeline: gray audio peaks, blue action dots, range handles (0.9–3.6 s) and track picker."}</figcaption>
</figure>`;

    case "explorable-timeline":
      return `<section class="explorable" data-explorable-timeline aria-label="${ko ? "인터랙티브 타임라인 탐색기" : "Explorable timeline inspector"}">
  <div class="explorable-head">
    <strong>${ko ? "직접 움직여 보기 · 타임라인, around 구간, clip 0ms 재정렬" : "Explore directly · Timeline, around window & clip rebasing"}</strong>
    <span class="mono explorable-sub">docs/sample · 5,000 ms</span>
  </div>
  <div class="explorable-grid">
    <div class="explorable-frame-col">
      <img class="explorable-img" data-et-img src="/demo/compare/before/1958.png" alt="${ko ? "선택한 시점의 실제 추출 프레임" : "Extracted frame at selected timestamp"}">
      <div class="explorable-readout mono">
        <span data-et-label>1958 ms · closePreview</span>
        <span data-et-frame-tag>1958.png</span>
      </div>
    </div>
    <div class="explorable-ctrl-col">
      <label class="slider-label">
        <span>${ko ? "관찰 시각 (around)" : "Inspect time (around)"}</span>
        <strong class="mono" data-et-time-val>1958 ms</strong>
      </label>
      <input type="range" min="0" max="4999" value="1958" step="1" data-et-slider>
      <div class="et-presets">
        <button type="button" class="seek-btn" data-et-jump="1708">1708 ms</button>
        <button type="button" class="seek-btn is-active" data-et-jump="1958">1958 ms · closePreview</button>
        <button type="button" class="seek-btn" data-et-jump="2000">2000 ms</button>
        <button type="button" class="seek-btn" data-et-jump="2300">2300 ms · bug</button>
      </div>
      <svg class="et-svg" viewBox="0 0 500 62" role="img" aria-label="${ko ? "5초 타임라인과 around·clip 구간" : "5-second timeline with around and clip intervals"}">
        <rect x="0" y="22" width="500" height="10" rx="5" fill="var(--chrome)"/>
        <rect data-et-around-bar x="46" y="22" width="300" height="10" rx="5" fill="var(--blue)" opacity="0.32"/>
        <rect data-et-clip-bar x="155" y="36" width="45" height="6" rx="3" fill="var(--amber)"/>
        <line x1="3" y1="16" x2="3" y2="38" stroke="var(--ink-muted)" stroke-width="1.5"/>
        <line x1="196" y1="14" x2="196" y2="40" stroke="var(--red)" stroke-width="2"/>
        <line x1="212" y1="16" x2="212" y2="38" stroke="var(--red)" stroke-width="1.5" stroke-dasharray="2 2"/>
        <circle data-et-cursor cx="196" cy="27" r="5.5" fill="var(--blue)"/>
        <text x="0" y="11" font-size="10.5" fill="var(--ink-muted)" font-family="ui-monospace, monospace">0s</text>
        <text x="196" y="11" font-size="10.5" fill="var(--red)" font-family="ui-monospace, monospace" text-anchor="middle">1.958s</text>
        <text x="500" y="11" font-size="10.5" fill="var(--ink-muted)" font-family="ui-monospace, monospace" text-anchor="end">5.0s</text>
        <text x="0" y="57" font-size="10.5" fill="var(--blue)" font-family="ui-monospace, monospace" data-et-around-text>around [458, 3458)</text>
        <text x="500" y="57" font-size="10.5" fill="var(--amber)" font-family="ui-monospace, monospace" text-anchor="end" data-et-clip-text>clip [1550, 2000)</text>
      </svg>
      <label class="slider-label">
        <span>${ko ? "발췌 시작점 (spka clip START 2000)" : "Clip start (spka clip START 2000)"}</span>
        <strong class="mono" data-et-clip-val>1550 ms</strong>
      </label>
      <input type="range" min="0" max="1950" value="1550" step="10" data-et-clip-slider>
      <div class="et-output mono" data-et-rebase>closePreview: 1958 − 1550 = 408 ms · editor(2121 ms): excluded (&ge; 2000)</div>
    </div>
  </div>
</section>`;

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
      return `<section class="explorable" data-explorable-host aria-label="${ko ? "호스트 요청 상태 머신 시뮬레이터" : "Interactive host request state machine"}">
  <div class="explorable-head">
    <strong>${ko ? "직접 눌러 보기 · Lean 4 호스트 요청 상태 전이 (policy::advance)" : "Try it live · Lean 4 host request state machine (policy::advance)"}</strong>
    <span class="host-status-pill mono" data-eh-status>missing</span>
  </div>
  <div class="eh-buttons">
    <button type="button" class="seek-btn" data-eh-event="sent">request.sent</button>
    <button type="button" class="seek-btn" data-eh-event="reply">reply.received</button>
    <button type="button" class="seek-btn" data-eh-event="apply-v2">change.applied (v2)</button>
    <button type="button" class="seek-btn" data-eh-event="confirm-v1">change.confirmed (v1 ≠ v2)</button>
    <button type="button" class="seek-btn" data-eh-event="confirm-v2">change.confirmed (v2)</button>
    <button type="button" class="seek-btn" data-eh-event="fail">change.failed</button>
    <button type="button" class="copy-btn-light" data-eh-reset>${ko ? "초기화" : "Reset"}</button>
  </div>
  <div class="eh-note" data-eh-note>${ko ? "이벤트를 순서대로 눌러 보세요. 답글만 받으면 unverified에 머물고, 리비전이 다른 확인은 무시됩니다." : "Click events in order. A reply alone stays unverified, and a mismatched revision never confirms."}</div>
  <div class="eh-log mono" data-eh-log>${ko ? "(아직 이벤트 없음)" : "(no events yet)"}</div>
</section>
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
        <div class="bar-item"><span class="bar-fill is-blue" style="width:3.2%"></span><span class="mono">42 ms (reused: true · 33×)</span></div>
        <div class="bar-item"><span class="bar-fill is-muted" style="width:100%"></span><span class="mono">1,384 ms (fresh 60s page)</span></div>
      </div>
    </div>
    <div class="bar-row">
      <div class="bar-label">${ko ? "CLI 응답 지연 (중앙값)" : "CLI latency (median, 50 calls)"}</div>
      <div class="bar-track-group">
        <div class="bar-item"><span class="bar-fill is-blue" style="width:35%"></span><span class="mono">2.45 ms · spka status</span></div>
        <div class="bar-item"><span class="bar-fill is-red" style="width:100%"></span><span class="mono">7.03 ms · spka event (disk fsync)</span></div>
      </div>
    </div>
    <div class="bar-row">
      <div class="bar-label">${ko ? "번들 크기 vs 1440p 1분 녹화" : "Bundle footprint vs 1-min 1440p movie"}</div>
      <div class="bar-track-group">
        <div class="bar-item"><span class="bar-fill is-green" style="width:29%"></span><span class="mono">1.66 MB · complete signed app + CLI + helper</span></div>
        <div class="bar-item"><span class="bar-fill is-muted" style="width:100%"></span><span class="mono">5.70 MB · 2560×1440 @ 10 fps + 48 kHz voice</span></div>
      </div>
    </div>
  </div>
  <figcaption>${ko ? "Apple M1 Max, macOS 15 실측 비교(가로 막대 길이는 각 그룹 내 비례 스케일)." : "Apple M1 Max, macOS 15 measurements (bar lengths proportional within each comparison pair)."}</figcaption>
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
  <div class="ledger-row"><dt>${ko ? "결과" : "Out"}</dt><dd>${ko ? "~/Movies/spkaloud/SESSION_ID/ (영상 · 이벤트 · 매니페스트)" : "~/Movies/spkaloud/SESSION_ID/ (movie, events, manifest)"}<span class="ledger-note">${ko ? "시스템 오디오·키 입력 글자·클립보드 절대 제외 · 클라우드 업로드 0바이트" : "System audio, typed characters & clipboard never captured · 0 bytes uploaded"}</span></dd></div>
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

    case "boundary-switchboard": {
      const actions = ko
        ? [
            {
              id: "record",
              label: "화면 · 음성 녹화",
              zones: "ram,local",
              gate: "0",
              trace: "선택한 창·영역 + 마이크만 ~/Movies/spkaloud에 로컬 저장됩니다.",
              stays: "차단: 시스템 오디오, 키보드 입력 글자, 클립보드, 선택 밖 화면, 클라우드 업로드 (0바이트).",
            },
            {
              id: "mark",
              label: "⌃⌥A 5초 되돌려 메모",
              zones: "ram,local",
              gate: "0",
              trace: "직전 5초 프리뷰(최대 10장)는 RAM에만 유지되고, 확정된 메모만 로컬 로그에 동기화됩니다.",
              stays: "취소(Esc)한 메모는 디스크에 남지 않으며, 메모 원문은 공유 비교 리포트에 포함되지 않습니다.",
            },
            {
              id: "agent",
              label: "에이전트에 요청 붙여넣기",
              zones: "local,gated",
              gate: "1",
              trace: "내가 클립보드에서 직접 붙여넣은 단일 녹화 경로만 에이전트가 조회합니다.",
              stays: "승인 없이 전체 녹화 보관함을 스캔하거나 백그라운드 데몬이 자동 전송하지 않습니다.",
            },
            {
              id: "export",
              label: "구간 발췌 · 비교 리포트 공유",
              zones: "local,gated",
              gate: "1",
              trace: "spka clip은 필요한 구간만 0ms로 재정렬하고 세션 ID를 제거해 새 폴더로 만듭니다.",
              stays: "원본 녹화는 Mac에 그대로 남고, comparison.html에는 메모 원문과 로컬 절대 경로가 빠집니다.",
            },
          ]
        : [
            {
              id: "record",
              label: "Record screen & mic",
              zones: "ram,local",
              gate: "0",
              trace: "Only the chosen window/region and optional mic write locally to ~/Movies/spkaloud.",
              stays: "Never captured: system audio, typed characters, clipboard, unselected screens, or cloud uploads (0 bytes).",
            },
            {
              id: "mark",
              label: "⌃⌥A 5s rewind mark",
              zones: "ram,local",
              gate: "0",
              trace: "The last 5s preview ring (up to 10 frames) stays in RAM; only confirmed marks sync to the local log.",
              stays: "Cancelled marks (Esc) leave nothing on disk, and raw note text stays out of shared comparison HTML.",
            },
            {
              id: "agent",
              label: "Paste request to agent",
              zones: "local,gated",
              gate: "1",
              trace: "Only the single recording path you explicitly paste crosses to your chosen coding agent.",
              stays: "No background daemon and no silent enumeration of the rest of your ~/Movies/spkaloud library.",
            },
            {
              id: "export",
              label: "Export clip or compare report",
              zones: "local,gated",
              gate: "1",
              trace: "spka clip trims only the chosen seconds, rebases timestamps to 0 ms, and strips original session IDs.",
              stays: "The original recording stays local; comparison.html omits raw note text and local workspace paths.",
            },
          ];

      const zones = ko
        ? [
            { id: "ram", title: "메모리 (RAM)", sub: "종료 시 소멸", items: ["최근 5초 되돌리기 프리뷰", "취소된 선택·메모", "실시간 음량 레벨"] },
            { id: "local", title: "내 Mac 로컬", sub: "~/Movies/spkaloud", items: ["원본 HEVC 영상 · 모노 AAC", "조작·메모 이벤트 로그", "1분 검토 화면판 · 캐시"] },
            { id: "gated", title: "선택 반출", sub: "내가 직접 공유 시", items: ["붙여넣은 단일 녹화 경로", "구간 발췌(clip / silent / audio)", "경로·메모 제외 comparison.html"] },
          ]
        : [
            { id: "ram", title: "Memory (RAM)", sub: "Volatile", items: ["5-second rewind preview ring", "Cancelled picks & marks", "Live microphone meter"] },
            { id: "local", title: "Your Mac", sub: "~/Movies/spkaloud", items: ["Original HEVC + mono AAC", "Event & annotation log", "1-min review sheets & cache"] },
            { id: "gated", title: "Explicit handoff", sub: "Only when you share", items: ["Single pasted recording path", "Trimmed clip / silent / audio", "Path-free comparison.html"] },
          ];

      const first = actions[0];
      const buttons = actions
        .map(
          (a, i) =>
            `<button type="button" class="sw-btn${i === 0 ? " is-active" : ""}" data-sw-action="${a.id}" data-sw-zones="${a.zones}" data-sw-gate="${a.gate}" data-sw-trace="${a.trace.replaceAll('"', "&quot;")}" data-sw-stays="${a.stays.replaceAll('"', "&quot;")}" aria-pressed="${i === 0 ? "true" : "false"}">${a.label}</button>`
        )
        .join("");
      const cols = zones
        .map((z) => {
          const lit = first.zones.split(",").includes(z.id);
          const col = `<div class="tz-col ${lit ? "is-lit" : "is-dim"}" data-tz-zone="${z.id}"><div class="tz-head"><strong>${z.title}</strong><span class="mono tz-sub">${z.sub}</span></div><ul>${z.items.map((it) => `<li>${it}</li>`).join("")}</ul></div>`;
          if (z.id === "gated") {
            return `<div class="tz-gate" data-tz-gate><span class="mono tz-gate-label">${ko ? "사용자 승인" : "User approval"}</span><span aria-hidden="true">→</span></div>${col}`;
          }
          return col;
        })
        .join("");

      return `<section class="switchboard" data-switchboard aria-label="${ko ? "데이터 경계 스위치보드" : "Data boundary switchboard"}">
  <div class="sw-bar" role="group">${buttons}</div>
  <div class="sw-readout" aria-live="polite">
    <p class="sw-trace mono" data-sw-trace-out>${first.trace}</p>
    <p class="sw-stays" data-sw-stays-out>${first.stays}</p>
  </div>
  <div class="tz-grid">${cols}</div>
</section>`;
    }

    default:
      return "";
  }
}
