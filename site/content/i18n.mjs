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
    copyMd: "Copy .md",
    viewMd: ".md",
    onThisPage: "On this page",
    forAgents: "Agent endpoints",
    searchDocs: "Filter docs…",
    previous: "Previous",
    next: "Next",
    hero: {
      title: "Record your Mac screen and voice. Show your agent what happened before and after a problem.",
      sub: "Local HEVC, voice, frame marks and optional host events on one timeline. macOS 15+, MIT, 1.66 MB, no daemon.",
      primaryCta: "Documentation",
      installLabel: "Homebrew install",
      meta: [
        "macOS 15+ · Command Line Tools",
        "No account or cloud upload",
        "Skip brew trust if unavailable",
      ],
      stageTitle: "5-second sample · 69 kB",
      stageQuote: "“I closed the preview on slide eighteen. Why am I back on slide one?”",
      eventsHeading: "Timeline events",
      unmute: "Unmute",
      mute: "Mute",
      events: [
        { ms: 29, label: "0.029 s", kind: "preview", note: "Slide 18 preview opens" },
        { ms: 1800, label: "1.800 s", kind: "frame", note: "Pointer on close button (18 / 24)" },
        { ms: 1958, label: "1.958 s", kind: "closePreview", note: "Close logged; screen still on slide 18" },
        { ms: 2121, label: "2.121 s", kind: "editor", note: "Editor jumps to slide 1 (01 / 24)" },
      ],
      openCompare: "Open Before/After comparison.html ↗",
    },
    journey: {
      kicker: "Say it once",
      title: "Start to verification in five steps.",
      steps: [
        {
          num: "01 · Start",
          title: "Pick one scope. Never silently widen it.",
          summary: "Window, app, display or dragged region — optional mic (no system audio) and optional Input Monitoring. Red timer means live; <kbd>⌃⌥S</kbd> stops.",
          video: "/media/guide-en.mp4",
          poster: "/media/guide-en.png",
          cmd: "spka start --pick window",
          docHref: "/docs/recording/",
          docLabel: "Scopes & permissions →",
          extraDetailsTitle: "macOS permission prompts",
          extraImage: "/media/permissions-en.png",
          extraImageAlt: "Screen required; microphone and Input Monitoring optional.",
        },
        {
          num: "02 · Point & Narrate",
          title: "Freeze, step back 5s, mark the spot.",
          summary: "Press <kbd>⌃⌥A</kbd> without stopping the mic. Step back with <kbd>←</kbd>/<kbd>→</kbd>, drag a box, hit <kbd>Return</kbd> — a brief checkmark confirms disk sync.",
          video: "/media/annotate-en.mp4",
          poster: "/media/annotate-en.png",
          cmd: "spka annotate \"$ID\"",
          docHref: "/docs/recording/#annotations",
          docLabel: "Annotations →",
        },
        {
          num: "03 · Review & Triage",
          title: "Scan timelines and hear still-screen speech.",
          summary: "Scrub waveforms, note squares and action dots natively — or stream 1-minute sheets with ±2 s audio (WAV or <code>--flac</code>), gap flags and <code>--crop pick</code>.",
          video: "/media/review-en.mp4",
          poster: "/media/review-en.png",
          cmd: "spka review \"$ID\" --all --out pages",
          docHref: "/docs/reviewing/",
          docLabel: "Interactive review docs →",
        },
        {
          num: "04 · Share Narrowly",
          title: "Keep the original local. Cut only what leaves.",
          summary: "Export Video + Sound, Silent, Audio Only, or Movie + Events. <code>spka clip</code> rebases events to 0 ms and strips session IDs.",
          video: "/media/share-en.mp4",
          poster: "/media/share-en.png",
          cmd: "spka clip \"$ID\" 1550 2000 excerpt",
          docHref: "/docs/cli/#export",
          docLabel: "Export rules →",
        },
        {
          num: "05 · Verify a Fix",
          title: "Align the same action. Check pixels side by side.",
          summary: "Match two recordings by host event or explicit time (1958 ms ↔ 1420 ms) into a local <code>comparison.html</code> showing action + post-action outcome.",
          video: "/media/verify-en.mp4",
          poster: "/media/verify-en.png",
          cmd: "spka compare \"$BEFORE\" \"$AFTER\" --event closePreview --out pair",
          docHref: "/docs/reviewing/#compare",
          docLabel: "Comparison docs →",
          liveDemoHref: "/demo/compare/comparison.html",
          liveDemoLabel: "Live comparison.html ↗",
        },
      ],
    },
    developers: {
      kicker: "CLI, Hosts & Agents",
      title: "One local command interface.",
      tabs: [
        {
          id: "sample",
          label: "Sample (no permissions)",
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
          label: "Host adapter",
          code: `spka --version --json
spka start --window "$WIN_ID" --stop-on-stdin-eof
spka event "$ID" change.applied '{"request":"r7","item":"i3","revision":"v2"}'
spka annotate "$ID"
spka stop "$ID"`,
        },
        {
          id: "agent",
          label: "Coding agent",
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
      title: "Measured on Apple M1 Max.",
      tableHead: ["Metric", "Result", "Condition"],
      rows: [
        ["Signed app + CLI + helper + icon", "1.66 MB", "Release bundle"],
        ["1-min 2560×1440 @ 10 fps + 48 kHz voice", "5.70 MB", "0 drops; varies with motion"],
        ["200 ms synthetic popups in 1 min", "20 / 20", "1.49 s scan with distractor"],
        ["CLI status / synced host event", "2.45 ms / 7.03 ms", "Median of 50 calls"],
        ["Verified page retry (reused: true)", "42 ms vs 1,384 ms", "33× faster on 60 s page"],
      ],
      boundaries: [
        "<strong>Lean 4:</strong> monotone time, display-bounded drag crop, half-open nested cut law, note preservation, host state machine.",
        "<strong>TLA+ (48,826 states):</strong> fsync before ack, media completion before manifest, note/stop races, stale copy blocking.",
        "<strong>Unproved runtime boundary:</strong> OS permissions, hardware codecs, Korean IME, power loss — tested separately on macOS.",
      ],
    },
    footer: {
      note: "MIT · macOS 15+ · Local-first screen & voice feedback.",
    },
  },
  ko: {
    langName: "한국어",
    skip: "본문으로 건너뛰기",
    nav: {
      journey: "여정",
      developers: "CLI · 에이전트",
      measurements: "실측 · 검증",
      docs: "문서",
      github: "GitHub",
    },
    themeToggle: "색상 테마 전환",
    copy: "복사",
    copied: "복사됨",
    copyMd: ".md 복사",
    viewMd: ".md",
    onThisPage: "목차",
    forAgents: "에이전트 주소",
    searchDocs: "문서 필터…",
    previous: "이전",
    next: "다음",
    hero: {
      title: "Mac에서 화면과 목소리를 녹화하고, 내 에이전트에게 문제 전후를 보여 주세요.",
      sub: "HEVC 영상, 목소리, 장면 메모, 선택적 외부 앱 이벤트를 로컬 타임라인 하나에 담습니다. macOS 15+, MIT, 1.66 MB, 데몬 없음.",
      primaryCta: "문서 보기",
      installLabel: "Homebrew 설치",
      meta: [
        "macOS 15+ · Apple 명령줄 도구",
        "계정·클라우드 업로드 없음",
        "구버전 Homebrew는 brew trust 생략",
      ],
      stageTitle: "5초 합성 샘플 · 69 kB",
      stageQuote: "“18장에서 미리보기를 닫았는데, 왜 첫 장으로 돌아가죠?”",
      eventsHeading: "타임라인 이벤트",
      unmute: "음성 켜기",
      mute: "음소거",
      events: [
        { ms: 29, label: "0.029 s", kind: "preview", note: "18장 미리보기 열림" },
        { ms: 1800, label: "1.800 s", kind: "frame", note: "닫기(×) 위 포인터 (18 / 24)" },
        { ms: 1958, label: "1.958 s", kind: "closePreview", note: "닫힘 기록 (화면은 아직 18장)" },
        { ms: 2121, label: "2.121 s", kind: "editor", note: "편집기가 1장(01 / 24)으로 튕김" },
      ],
      openCompare: "실제 Before/After comparison.html ↗",
    },
    journey: {
      kicker: "한 번만 말하세요",
      title: "문제 발견부터 수정 검증까지 다섯 단계.",
      steps: [
        {
          num: "01 · 시작",
          title: "고른 범위만 찍고 몰래 넓히지 않습니다.",
          summary: "창·앱·화면·드래그 영역 중 하나를 고릅니다. 마이크(시스템 소리 제외)와 입력 모니터링은 선택이며, 빨간 타이머 후 <kbd>⌃⌥S</kbd>로 중지합니다.",
          video: "/media/guide-ko.mp4",
          poster: "/media/guide-ko.png",
          cmd: "spka start --pick window",
          docHref: "/ko/docs/recording/",
          docLabel: "범위와 권한 →",
          extraDetailsTitle: "macOS 권한 안내 보기",
          extraImage: "/media/permissions-ko.png",
          extraImageAlt: "화면 필수, 마이크와 입력 모니터링 선택 권한 안내.",
        },
        {
          num: "02 · 가리키기",
          title: "멈추고, 5초 되돌려, 바로 표시합니다.",
          summary: "마이크를 끊지 않고 <kbd>⌃⌥A</kbd>로 장면을 멈춥니다. <kbd>←</kbd>/<kbd>→</kbd>로 직전 장면을 골라 네모를 그리고 <kbd>Return</kbd>을 누르면 디스크 동기화 후 체크가 뜹니다.",
          video: "/media/annotate-ko.mp4",
          poster: "/media/annotate-ko.png",
          cmd: "spka annotate \"$ID\"",
          docHref: "/ko/docs/recording/#annotations",
          docLabel: "메모 기능 →",
        },
        {
          num: "03 · 검토",
          title: "긴 녹화도 정적 화면의 말까지 놓치지 않습니다.",
          summary: "네이티브 타임라인으로 파형·메모·조작을 훑거나, CLI로 1분 화면판·±2초 문맥 음성(WAV/<code>--flac</code>)·누락 표시·<code>--crop pick</code>을 추출합니다.",
          video: "/media/review-ko.mp4",
          poster: "/media/review-ko.png",
          cmd: "spka review \"$ID\" --all --out pages",
          docHref: "/ko/docs/reviewing/",
          docLabel: "인터랙티브 검토 문서 →",
        },
        {
          num: "04 · 공유",
          title: "원본은 Mac에 두고 필요한 구간만 건넵니다.",
          summary: "영상+소리, 무음, 음성만, 영상+조작 기록 중 선택합니다. <code>spka clip</code>은 이벤트를 0 ms로 재정렬하고 세션 ID를 제거합니다.",
          video: "/media/share-ko.mp4",
          poster: "/media/share-ko.png",
          cmd: "spka clip \"$ID\" 1550 2000 excerpt",
          docHref: "/ko/docs/cli/#export",
          docLabel: "발췌 규칙 →",
        },
        {
          num: "05 · 검증",
          title: "같은 동작을 맞춰 수정 전후 화면을 대조합니다.",
          summary: "공통 이벤트나 두 시각으로 서로 다른 타이밍(1958 ms ↔ 1420 ms)을 정렬하고, 동작+직후 결과를 나란히 담은 로컬 <code>comparison.html</code>을 엽니다.",
          video: "/media/verify-ko.mp4",
          poster: "/media/verify-ko.png",
          cmd: "spka compare \"$BEFORE\" \"$AFTER\" --event closePreview --out pair",
          docHref: "/ko/docs/reviewing/#compare",
          docLabel: "비교 문서 →",
          liveDemoHref: "/demo/compare/comparison.html",
          liveDemoLabel: "실제 comparison.html ↗",
        },
      ],
    },
    developers: {
      kicker: "CLI · 호스트 · 에이전트",
      title: "하나의 로컬 명령 인터페이스.",
      tabs: [
        {
          id: "sample",
          label: "샘플 (권한 불필요)",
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
          label: "호스트 어댑터",
          code: `spka --version --json
spka start --window "$WIN_ID" --stop-on-stdin-eof
spka event "$ID" change.applied '{"request":"r7","item":"i3","revision":"v2"}'
spka annotate "$ID"
spka stop "$ID"`,
        },
        {
          id: "agent",
          label: "코딩 에이전트",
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
      title: "Apple M1 Max 실측치.",
      tableHead: ["항목", "결과", "조건"],
      rows: [
        ["서명된 앱 + CLI + 도우미 + 아이콘", "1.66 MB", "릴리스 번들"],
        ["2560×1440 1분 10 fps + 48 kHz 음성", "5.70 MB", "드롭 0건, 움직임에 따라 변동"],
        ["1분 합성 영상 속 200 ms 팝업", "20 / 20", "방해 요소 포함 1.49초 분석"],
        ["CLI 상태 조회 / 호스트 이벤트 동기화", "2.45 ms / 7.03 ms", "각 50회 중앙값"],
        ["검증된 페이지 재사용 (reused: true)", "42 ms vs 1,384 ms", "60초 페이지 33배 단축"],
      ],
      boundaries: [
        "<strong>Lean 4:</strong> 단조 경과 시간, 화면 내 드래그 크롭, 중첩 발췌 동치, 메모 전량 보존, 호스트 상태 머신.",
        "<strong>TLA+ (48,826 상태):</strong> 디스크 동기화 후 응답, 미디어 완료 후 발행, 메모·중지 경합, 실패 녹화 오복사 차단.",
        "<strong>형식 증명 밖 경계:</strong> OS 권한, 하드웨어 코덱, 한글 IME, 전원 차단 — 합성 시험과 실제 Mac에서 별도 확인.",
      ],
    },
    footer: {
      note: "MIT · macOS 15+ · 로컬 우선 화면·음성 피드백.",
    },
  },
};
