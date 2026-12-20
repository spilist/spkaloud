export const SITE_URL = "https://spkaloud.stdy.blog";
export const REPO_URL = "https://github.com/spilist/spkaloud";

export const INSTALL_CMD = `brew tap spilist/spkaloud https://github.com/spilist/spkaloud.git
brew trust --formula spilist/spkaloud/spkaloud
brew install spilist/spkaloud/spkaloud`;

export const UI = {
  en: {
    langName: "English",
    skip: "Skip to main content",
    nav: {
      journey: "Journey",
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
    forAgentsDesc: "Every docs page is served as raw Markdown via .md or Accept: text/markdown.",
    searchDocs: "Filter docs…",
    previous: "Previous",
    next: "Next",
    hero: {
      title: "Record your Mac screen and voice. Show your agent what happened before and after a problem.",
      sub: "Explain a problem once while you keep working. spkaloud puts video, microphone narration, explicit frame marks and optional host events on one local timeline — MIT licensed, 1.66 MB, macOS 15+, no account or background daemon.",
      primaryCta: "Read the docs",
      secondaryCta: "Copy SKILL.md",
      installLabel: "Homebrew install (builds stable release on your Mac)",
      meta: [
        "macOS 15+ · Apple Command Line Tools",
        "No Apple Developer account required",
        "Skip brew trust on older Homebrew versions that lack it",
      ],
      stageTitle: "Real 5-second synthetic sample · 69 kB",
      stageQuote: "“I closed the preview on slide eighteen. Why am I back on slide one?”",
      eventsHeading: "Synced timeline events",
      unmute: "Unmute voice",
      mute: "Mute voice",
      events: [
        { ms: 29, label: "0.029 s", kind: "preview", note: "Slide 18 preview opens" },
        { ms: 1800, label: "1.800 s", kind: "frame", note: "Pointer reaches close button (18 / 24)" },
        { ms: 1958, label: "1.958 s", kind: "closePreview", note: "Host records close; screen still shows slide 18" },
        { ms: 2121, label: "2.121 s", kind: "editor", note: "Editor lands on slide 1 (01 / 24) instead of 18" },
      ],
      sampleFooter: "Recorded with the production encoder from synthetic frames and eSpeak audio.",
      openCompare: "Open live Before/After comparison.html ↗",
    },
    journey: {
      kicker: "Say it once",
      title: "Five stages from noticing a defect to verifying the fix.",
      lead: "Every stage removes handoff steps instead of adding a new workflow. Each video and comparison below is regenerated from real spka outputs.",
      steps: [
        {
          num: "01 · Start",
          title: "Choose what may be recorded. Never silently widen scope.",
          jtbd: "Capture one window, an app on the current display, a full display, or a dragged region — with optional microphone and optional Input Monitoring.",
          detail: "System audio is excluded. Wait for the red timer before speaking, and stop anytime with <kbd>⌃⌥S</kbd>. A cancelled picker never falls back to a broader target.",
          video: "/media/guide-en.mp4",
          poster: "/media/guide-en.png",
          cmd: "spka start --pick window",
          docHref: "/docs/recording/",
          docLabel: "Recording & scopes →",
          extraDetailsTitle: "First-run macOS permission prompts",
          extraImage: "/media/permissions-en.png",
          extraImageAlt: "Simplified macOS prompts: screen required, microphone for narration, Input Monitoring optional.",
        },
        {
          num: "02 · Point & Narrate",
          title: "Freeze the frame, step back up to 5 seconds, and mark the defect.",
          jtbd: "Press <kbd>⌃⌥A</kbd> while talking to hold the picture without cutting the microphone. Step back with <kbd>←</kbd>/<kbd>→</kbd>, drag a rectangle, press <kbd>Return</kbd>.",
          detail: "A brief checkmark confirms the note synced to disk separately from the movie — even with automatic Interactions off. Window and verified separate-app captures can show a click-through badge when the menu bar is hidden.",
          video: "/media/annotate-en.mp4",
          poster: "/media/annotate-en.png",
          cmd: "spka annotate \"$ID\"",
          docHref: "/docs/recording/#annotations",
          docLabel: "Explicit annotations →",
        },
        {
          num: "03 · Review & Triage",
          title: "Locate candidate moments cheaply, then listen to the original audio.",
          jtbd: "Scrub waveforms, orange note squares and blue action dots in the native review window — or stream 1-minute contact sheets with ±2 s overlapping audio from the CLI.",
          detail: "Flags sound over a still screen (<code>audioWithoutIndexedChangeMs</code>), separates capture gaps from silence, supports lossless <code>--flac</code>, and zooms into one area after recording via <code>--crop pick</code>.",
          video: "/media/review-en.mp4",
          poster: "/media/review-en.png",
          cmd: "spka review \"$ID\" --all --out pages",
          docHref: "/docs/reviewing/",
          docLabel: "Review workflow →",
        },
        {
          num: "04 · Share Narrowly",
          title: "Keep the original private. Hand off only the interval and tracks needed.",
          jtbd: "Copy a local review request for the original, or trim a range and choose Video + Sound, Silent Video, Audio Only, or Movie + Events.",
          detail: "<code>spka clip</code> rebases events to 0 ms and removes the transport session ID. A standalone MP4/MOV never discovers adjacent logs. <code>spka recover</code> exports readable fragments from interrupted sessions.",
          video: "/media/share-en.mp4",
          poster: "/media/share-en.png",
          cmd: "spka clip \"$ID\" 1550 2000 excerpt",
          docHref: "/docs/cli/#export",
          docLabel: "Export & privacy →",
        },
        {
          num: "05 · Verify a Fix",
          title: "Repeat the same action and inspect before and after side by side.",
          jtbd: "Align two recordings by one shared host event or explicit timestamps — even at different offsets (1958 ms vs 1420 ms) — and open the local <code>comparison.html</code>.",
          detail: "Shows both the aligned action and the frame right after it (Bug: <code>01 / 24</code> vs Fixed: <code>18 / 24</code>) alongside excerpt windows, audio controls and marked regions, without embedding raw note text or absolute paths.",
          video: "/media/verify-en.mp4",
          poster: "/media/verify-en.png",
          cmd: "spka compare \"$BEFORE\" \"$AFTER\" --event closePreview --out pair",
          docHref: "/docs/reviewing/#compare",
          docLabel: "Comparing fixes →",
          liveDemoHref: "/demo/compare/comparison.html",
          liveDemoLabel: "Open live Before/After comparison.html ↗",
        },
      ],
    },
    developers: {
      kicker: "One local interface",
      title: "Menu, terminal, host apps and coding agents share spka.",
      lead: "No background daemon runs between sessions. Host adapters are optional, and every documentation page is machine-readable Markdown.",
      tabs: [
        {
          id: "sample",
          label: "Try the sample",
          heading: "Exercise the review loop with zero permissions",
          desc: "Run from a checkout against docs/sample. These commands also run in tests/check.sh and when regenerating this site.",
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
          heading: "Pin the build, tie recording to stdin EOF, sync opaque facts",
          desc: "Check capabilities and SHA-256 build fingerprint once. Keep a private stdin pipe open until your app exits.",
          code: `spka --version --json
spka start --window "$WIN_ID" --stop-on-stdin-eof
spka event "$ID" change.applied '{"request":"r7","item":"i3","revision":"v2"}'
spka annotate "$ID"
spka stop "$ID"`,
        },
        {
          id: "agent",
          label: "Use with an agent",
          heading: "Markdown endpoints, structured CLI manifest, and portable SKILL.md",
          desc: "Every /docs URL supports Accept: text/markdown on Cloudflare edge, plus direct .md, /docs/cli.json, and /llms.txt.",
          code: `curl -s https://spkaloud.stdy.blog/llms.txt
curl -sH "Accept: text/markdown" https://spkaloud.stdy.blog/docs/cli
curl -s https://spkaloud.stdy.blog/docs/cli.json

mkdir -p ~/.agents/skills/spkaloud
curl -fsSL https://spkaloud.stdy.blog/SKILL.md -o ~/.agents/skills/spkaloud/SKILL.md`,
        },
      ],
    },
    measurements: {
      kicker: "Evidence & Proof Boundaries",
      title: "Measured on Apple M1 Max. Formal models where pure rules apply.",
      lead: "Rust owns sessions, commands and archives; Swift owns macOS capture and UI; Lean 4 emits pure rules for both; TLA+ explores concurrent publication orderings.",
      tableHead: ["Measurement (Apple M1 Max, macOS 15)", "Result", "Scope / condition"],
      rows: [
        ["Signed app, CLI, capture helper and icon", "1.66 MB", "Release bundle (make bundle)"],
        ["1-min scrolling 2560×1440 @ 10 fps + 48 kHz voice", "5.70 MB", "0 reported video drops; real size varies with motion"],
        ["200 ms synthetic popups in 1-min 1280×720 clip", "20 / 20", "1.49 s scan with blinking distractor"],
        ["CLI status / synced host event median", "2.45 ms / 7.03 ms", "50 calls each during one synthetic capture"],
        ["Verified review page retry (reused: true)", "42 ms vs 1,384 ms", "Median of 7 paired runs on 60 s synthetic page"],
      ],
      boundariesHeading: "What is proved vs. what remains a runtime check",
      boundaries: [
        "<strong>Lean 4 generated rules:</strong> monotone elapsed time, drag-first display-bounded region crops, half-open nested cut equality, preservation of all explicit notes under candidate caps, and host request state transitions.",
        "<strong>TLA+ finite model (48,826 states):</strong> disk sync before acknowledgement, media completion before manifest publication, note save/cancel/stop races, and blocking stale or cancelled copies.",
        "<strong>Outside formal proofs:</strong> OS permission prompts, hardware encoders, compiler backends, Korean IME composition, and power-loss durability are verified separately with synthetic and physical Mac checks.",
      ],
      agentStripTitle: "Handing spkaloud to a coding agent?",
      agentStripDesc: "Use the curated Markdown map, single-shot context, JSON CLI manifest, or portable SKILL.md.",
    },
    footer: {
      note: "MIT License · macOS 15+ · Local-first screen & voice feedback.",
    },
  },
  ko: {
    langName: "한국어",
    skip: "본문으로 건너뛰기",
    nav: {
      journey: "사용자 여정",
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
    forAgentsDesc: "모든 문서 페이지는 .md 경로 또는 Accept: text/markdown 헤더로 원문 마크다운을 반환합니다.",
    searchDocs: "문서 필터…",
    previous: "이전 문서",
    next: "다음 문서",
    hero: {
      title: "Mac에서 화면과 목소리를 녹화하고, 내 에이전트에게 문제 전후를 보여 주세요.",
      sub: "작업 흐름을 끊지 않고 한 번만 설명하세요. spkaloud는 화면·목소리·직접 찍은 메모·선택적 외부 앱 이벤트를 하나의 로컬 타임라인에 남깁니다. MIT, 1.66 MB, macOS 15+, 계정·상주 데몬 없음.",
      primaryCta: "문서 보기",
      secondaryCta: "SKILL.md 복사",
      installLabel: "Homebrew 설치 (이 Mac에서 안정판 직접 빌드)",
      meta: [
        "macOS 15+ · Apple 명령줄 도구 필요",
        "Apple Developer 가입 불필요",
        "brew trust가 없는 구버전 Homebrew에서는 둘째 줄 생략",
      ],
      stageTitle: "실제 인코더로 만든 5초 합성 샘플 · 69 kB",
      stageQuote: "“18장에서 미리보기를 닫았는데, 왜 첫 장으로 돌아가죠?”",
      eventsHeading: "타임라인 동기화 이벤트",
      unmute: "음성 켜기",
      mute: "음소거",
      events: [
        { ms: 29, label: "0.029 s", kind: "preview", note: "18장 미리보기 열림" },
        { ms: 1800, label: "1.800 s", kind: "frame", note: "닫기(×) 버튼 위에 포인터 이동 (18 / 24)" },
        { ms: 1958, label: "1.958 s", kind: "closePreview", note: "호스트가 닫힘 기록 (화면은 아직 18장)" },
        { ms: 2121, label: "2.121 s", kind: "editor", note: "편집기가 18장이 아닌 1장(01 / 24)으로 돌아감" },
      ],
      sampleFooter: "실제 녹화 엔진에 합성 화면과 eSpeak 음성을 넣어 생성한 공개 예제입니다.",
      openCompare: "실제 수정 전/후 comparison.html 열기 ↗",
    },
    journey: {
      kicker: "한 번만 말하세요",
      title: "문제 발견부터 수정 검증까지 다섯 단계.",
      lead: "새 절차를 덧붙이는 대신 반복 설명을 지웠습니다. 아래 영상과 비교 결과는 실제 spka 출력물에서 재생성됩니다.",
      steps: [
        {
          num: "01 · 녹화 시작",
          title: "녹화할 대상만 고릅니다. 범위를 몰래 넓히지 않습니다.",
          jtbd: "윈도우 하나, 같은 화면의 앱, 전체 화면, 또는 드래그한 영역만 선택해 녹화합니다. 마이크와 입력 모니터링은 선택 사항입니다.",
          detail: "시스템 오디오는 담지 않습니다. 빨간 타이머가 켜지면 말하고 <kbd>⌃⌥S</kbd>로 중지합니다. 취소된 선택 창이 더 넓은 녹화로 넘어가지 않습니다.",
          video: "/media/guide-ko.mp4",
          poster: "/media/guide-ko.png",
          cmd: "spka start --pick window",
          docHref: "/ko/docs/recording/",
          docLabel: "녹화와 범위 →",
          extraDetailsTitle: "처음 뜨는 macOS 권한 창 보기",
          extraImage: "/media/permissions-ko.png",
          extraImageAlt: "화면만 필수, 목소리용 마이크, 선택 사항인 입력 모니터링 권한 안내 그림.",
        },
        {
          num: "02 · 바로 가리키기",
          title: "장면을 멈추고 최대 5초 전으로 되돌려 문제 위치를 표시합니다.",
          jtbd: "말하는 중 <kbd>⌃⌥A</kbd>를 누르면 마이크는 계속 녹음된 채 화면만 멈춥니다. <kbd>←</kbd>/<kbd>→</kbd>로 직전 장면을 골라 네모를 그리고 <kbd>Return</kbd>을 누릅니다.",
          detail: "디스크 동기화가 끝나면 메뉴 막대에 잠깐 체크 표시가 뜹니다. 자동 조작 기록을 꺼도 메모는 남으며, 메뉴 막대가 숨겨진 창 녹화에서는 클릭 통과 표시창을 띄웁니다.",
          video: "/media/annotate-ko.mp4",
          poster: "/media/annotate-ko.png",
          cmd: "spka annotate \"$ID\"",
          docHref: "/ko/docs/recording/#annotations",
          docLabel: "장면 메모와 표시 →",
        },
        {
          num: "03 · 검토와 탐색",
          title: "긴 녹화도 전부 다시 보지 않고 핵심 구간과 원음을 찾습니다.",
          jtbd: "네이티브 검토 창에서 파형·주황색 메모 네모·파란 조작 점을 훑거나, CLI로 1분 단위 화면판과 앞뒤 2초 문맥 음성을 한 번에 추출합니다.",
          detail: "정적 화면의 음성(<code>audioWithoutIndexedChangeMs</code>)과 입력 공백을 구분하고, 무손실 <code>--flac</code>과 녹화 후 영역 확대(<code>--crop pick</code>)를 지원합니다.",
          video: "/media/review-ko.mp4",
          poster: "/media/review-ko.png",
          cmd: "spka review \"$ID\" --all --out pages",
          docHref: "/ko/docs/reviewing/",
          docLabel: "검토 워크플로 →",
        },
        {
          num: "04 · 필요한 만큼만 공유",
          title: "원본은 Mac에 두고, 받는 대상에 맞는 구간과 트랙만 건넵니다.",
          jtbd: "원본 검토 요청을 바로 복사하거나, 구간을 잘라 영상+소리·무음 영상·음성만·영상+조작 기록 중 필요한 트랙만 저장합니다.",
          detail: "<code>spka clip</code>은 이벤트 시각을 0 ms로 맞추고 세션 ID를 제거합니다. MP4 파일만 열면 인접 로그를 읽지 않으며, <code>spka recover</code>로 중단된 녹화의 조각을 복구합니다.",
          video: "/media/share-ko.mp4",
          poster: "/media/share-ko.png",
          cmd: "spka clip \"$ID\" 1550 2000 excerpt",
          docHref: "/ko/docs/cli/#export",
          docLabel: "발췌와 프라이버시 →",
        },
        {
          num: "05 · 수정 검증",
          title: "같은 동작을 다시 실행하고 수정 전후를 나란히 대조합니다.",
          jtbd: "공통 외부 앱 이벤트나 두 시각으로 서로 다른 타이밍(1958 ms vs 1420 ms)의 두 녹화를 맞추고 로컬 <code>comparison.html</code>을 엽니다.",
          detail: "동작 순간과 직후 결과 프레임(버그 <code>01 / 24</code> vs 수정 <code>18 / 24</code>), 발췌 구간, 오디오 컨트롤, 메모 영역을 메모 원문·절대 경로 노출 없이 한 화면에 보여줍니다.",
          video: "/media/verify-ko.mp4",
          poster: "/media/verify-ko.png",
          cmd: "spka compare \"$BEFORE\" \"$AFTER\" --event closePreview --out pair",
          docHref: "/ko/docs/reviewing/#compare",
          docLabel: "수정 전후 비교 →",
          liveDemoHref: "/demo/compare/comparison.html",
          liveDemoLabel: "실제 수정 전/후 comparison.html 열기 ↗",
        },
      ],
    },
    developers: {
      kicker: "하나의 로컬 인터페이스",
      title: "메뉴, 터미널, 호스트 앱, 코딩 에이전트가 모두 spka를 씁니다.",
      lead: "녹화하지 않을 때는 데몬이 돌지 않습니다. 호스트 연동은 선택 사항이며, 모든 문서는 기계가 바로 읽는 마크다운입니다.",
      tabs: [
        {
          id: "sample",
          label: "권한 없이 예제 실행",
          heading: "화면 권한 없이 전체 검토 루프 체험하기",
          desc: "저장소 루트에서 docs/sample을 대상으로 실행합니다. tests/check.sh와 이 사이트 데모 생성도 같은 명령을 검증합니다.",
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
          desc: "지원 기능과 SHA-256 빌드 지문을 한 번 고정하고, 전용 stdin 파이프로 호스트 종료 시 녹화를 안전하게 마무리합니다.",
          code: `spka --version --json
spka start --window "$WIN_ID" --stop-on-stdin-eof
spka event "$ID" change.applied '{"request":"r7","item":"i3","revision":"v2"}'
spka annotate "$ID"
spka stop "$ID"`,
        },
        {
          id: "agent",
          label: "에이전트에 연결",
          heading: "마크다운 엔드포인트, CLI JSON 매니페스트, SKILL.md",
          desc: "Cloudflare 엣지에서 모든 /docs 경로가 Accept: text/markdown을 지원하며, .md, /docs/cli.json, /ko/llms.txt를 제공합니다.",
          code: `curl -s https://spkaloud.stdy.blog/ko/llms.txt
curl -sH "Accept: text/markdown" https://spkaloud.stdy.blog/ko/docs/cli
curl -s https://spkaloud.stdy.blog/docs/cli.json

mkdir -p ~/.agents/skills/spkaloud
curl -fsSL https://spkaloud.stdy.blog/SKILL.md -o ~/.agents/skills/spkaloud/SKILL.md`,
        },
      ],
    },
    measurements: {
      kicker: "실측 근거와 증명 경계",
      title: "Apple M1 Max 실측치와 형식 검증 범위를 투명하게 공개합니다.",
      lead: "Rust가 회차·명령·보관을, Swift가 macOS 캡처와 UI를 맡고, Lean 4로 순수 규칙을 생성하며 TLA+로 동시 발행 순서를 검사합니다.",
      tableHead: ["실측 항목 (Apple M1 Max, macOS 15)", "결과", "조건 및 범위"],
      rows: [
        ["서명된 앱, CLI, 캡처 도우미, 아이콘 합계", "1.66 MB", "릴리스 번들 (make bundle)"],
        ["2560×1440 스크롤 1분 10 fps + 48 kHz 음성", "5.70 MB", "영상 드롭 0건, 실제 크기는 화면 변화에 따라 다름"],
        ["1280×720 1분 합성 영상의 200 ms 팝업", "20 / 20", "깜빡이는 방해 요소 포함 분석 1.49초"],
        ["CLI 상태 조회 / 호스트 이벤트 동기화 중앙값", "2.45 ms / 7.03 ms", "합성 녹화 중 각 50회 호출"],
        ["검증된 검토 페이지 재사용 (reused: true)", "42 ms vs 1,384 ms", "133초 합성 영상 중간 60초 구간 7쌍 중앙값"],
      ],
      boundariesHeading: "증명된 범위와 런타임 확인이 필요한 경계",
      boundaries: [
        "<strong>Lean 4 생성 규칙:</strong> 단조 경과 시간, 드래그 시작·화면 내 영역 크롭, 중첩 발췌 동치, 자동 후보 상한과 무관한 메모 전량 보존, 호스트 요청 상태 전이.",
        "<strong>TLA+ 유한 모델 (48,826개 상태):</strong> 디스크 동기화 후 응답, 미디어 완료 후 매니페스트 공개, 메모 저장·취소·중지 경합, 실패·취소 녹화의 오복사 차단.",
        "<strong>형식 증명 밖의 경계:</strong> OS 권한 창, 하드웨어 인코더, 컴파일러, 메모 중 한글 IME 조합, 전원 차단 시 내구성은 합성 시험과 실제 Mac 확인으로 분리 검증합니다.",
      ],
      agentStripTitle: "코딩 에이전트에 spkaloud를 붙이시나요?",
      agentStripDesc: "마크다운 색인, 통합 문서, 기계 판독용 CLI JSON, 휴대용 SKILL.md를 바로 넘겨주세요.",
    },
    footer: {
      note: "MIT 라이선스 · macOS 15+ · 로컬 우선 화면·음성 피드백.",
    },
  },
};
