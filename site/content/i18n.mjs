export const SITE_URL = "https://spkaloud.stdy.blog";
export const REPO_URL = "https://github.com/spilist/spkaloud";

export const UI = {
  en: {
    langName: "English",
    skip: "Skip to main content",
    nav: {
      journey: "Journey",
      sample: "Sample",
      developers: "CLI & Agents",
      measurements: "Measurements",
      docs: "Docs",
      github: "GitHub",
    },
    themeToggle: "Toggle color theme",
    copy: "Copy",
    copied: "Copied",
    copyMd: "Copy Markdown",
    viewMd: "View .md",
    agentReady: "Agent-friendly",
    onThisPage: "On this page",
    forAgents: "For coding agents",
    forAgentsDesc: "Every docs page is available as raw Markdown or via Accept: text/markdown.",
    searchDocs: "Filter docs…",
    previous: "Previous",
    next: "Next",
    hero: {
      eyebrow: "macOS 15+ · Local-first · MIT · 1.66 MB bundle",
      title: "Record your Mac screen and voice. Show your agent what happened before and after a problem.",
      sub: "Explain a bug once while you keep working. spkaloud keeps video, voice, explicit marks and optional host events on one local timeline — no account, no cloud upload, no background daemon.",
      primaryCta: "Read the docs",
      secondaryCta: "Copy SKILL.md",
      installLabel: "Homebrew (builds stable release on your Mac)",
      meta: [
        "No Apple Developer account required",
        "Works offline without transcription or servers",
        "Menu bar app + Rust CLI + macOS media helper",
      ],
      stageTitle: "Real 5-second synthetic sample · 69 kB",
      stageQuote: "“I closed the preview on slide eighteen. Why am I back on slide one?”",
      eventsHeading: "Synced timeline events",
      unmute: "Unmute voice",
      mute: "Mute voice",
      playPause: "Play / Pause",
      events: [
        { ms: 29, label: "0.029 s", kind: "preview", note: "Slide 18 preview opens" },
        { ms: 1800, label: "1.800 s", kind: "frame", note: "Cursor moves onto the close button (18 / 24)" },
        { ms: 1958, label: "1.958 s", kind: "closePreview", note: "Host logs preview close; screen still shows slide 18" },
        { ms: 2121, label: "2.121 s", kind: "editor", note: "Editor returns to slide 1 (01 / 24) instead of 18" },
      ],
      sampleFooter: "Generated with the production encoder from synthetic frames and eSpeak audio.",
      openCompare: "Open real comparison.html ↗",
    },
    journey: {
      kicker: "User Journey & Jobs to Be Done",
      title: "Say it once. Every step removes work instead of adding a workflow.",
      lead: "Each stage matches a concrete moment from noticing a defect to verifying a fix — backed by short videos generated from real spka outputs.",
      steps: [
        {
          num: "01 · Start",
          title: "Choose what may be recorded. Never silently widen scope.",
          jtbd: "When something breaks on my Mac, I want to capture just that window or region with my voice — without filming notifications or other apps.",
          points: [
            "<strong>Exact target scopes:</strong> Window, Application (same display), Entire Screen, or Selected Portion (<kbd>Esc</kbd> cancels).",
            "<strong>Permissions stay honest:</strong> Screen access is required; microphone and Input Monitoring (clicks, scroll, edit commands) are optional. System audio is excluded.",
            "<strong>Clear start signal:</strong> Wait for the red timer in the menu bar. Stop anytime with <kbd>⌃⌥S</kbd> or the menu.",
          ],
          video: "/media/guide-en.mp4",
          poster: "/media/guide-en.png",
          cmd: "spka start --pick window",
          docHref: "/docs/recording/",
          docLabel: "Recording & scopes →",
          extraDetailsTitle: "See first-run macOS permission prompts",
          extraImage: "/media/permissions-en.png",
          extraImageAlt: "Simplified macOS prompts: screen required, microphone for voice, Input Monitoring optional.",
        },
        {
          num: "02 · Point & Narrate",
          title: "Freeze the moment, step back up to 5 seconds, and point directly at it.",
          jtbd: "When a glitch flashes by while I am talking, I want to mark the exact area without stopping my flow or explaining where to look later.",
          points: [
            "<strong>Freeze without losing audio:</strong> Press <kbd>⌃⌥A</kbd> or choose Annotate Frame. The recorded picture holds still while your voice keeps recording.",
            "<strong>Step back up to 5 seconds:</strong> Use <kbd>←</kbd> / <kbd>→</kbd> before drawing to pick a recent preview from the volatile buffer.",
            "<strong>Synced confirmation:</strong> Drag a rectangle, optionally type a note, press <kbd>Return</kbd>. A brief checkmark confirms the note reached disk. A click-through floating indicator helps when the menu bar is hidden.",
          ],
          video: "/media/annotate-en.mp4",
          poster: "/media/annotate-en.png",
          cmd: "spka annotate \"$ID\"",
          docHref: "/docs/recording/#annotations",
          docLabel: "Explicit annotations →",
        },
        {
          num: "03 · Review & Triage",
          title: "Find candidate moments cheaply, then listen to the original audio.",
          jtbd: "When a recording lasts several minutes, I want my reviewer or agent to locate every note, click and spoken cue without guessing or missing quiet-screen speech.",
          points: [
            "<strong>Native review window:</strong> Hover over the timeline to scrub, pinch to zoom, click orange squares or open Notes to jump to any mark, and use the 5-second rewind button.",
            "<strong>One-pass CLI review:</strong> <code>spka review \"$ID\" --all --out pages</code> splits long sessions into 1-minute contact sheets with ±2 s audio overlap (WAV default, optional lossless <code>--flac</code>).",
            "<strong>Distinguish gaps from silence:</strong> Flags <code>audioWithoutIndexedChangeMs</code> (sound over a still screen), <code>captureGapsMs</code> and <code>paddedMs</code>. Zoom into any area after recording with <code>--crop pick</code>.",
          ],
          video: "/media/review-en.mp4",
          poster: "/media/review-en.png",
          cmd: "spka review \"$ID\" --all --out pages",
          docHref: "/docs/reviewing/",
          docLabel: "Review workflow →",
        },
        {
          num: "04 · Share Narrowly",
          title: "Keep the original private. Hand off only the interval and tracks needed.",
          jtbd: "When I share feedback with a local agent or teammate, I want to trim out everything else and decide explicitly whether audio or event logs are included.",
          points: [
            "<strong>One-click local handoff:</strong> Choose Copy Original Review Request, or trim in the review window and Save &amp; Copy Request. Nothing is uploaded automatically.",
            "<strong>Distinct disclosure tracks:</strong> Export Video + Sound, Silent Video (<code>spka silent</code>), Audio Only (<code>spka audio</code>), or Movie + Events (<code>spka clip</code>).",
            "<strong>Clean excerpt boundary:</strong> <code>spka clip</code> rebases events to 0 ms and strips the transport session ID. Opening a bare MP4/MOV never discovers adjacent event logs. <code>spka recover</code> rescues readable fragments from interrupted sessions.",
          ],
          video: "/media/share-en.mp4",
          poster: "/media/share-en.png",
          cmd: "spka clip \"$ID\" 1550 2000 excerpt",
          docHref: "/docs/cli/#export",
          docLabel: "Export & privacy →",
        },
        {
          num: "05 · Verify a Fix",
          title: "Repeat the same action and inspect before and after side by side.",
          jtbd: "After an agent or developer claims a bug is fixed, I want to align the same action across both recordings and verify the actual pixels and audio.",
          points: [
            "<strong>Align by event or time:</strong> <code>spka compare</code> matches one unique shared host event (e.g. <code>--event closePreview</code>) or two explicit timestamps — even at different offsets.",
            "<strong>Local side-by-side HTML:</strong> With <code>--out pair</code>, opens <code>pair/comparison.html</code> with selected frames, excerpt windows, audio controls, marked regions, nearby frames and links to <code>evidence.json</code> — with no raw note text or absolute paths embedded.",
            "<strong>Separate claims from outcomes:</strong> <code>hostReport</code> and <code>spka events --requests</code> distinguish <code>unverified</code> replies from <code>applied</code> and <code>confirmed</code> revisions.",
          ],
          video: "/media/verify-en.mp4",
          poster: "/media/verify-en.png",
          cmd: "spka compare \"$BEFORE\" \"$AFTER\" --event closePreview --out pair",
          docHref: "/docs/reviewing/#compare",
          docLabel: "Comparing recordings →",
          liveDemoHref: "/demo/compare/comparison.html",
          liveDemoLabel: "Inspect live generated comparison.html ↗",
        },
      ],
    },
    developers: {
      kicker: "CLI, Host Apps & Coding Agents",
      title: "One local command interface for menu, terminal, host apps and agents.",
      lead: "No background daemon runs between sessions. Every host integration is optional, and every documentation page is machine-readable Markdown.",
      tabs: [
        {
          id: "sample",
          label: "Try the sample",
          heading: "Run the entire review loop without capture permissions",
          desc: "Clone the repo and point SPKA_HOME at docs/sample. These exact commands also run in CI and when building this site to catch regressions.",
          code: `export SPKA_HOME="$PWD/docs/sample"
spka inspect latest
spka moments latest
spka around latest 1958
spka review latest --all --out pages
spka clip latest 1550 2000 cut
spka compare latest ./cut --out pair
open pair/comparison.html`,
        },
        {
          id: "host",
          label: "Connect a host app",
          heading: "Pin the build, bind recording lifetime to stdin EOF, emit opaque facts",
          desc: "Check capabilities and SHA-256 build fingerprint once, then keep a private stdin pipe open until your app exits.",
          code: `# 1. Pin executable, home, build fingerprint and capabilities
spka --version --json

# 2. Tie capture lifetime to a private stdin pipe (stops cleanly on host exit)
spka start --window "$WIN_ID" --stop-on-stdin-eof

# 3. Record opaque, allowlisted facts (synced to disk before reply)
spka event "$ID" change.applied '{"request":"r7","item":"i3","revision":"v2"}'

# 4. Correlate annotation outcomes (saved / cancelled / failed / interrupted)
spka annotate "$ID"
spka stop "$ID"`,
        },
        {
          id: "agent",
          label: "Use with an agent",
          heading: "Give any coding agent direct Markdown docs and the portable SKILL.md",
          desc: "Every /docs URL supports Accept: text/markdown content negotiation on Cloudflare edge, plus direct .md and /llms.txt endpoints.",
          code: `# Fetch the curated agent map
curl -s https://spkaloud.stdy.blog/llms.txt

# Or request any doc page directly as Markdown
curl -sH "Accept: text/markdown" https://spkaloud.stdy.blog/docs/cli

# Install the portable spkaloud skill directly
mkdir -p ~/.agents/skills/spkaloud
curl -fsSL https://spkaloud.stdy.blog/SKILL.md -o ~/.agents/skills/spkaloud/SKILL.md`,
        },
      ],
    },
    measurements: {
      kicker: "Measured Evidence & Guarantees",
      title: "Numbers measured on Apple Silicon, with explicit proof boundaries.",
      lead: "Rust owns sessions, commands and archives. Swift owns AppKit, ScreenCaptureKit and AVFoundation. Lean 4 emits pure rules for both; TLA+ checks concurrent ordering.",
      stats: [
        { value: "1.66 MB", label: "Complete signed app, CLI, capture helper and icon" },
        { value: "5.70 MB/m", label: "2560×1440 scrolling text @ 10 fps + 48 kHz voice, 0 drops" },
        { value: "2.45 ms", label: "CLI status median (7.03 ms synced host event write)" },
        { value: "20 / 20", label: "200 ms synthetic popups sampled in 1 min (1.49 s scan)" },
      ],
      guarantees: [
        {
          title: "Selection & crop proofs (Lean 4)",
          body: "Region capture starts with a drag and must fit the display. Intervals are half-open and nested cuts agree with one direct cut. Explicit notes always survive automatic candidate capping.",
        },
        {
          title: "Ordering & publication checks (TLA+)",
          body: "Events sync to disk before acknowledgement, media finalizes before manifest publication, and a stale or cancelled recording can never impersonate a completed copy.",
        },
        {
          title: "Privacy by architecture",
          body: "Automatic events never record typed characters, raw keys, clipboard contents or app names. Screen recordings can still show visible documents or notifications — inspect before sharing.",
        },
        {
          title: "Honest boundaries",
          body: "Formal models do not prove OS permissions, hardware codecs, compiler backends or power-loss durability. Synthetic fixtures and physical Mac checks are reported separately.",
        },
      ],
      agentStripTitle: "Building with an AI coding agent?",
      agentStripDesc: "Point your agent directly at the Markdown map, full single-shot context, or portable SKILL.md.",
    },
    footer: {
      note: "MIT License · macOS 15+ · Local-first screen & voice feedback recorder.",
    },
  },
  ko: {
    langName: "한국어",
    skip: "본문으로 건너뛰기",
    nav: {
      journey: "사용자 여정",
      sample: "샘플",
      developers: "CLI · 에이전트",
      measurements: "성능 · 검증",
      docs: "문서",
      github: "GitHub",
    },
    themeToggle: "색상 테마 전환",
    copy: "복사",
    copied: "복사됨",
    copyMd: "마크다운 복사",
    viewMd: ".md 보기",
    agentReady: "에이전트 친화 문서",
    onThisPage: "이 페이지 목차",
    forAgents: "코딩 에이전트용",
    forAgentsDesc: "모든 문서 페이지는 원문 .md 링크 또는 Accept: text/markdown 헤더로 바로 읽을 수 있습니다.",
    searchDocs: "문서 필터…",
    previous: "이전 문서",
    next: "다음 문서",
    hero: {
      eyebrow: "macOS 15+ · 로컬 우선 · MIT · 1.66 MB 단일 번들",
      title: "Mac에서 화면과 목소리를 녹화하고, 내 에이전트에게 문제 전후를 보여 주세요.",
      sub: "작업하던 흐름 그대로 한 번만 말하세요. spkaloud는 화면·목소리·직접 찍은 메모·선택적 외부 앱 이벤트를 하나의 로컬 타임라인에 남깁니다. 계정, 클라우드 업로드, 상주 데몬이 없습니다.",
      primaryCta: "문서 보기",
      secondaryCta: "SKILL.md 복사",
      installLabel: "Homebrew (이 Mac에서 안정판 직접 빌드)",
      meta: [
        "Apple Developer 가입 불필요",
        "서버·음성인식 없이 완전 오프라인 동작",
        "메뉴 막대 앱 + Rust CLI + macOS 미디어 도우미",
      ],
      stageTitle: "실제 인코더로 만든 5초 합성 샘플 · 69 kB",
      stageQuote: "“18장에서 미리보기를 닫았는데, 왜 첫 장으로 돌아가죠?”",
      eventsHeading: "타임라인 동기화 이벤트",
      unmute: "음성 켜기",
      mute: "음소거",
      playPause: "재생 / 일시정지",
      events: [
        { ms: 29, label: "0.029 s", kind: "preview", note: "18장 미리보기 화면 표시" },
        { ms: 1800, label: "1.800 s", kind: "frame", note: "닫기(X) 버튼 위에 포인터 이동 (18 / 24)" },
        { ms: 1958, label: "1.958 s", kind: "closePreview", note: "호스트가 미리보기 닫힘 기록 (화면은 아직 18장)" },
        { ms: 2121, label: "2.121 s", kind: "editor", note: "편집기가 18장이 아닌 1장(01 / 24)으로 돌아감" },
      ],
      sampleFooter: "실제 녹화 엔진에 합성 화면과 eSpeak 음성을 넣어 생성한 공개 예제입니다.",
      openCompare: "실제 생성된 comparison.html 열기 ↗",
    },
    journey: {
      kicker: "사용자 여정 & JTBD",
      title: "한 번만 말하세요. 새 절차를 덧붙이는 대신 불필요한 단계를 지웠습니다.",
      lead: "문제를 발견한 순간부터 수정 검증까지 다섯 단계의 여정과 각 단계를 실제 spka 출력물로 만든 짧은 영상으로 확인하세요.",
      steps: [
        {
          num: "01 · 녹화 시작",
          title: "녹화할 대상만 고릅니다. 범위를 몰래 넓히지 않습니다.",
          jtbd: "Mac에서 문제를 발견했을 때, 다른 앱이나 알림까지 찍히지 않고 내가 고른 창이나 영역만 목소리와 함께 남기고 싶습니다.",
          points: [
            "<strong>명확한 4가지 범위:</strong> 윈도우 하나, 같은 화면의 앱, 전체 화면, 또는 드래그로 고른 선택 영역(<kbd>Esc</kbd>로 취소).",
            "<strong>정직한 권한 경계:</strong> 화면 권한만 필수입니다. 마이크와 조작 기록(입력 모니터링)은 선택이며, 시스템 오디오는 담지 않습니다.",
            "<strong>분명한 시작 신호:</strong> 메뉴 막대의 빨간 타이머가 켜지면 말하세요. <kbd>⌃⌥S</kbd>나 메뉴로 언제든 중지합니다.",
          ],
          video: "/media/guide-ko.mp4",
          poster: "/media/guide-ko.png",
          cmd: "spka start --pick window",
          docHref: "/ko/docs/recording/",
          docLabel: "녹화와 범위 자세히 보기 →",
          extraDetailsTitle: "처음 뜨는 macOS 권한 안내 보기",
          extraImage: "/media/permissions-ko.png",
          extraImageAlt: "화면만 필수, 목소리용 마이크, 선택 사항인 입력 모니터링 권한 안내 그림.",
        },
        {
          num: "02 · 바로 가리키기",
          title: "장면을 멈추고 최대 5초 전으로 되돌려 문제 위치를 직접 표시합니다.",
          jtbd: "말하는 사이 이상 동작이 지나갔을 때, 흐름을 끊지 않고 방금 그 화면에 네모를 쳐서 나중에 다시 설명하지 않고 싶습니다.",
          points: [
            "<strong>음성은 끊지 않고 화면만 정지:</strong> 녹화 중 <kbd>⌃⌥A</kbd>를 누르면 화면이 멈추고 마이크 녹음은 계속됩니다.",
            "<strong>최대 5초 되돌리기:</strong> 그리기 전에 <kbd>←</kbd> / <kbd>→</kbd>로 직전 미리보기 장면을 고를 수 있습니다.",
            "<strong>저장 확인과 표시창:</strong> 네모를 그리고 짧은 메모 후 <kbd>Return</kbd>을 누르면 디스크 동기화 뒤 체크 표시가 뜹니다. 메뉴 막대가 숨겨진 창 녹화에서는 클릭을 통과시키는 작은 표시창을 띄웁니다.",
          ],
          video: "/media/annotate-ko.mp4",
          poster: "/media/annotate-ko.png",
          cmd: "spka annotate \"$ID\"",
          docHref: "/ko/docs/recording/#annotations",
          docLabel: "메모와 영역 표시 →",
        },
        {
          num: "03 · 검토와 탐색",
          title: "긴 녹화도 전부 다시 보지 않고 핵심 구간과 원음을 찾습니다.",
          jtbd: "녹화가 길어졌을 때 검토자나 에이전트가 메모·조작·음성 신호를 빠르게 찾고, 화면 변화가 없는 구간의 말도 놓치지 않았으면 합니다.",
          points: [
            "<strong>네이티브 검토 창:</strong> 타임라인에 포인터를 올려 미리 보고, 두 손가락 확대·주황색 메모 네모·파란 조작 점·5초 되감기 버튼으로 바로 이동합니다.",
            "<strong>한 번에 페이지 검토:</strong> <code>spka review \"$ID\" --all --out pages</code>로 1분 단위 화면판과 앞뒤 2초 문맥 음성을 추출합니다(기본 WAV, 무손실 <code>--flac</code> 지원).",
            "<strong>누락과 침묵 구분:</strong> 정적 화면의 음성(<code>audioWithoutIndexedChangeMs</code>), 입력 공백(<code>captureGapsMs</code>), 패딩(<code>paddedMs</code>)을 따로 보고합니다. 녹화 후 <code>--crop pick</code>으로 특정 영역만 확대할 수 있습니다.",
          ],
          video: "/media/review-ko.mp4",
          poster: "/media/review-ko.png",
          cmd: "spka review \"$ID\" --all --out pages",
          docHref: "/ko/docs/reviewing/",
          docLabel: "검토 워크플로 →",
        },
        {
          num: "04 · 필요한 만큼만 공유",
          title: "원본은 Mac에 두고, 받는 대상에 맞는 구간과 트랙만 건넵니다.",
          jtbd: "로컬 에이전트나 동료에게 피드백을 넘길 때 민감한 앞뒤를 잘라내고, 소리나 조작 기록 포함 여부를 직접 정하고 싶습니다.",
          points: [
            "<strong>로컬 클립보드 전달:</strong> 원본 검토 요청 복사 또는 구간을 잘라 저장 및 검토 요청 복사를 누르면 로컬 경로와 요청문만 복사됩니다.",
            "<strong>트랙별 분리 내보내기:</strong> 영상+소리, 무음 영상(<code>spka silent</code>), 음성만(<code>spka audio</code>), 영상+조작 기록(<code>spka clip</code>)을 선택합니다.",
            "<strong>깔끔한 발췌 경계:</strong> <code>spka clip</code>은 이벤트 시각을 0ms 기준으로 재정렬하고 세션 ID를 제거합니다. MP4 파일만 열면 인접 로그를 읽지 않으며, <code>spka recover</code>로 중단된 녹화의 재생 가능 조각을 복구합니다.",
          ],
          video: "/media/share-ko.mp4",
          poster: "/media/share-ko.png",
          cmd: "spka clip \"$ID\" 1550 2000 excerpt",
          docHref: "/ko/docs/cli/#export",
          docLabel: "발췌와 프라이버시 →",
        },
        {
          num: "05 · 수정 검증",
          title: "같은 동작을 다시 실행하고 수정 전후를 나란히 대조합니다.",
          jtbd: "에이전트나 개발자가 고쳤다고 답했을 때, 말만 믿지 않고 수정 전후 두 녹화의 같은 순간을 나란히 열어 화면과 소리로 확인하고 싶습니다.",
          points: [
            "<strong>이벤트·시각 정렬:</strong> <code>spka compare</code>는 공통 외부 앱 이벤트(예: <code>--event closePreview</code>)나 두 명시적 시각으로 서로 다른 타이밍의 동작을 맞춥니다.",
            "<strong>로컬 비교 페이지:</strong> <code>--out pair</code>는 선택 프레임, 발췌 구간, 오디오 컨트롤, 메모 영역, 주변 프레임, <code>evidence.json</code> 링크를 담은 <code>comparison.html</code>을 만듭니다(메모 원문·절대 경로 미포함).",
            "<strong>주장과 화면 구분:</strong> <code>hostReport</code>와 <code>spka events --requests</code>로 미검증 답글(<code>unverified</code>), 적용(<code>applied</code>), 확인(<code>confirmed</code>)을 구분합니다.",
          ],
          video: "/media/verify-ko.mp4",
          poster: "/media/verify-ko.png",
          cmd: "spka compare \"$BEFORE\" \"$AFTER\" --event closePreview --out pair",
          docHref: "/ko/docs/reviewing/#compare",
          docLabel: "수정 전후 비교 →",
          liveDemoHref: "/demo/compare/comparison.html",
          liveDemoLabel: "실제 생성된 comparison.html 열기 ↗",
        },
      ],
    },
    developers: {
      kicker: "CLI · 외부 앱 연동 · 코딩 에이전트",
      title: "메뉴, 터미널, 호스트 앱, 에이전트가 같은 로컬 명령을 씁니다.",
      lead: "녹화하지 않을 때는 어떤 데몬도 돌지 않습니다. 외부 앱 연동은 선택 사항이며, 모든 문서는 에이전트가 바로 읽는 마크다운으로 제공됩니다.",
      tabs: [
        {
          id: "sample",
          label: "권한 없이 예제 실행",
          heading: "화면 권한 없이 전체 검토 루프 체험하기",
          desc: "저장소를 내려받아 SPKA_HOME을 docs/sample로 지정하면 됩니다. 이 사이트의 데모와 회귀 검증도 바로 이 명령들로 생성됩니다.",
          code: `export SPKA_HOME="$PWD/docs/sample"
spka inspect latest
spka moments latest
spka around latest 1958
spka review latest --all --out pages
spka clip latest 1550 2000 cut
spka compare latest ./cut --out pair
open pair/comparison.html`,
        },
        {
          id: "host",
          label: "호스트 앱 연결",
          heading: "빌드 고정, stdin EOF 수명 연동, 불투명 이벤트 기록",
          desc: "연결 시점에 실행 파일·홈·SHA-256 빌드 지문과 기능을 고정하고, 전용 stdin 파이프로 호스트 종료 시 녹화를 안전하게 마무리합니다.",
          code: `# 1. 실행 파일, 녹화 폴더, 빌드 지문, 지원 기능 고정
spka --version --json

# 2. 전용 stdin 파이프로 호스트 앱 수명과 녹화 종료 연결
spka start --window "$WIN_ID" --stop-on-stdin-eof

# 3. 허용 목록에 있는 불투명 ID만 이벤트로 기록 (디스크 동기화 후 응답)
spka event "$ID" change.applied '{"request":"r7","item":"i3","revision":"v2"}'

# 4. 메모 요청 결과 추적 (saved / cancelled / failed / interrupted)
spka annotate "$ID"
spka stop "$ID"`,
        },
        {
          id: "agent",
          label: "에이전트에 연결",
          heading: "코딩 에이전트에게 마크다운 문서와 SKILL.md 바로 전달하기",
          desc: "Cloudflare 엣지에서 모든 /docs 경로가 Accept: text/markdown 협상을 지원하며, .md 및 /llms.txt를 직접 제공합니다.",
          code: `# 에이전트용 전체 문서 지도 가져오기
curl -s https://spkaloud.stdy.blog/ko/llms.txt

# 또는 문서 URL에 마크다운 헤더로 바로 요청
curl -sH "Accept: text/markdown" https://spkaloud.stdy.blog/ko/docs/cli

# 휴대용 spkaloud 에이전트 스킬 설치
mkdir -p ~/.agents/skills/spkaloud
curl -fsSL https://spkaloud.stdy.blog/SKILL.md -o ~/.agents/skills/spkaloud/SKILL.md`,
        },
      ],
    },
    measurements: {
      kicker: "실측 수치와 검증 경계",
      title: "추측 대신 Apple Silicon 실측치와 증명 범위를 함께 공개합니다.",
      lead: "Rust가 회차·명령·보관을, Swift가 AppKit·ScreenCaptureKit·AVFoundation을 담당합니다. Lean 4로 두 언어의 순수 규칙을 생성하고 TLA+로 동시 순서를 검사합니다.",
      stats: [
        { value: "1.66 MB", label: "서명된 앱, CLI, 캡처 도우미, 아이콘 전체 합계" },
        { value: "5.70 MB/분", label: "2560×1440 스크롤 10fps + 48kHz 음성, 누락 0건" },
        { value: "2.45 ms", label: "CLI 상태 조회 중앙값 (호스트 이벤트 동기화 7.03 ms)" },
        { value: "20 / 20", label: "1분 합성 영상 속 200ms 팝업 전량 포착 (분석 1.49초)" },
      ],
      guarantees: [
        {
          title: "선택·구간 규칙 증명 (Lean 4)",
          body: "영역 선택은 드래그로 시작해 화면 안에 들어가야 합니다. 구간은 반열린 구간이며 중첩 발췌는 한 번의 직접 발췌와 일치합니다. 자동 후보 상한과 무관하게 직접 남긴 메모는 모두 보존됩니다.",
        },
        {
          title: "동기화·공개 순서 검사 (TLA+)",
          body: "이벤트는 디스크 동기화 뒤 응답하고, 미디어가 완료된 뒤에만 매니페스트를 공개합니다. 취소되거나 실패한 시도가 이전 완료본을 대신 전달할 수 없습니다.",
        },
        {
          title: "구조적인 프라이버시 경계",
          body: "자동 조작 기록에는 입력한 글자, 원시 키, 클립보드 내용, 앱 이름이 남지 않습니다. 다만 녹화 화면에는 문서나 알림이 찍힐 수 있으므로 외부 공유 전 반드시 확인하세요.",
        },
        {
          title: "정직한 한계 명시",
          body: "형식 모델은 OS 권한, 하드웨어 인코더, 컴파일러, 전원 차단 시 내구성을 증명하지 않습니다. 합성 시험과 실제 Mac 물리 확인 결과를 항상 분리해 기록합니다.",
        },
      ],
      agentStripTitle: "AI 코딩 에이전트와 함께 쓰고 계신가요?",
      agentStripDesc: "에이전트에게 마크다운 색인, 통합 문서, 또는 SKILL.md 주소를 바로 넘겨주세요.",
    },
    footer: {
      note: "MIT 라이선스 · macOS 15+ · 로컬 우선 화면·음성 피드백 녹화 도구.",
    },
  },
};
