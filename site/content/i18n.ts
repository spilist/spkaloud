export type Locale = "en" | "ko";

export interface TheaterCopy {
  hint: string;
  hudLive: string;
  hudMarked: string;
  hudAfter: string;
  quoteBug: string;
  quoteMark: string;
  quoteAfter: string;
  btnBug: string;
  btnMark: string;
  btnAfter: string;
  tabAgent: string;
  tabCompare: string;
  tabLocal: string;
  agentUserLabel: string;
  agentUserPrompt: string;
  agentReplyLabel: string;
  agentCmd: string;
  agentReply: string;
  beforeTag: string;
  beforeBadge: string;
  afterTag: string;
  afterBadge: string;
  openCompare: string;
  localStatus: string;
  localItems: string[];
  markNote: string;
  badgeBug: string;
  badgeMark: string;
  badgeAfter: string;
  boundariesLink: string;
}

export interface JourneyStep {
  num: string;
  name: string;
  artifact: string;
  title: string;
  io: string;
  video: string;
  poster: string;
  cmd: string;
  docHref: string;
  docLabel: string;
  liveDemoHref?: string;
  liveDemoLabel?: string;
}

export interface DevTab {
  id: string;
  label: string;
  code: string;
}

export interface UiCopy {
  langName: string;
  skip: string;
  nav: {
    journey: string;
    boundaries: string;
    developers: string;
    measurements: string;
    docs: string;
    github: string;
  };
  themeToggle: string;
  copy: string;
  copied: string;
  copyMd: string;
  viewMd: string;
  onThisPage: string;
  forAgents: string;
  searchDocs: string;
  previous: string;
  next: string;
  hero: {
    titleLine1: string;
    titleLine2: string;
    sub: string;
    installCta: string;
    docsCta: string;
    meta: string[];
    theater: TheaterCopy;
  };
  install: {
    kicker: string;
    title: string;
    note: string;
    label: string;
  };
  journey: {
    kicker: string;
    title: string;
    allDocs: string;
    steps: JourneyStep[];
  };
  boundaries: {
    kicker: string;
    title: string;
  };
  developers: {
    kicker: string;
    title: string;
    tabs: DevTab[];
  };
  measurements: {
    kicker: string;
    title: string;
    tableHead: [string, string, string];
    rows: [string, string, string][];
    boundaries: string[];
  };
  footer: {
    note: string;
  };
}

export const SITE_URL = "https://spkaloud.stdy.blog";
export const REPO_URL = "https://github.com/spilist/spkaloud";
export const MEASURED = {
  version: "0.6.0-dev",
  bundleMB: 2.18,
  statusMs: 2.85,
  eventMs: 8.00,
  movieMB: 5.70,
};
const latency = `${MEASURED.statusMs.toFixed(2)} ms / ${MEASURED.eventMs.toFixed(2)} ms`;

export const INSTALL_CMD = `brew tap spilist/spkaloud https://github.com/spilist/spkaloud.git
brew trust --formula spilist/spkaloud/spkaloud
brew install spilist/spkaloud/spkaloud`;

export const UI: Record<Locale, UiCopy> = {
  en: {
    langName: "English",
    skip: "Skip to main content",
    nav: {
      journey: "Workflow",
      boundaries: "Privacy",
      developers: "CLI & Agents",
      measurements: "Benchmarks",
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
      titleLine1: "Say it once.",
      titleLine2: "Let your agent prove the fix.",
      sub: "Record a Mac bug while explaining it. Everything stays local, and your agent shows before and after side by side.",
      installCta: "Install on Mac",
      docsCta: "Documentation",
      meta: ["macOS 15+", "MIT · Free", "Saved locally"],
      theater: {
        hint: "Click × inside the preview — or step through below",
        hudLive: "00:02 · Recording",
        hudMarked: "✓ Mark saved @ 1.80s",
        hudAfter: "00:01 · Re-check after fix",
        quoteBug: "“I closed the preview on slide 18. Why am I back on slide 1?”",
        quoteMark: "Pressed ⌃⌥A → rewound 5s to slide 18, boxed the × button, synced to disk.",
        quoteAfter: "Re-ran the same close action after the fix → stays cleanly on slide 18.",
        btnBug: "1 · Click × (Bug)",
        btnMark: "2 · ⌃⌥A Rewind & mark",
        btnAfter: "3 · After fix",
        tabAgent: "Agent handoff",
        tabCompare: "Before / After",
        tabLocal: "Stays local",
        agentUserLabel: "Pasted 1 line from clipboard",
        agentUserPrompt: "Closing slide 18 preview jumps back to slide 1: ~/Movies/spkaloud/2026-12-17…",
        agentReplyLabel: "Agent locates & fixes",
        agentCmd: "spka around latest 1958",
        agentReply: "Found reset at 2.30s right after closing at 1.96s. Fixed close handler to keep slide 18.",
        beforeTag: "Before · right after ×",
        beforeBadge: "01 / 24 · Bug",
        afterTag: "After · right after ×",
        afterBadge: "18 / 24 · Fixed",
        openCompare: "Open full Before / After report ↗",
        localStatus: "0 bytes uploaded · no daemon running",
        localItems: [
          "Video & mic saved only in ~/Movies/spkaloud",
          "System audio, typed keys & clipboard never captured",
          "Only the path or clip you explicitly share leaves your Mac",
        ],
        markNote: "Closed slide 18 → jumped to 1",
        badgeBug: "Bug: jumped from slide 18 → 01 / 24 (2.12s)",
        badgeMark: "⌃⌥A · rewound 5s + marked region synced",
        badgeAfter: "Verified: stays on slide 18 / 24 after closing",
        boundariesLink: "Inspect data boundaries ↓",
      },
    },
    install: {
      kicker: "Install",
      title: "Build the stable version on your Mac.",
      note: "Requires Apple Command Line Tools (macOS 15.2+ SDK). Skip brew trust on older Homebrew versions. Recordings stay in ~/Movies/spkaloud.",
      label: "Homebrew install",
    },
    journey: {
      kicker: "Workflow",
      title: "Five steps, one local timeline.",
      allDocs: "Browse all docs →",
      steps: [
        {
          num: "01",
          name: "Pick scope & record",
          artifact: "spka start",
          title: "Capture only the window, app, display or region you pick",
          io: "Chosen scope + optional mic → ~/Movies/spkaloud (never widened)",
          video: "/media/guide-en.mp4",
          poster: "/media/guide-en.png",
          cmd: "spka start --pick window",
          docHref: "/docs/recording/",
          docLabel: "Recording docs →",
        },
        {
          num: "02",
          name: "Rewind 5s & mark",
          artifact: "⌃⌥A",
          title: "Freeze the frame, step back 5 seconds, and draw a box without stopping your mic",
          io: "⌃⌥A + ←/→ rewind + box → synced mark separate from the movie",
          video: "/media/annotate-en.mp4",
          poster: "/media/annotate-en.png",
          cmd: "spka annotate \"$ID\"",
          docHref: "/docs/recording/#annotations",
          docLabel: "Annotations →",
        },
        {
          num: "03",
          name: "Review timeline & pages",
          artifact: "spka review",
          title: "Resume unplayed sound or check each minute with overlapping audio",
          io: "Long recording → 1-min sheets + WAV/FLAC + gap flags",
          video: "/media/review-en.mp4",
          poster: "/media/review-en.png",
          cmd: "spka review \"$ID\" --all --out pages",
          docHref: "/docs/reviewing/",
          docLabel: "Interactive review docs →",
        },
        {
          num: "04",
          name: "Trim & share narrowly",
          artifact: "spka video",
          title: "Keep the original local and export only the seconds and tracks needed",
          io: "900–3600 ms → 2.7 s of video and sound without events",
          video: "/media/share-en.mp4",
          poster: "/media/share-en.png",
          cmd: "spka video \"$ID\" 900 3600 cut.mp4",
          docHref: "/docs/cli/#export",
          docLabel: "Export rules →",
        },
        {
          num: "05",
          name: "Verify before & after",
          artifact: "spka compare",
          title: "Align the same action across two recordings and inspect both outcomes side by side",
          io: "Before + After recordings → self-contained local comparison.html",
          video: "/media/verify-en.mp4",
          poster: "/media/verify-en.png",
          cmd: "spka compare \"$BEFORE\" \"$AFTER\" --event closePreview --out pair",
          docHref: "/docs/reviewing/#compare",
          docLabel: "Comparison docs →",
          liveDemoHref: "/demo/compare/comparison.html",
          liveDemoLabel: "Open live report ↗",
        },
      ],
    },
    boundaries: {
      kicker: "Privacy & Boundaries",
      title: "What stays on your Mac, and what leaves only when you share.",
    },
    developers: {
      kicker: "For Developers & Coding Agents",
      title: "One local CLI, optional host contract, and agent-native docs.",
      tabs: [
        {
          id: "sample",
          label: "Try sample (no permissions)",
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
          label: "Host app adapter",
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
      kicker: "Benchmarks & Proof Boundaries",
      title: "Measured on Apple M1 Max.",
      tableHead: ["Metric", "Result", "Condition"],
      rows: [
        ["App, CLI, helper and icon", `${MEASURED.bundleMB} MB`, `${MEASURED.version} · ad hoc`],
        ["1-min 2560×1440 @ 10 fps + 48 kHz tone", `${MEASURED.movieMB.toFixed(2)} MB`, "0 drops in a scrolling text test"],
        ["200 ms synthetic popups in 1 min", "20 / 20", "1.49 s scan with distractor"],
        ["CLI status / synced host event", latency, `${MEASURED.version} · median of 50 calls each`],
        ["Verified page retry (reused: true)", "42 ms vs 1,384 ms", "33× faster on 60 s page"],
      ],
      boundaries: [
        "<strong>Lean 4:</strong> monotone time, display-bounded drag crop, half-open nested cut law, note preservation, host state machine.",
        "<strong>TLA+</strong> checks recording order (48,826 states), playback (4,236) and source changes during export (61).",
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
      journey: "사용 흐름",
      boundaries: "데이터 경계",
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
      titleLine1: "한 번만 말하세요.",
      titleLine2: "에이전트가 보고 검증합니다.",
      sub: "Mac에서 버그를 말하면서 찍어 넘기세요. 모든 파일은 내 Mac에 남고, 수정 전후는 화면으로 나란히 확인합니다.",
      installCta: "Mac에 설치하기",
      docsCta: "문서 보기",
      meta: ["macOS 15+", "MIT · 무료", "Mac에 저장"],
      theater: {
        hint: "미리보기 우측 상단 ×를 직접 누르거나 아래 단계를 클릭해 보세요",
        hudLive: "00:02 · 녹화 중",
        hudMarked: "✓ 1.80초 장면에 메모 저장됨",
        hudAfter: "00:01 · 수정 후 재확인",
        quoteBug: "“18장에서 미리보기를 닫았는데, 왜 1장으로 돌아가죠?”",
        quoteMark: "⌃⌥A → 5초 전 18장 화면으로 되돌려 × 버튼에 네모 표시 · 디스크 동기화 완료.",
        quoteAfter: "수정 후 같은 닫기 동작을 다시 실행 → 18장이 그대로 유지됩니다.",
        btnBug: "1 · × 닫기 (버그)",
        btnMark: "2 · ⌃⌥A 5초 되돌려 표시",
        btnAfter: "3 · 수정 후 다시 닫기",
        tabAgent: "에이전트 전달",
        tabCompare: "수정 전·후 비교",
        tabLocal: "로컬 경계",
        agentUserLabel: "클립보드에서 붙여넣은 한 줄",
        agentUserPrompt: "18장 미리보기를 닫으면 1장으로 돌아가는 문제를 확인해줘: ~/Movies/spkaloud/2026-12-17…",
        agentReplyLabel: "에이전트 분석 · 수정",
        agentCmd: "spka around latest 1958",
        agentReply: "1.96초 닫기 클릭 직후(2.30초) 01/24로 초기화되는 원인을 확인해 닫기 핸들러를 수정했습니다.",
        beforeTag: "수정 전 · × 직후",
        beforeBadge: "01 / 24 · 버그",
        afterTag: "수정 후 · × 직후",
        afterBadge: "18 / 24 · 정상 유지",
        openCompare: "전체 수정 전·후 비교 리포트 열기 ↗",
        localStatus: "외부 업로드 0바이트 · 상주 데몬 없음",
        localItems: [
          "영상·음성은 ~/Movies/spkaloud 폴더에만 저장",
          "시스템 오디오·키 입력 글자·클립보드는 절대 수집 제외",
          "내가 직접 붙여넣거나 발췌한 항목만 외부로 전달",
        ],
        markNote: "18장 닫기 → 1장으로 튕김",
        badgeBug: "버그: 18장 → 01/24로 튕김 (2.12초)",
        badgeMark: "⌃⌥A · 5초 되돌림 + 영역 표시 저장됨",
        badgeAfter: "수정 확인: 닫기 직후에도 18 / 24 유지",
        boundariesLink: "데이터 경계 자세히 보기 ↓",
      },
    },
    install: {
      kicker: "설치",
      title: "이 Mac에서 안정판을 빌드합니다.",
      note: "macOS 15 이상과 Apple 명령줄 도구(macOS 15.2+ SDK)가 필요합니다. 구버전 Homebrew에서는 brew trust 줄을 생략하세요. 녹화는 ~/Movies/spkaloud에만 저장됩니다.",
      label: "Homebrew 설치",
    },
    journey: {
      kicker: "사용 흐름",
      title: "다섯 단계, 하나의 로컬 타임라인.",
      allDocs: "문서 전체 보기 →",
      steps: [
        {
          num: "01",
          name: "범위 선택 · 녹화",
          artifact: "spka start",
          title: "고른 창·앱·화면·영역만 찍고 절대 몰래 넓히지 않습니다",
          io: "선택 범위 + 선택 마이크 → ~/Movies/spkaloud 로컬 저장",
          video: "/media/guide-ko.mp4",
          poster: "/media/guide-ko.png",
          cmd: "spka start --pick window",
          docHref: "/ko/docs/recording/",
          docLabel: "녹화 문서 →",
        },
        {
          num: "02",
          name: "5초 되돌려 메모",
          artifact: "⌃⌥A",
          title: "마이크를 끊지 않고 화면만 멈춰 최대 5초 전 장면에 바로 표시합니다",
          io: "⌃⌥A + ←/→ 되돌리기 + 네모 → 영상과 분리된 동기화 메모",
          video: "/media/annotate-ko.mp4",
          poster: "/media/annotate-ko.png",
          cmd: "spka annotate \"$ID\"",
          docHref: "/ko/docs/recording/#annotations",
          docLabel: "메모 문서 →",
        },
        {
          num: "03",
          name: "타임라인 · 페이지 검토",
          artifact: "spka review",
          title: "미재생 소리부터 이어 듣거나 1분씩 화면과 앞뒤 음성을 함께 확인합니다",
          io: "긴 녹화 → 1분 화면판 + WAV/FLAC + 누락 표시",
          video: "/media/review-ko.mp4",
          poster: "/media/review-ko.png",
          cmd: "spka review \"$ID\" --all --out pages",
          docHref: "/ko/docs/reviewing/",
          docLabel: "인터랙티브 검토 문서 →",
        },
        {
          num: "04",
          name: "구간·트랙만 발췌",
          artifact: "spka video",
          title: "원본은 Mac에 두고 필요한 몇 초와 트랙만 잘라 건넵니다",
          io: "900–3600 ms → 조작 기록을 뺀 영상과 소리 2.7초",
          video: "/media/share-ko.mp4",
          poster: "/media/share-ko.png",
          cmd: "spka video \"$ID\" 900 3600 cut.mp4",
          docHref: "/ko/docs/cli/#export",
          docLabel: "발췌 규칙 →",
        },
        {
          num: "05",
          name: "수정 전후 나란히 검증",
          artifact: "spka compare",
          title: "수정 전후 두 녹화의 같은 동작을 맞춰 직후 결과를 한 화면에서 대조합니다",
          io: "수정 전 + 수정 후 녹화 → 로컬 comparison.html 리포트",
          video: "/media/verify-ko.mp4",
          poster: "/media/verify-ko.png",
          cmd: "spka compare \"$BEFORE\" \"$AFTER\" --event closePreview --out pair",
          docHref: "/ko/docs/reviewing/#compare",
          docLabel: "비교 문서 →",
          liveDemoHref: "/demo/compare/comparison.html",
          liveDemoLabel: "실제 비교 리포트 ↗",
        },
      ],
    },
    boundaries: {
      kicker: "데이터 경계",
      title: "내 Mac에 남는 것과 승인 후에만 나가는 것.",
    },
    developers: {
      kicker: "개발자 · 코딩 에이전트 연동",
      title: "하나의 로컬 CLI, 선택적 호스트 규약, 에이전트 전용 문서.",
      tabs: [
        {
          id: "sample",
          label: "샘플 바로 실행 (권한 불필요)",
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
          label: "호스트 앱 어댑터",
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
      kicker: "성능 실측과 검증 경계",
      title: "Apple M1 Max 실측치.",
      tableHead: ["항목", "결과", "조건"],
      rows: [
        ["앱, CLI, 도우미, 아이콘 합계", `${MEASURED.bundleMB} MB`, `${MEASURED.version} · 임시 서명`],
        ["2560×1440 1분 10 fps + 48 kHz 합성음", `${MEASURED.movieMB.toFixed(2)} MB`, "글자 스크롤 실험에서 누락 0건"],
        ["1분 합성 영상 속 200 ms 팝업", "20 / 20", "방해 요소 포함 1.49초 분석"],
        ["CLI 상태 조회 / 호스트 이벤트 동기화", latency, `${MEASURED.version} · 각 50회 중앙값`],
        ["검증된 페이지 재사용 (reused: true)", "42 ms vs 1,384 ms", "60초 페이지 33배 단축"],
      ],
      boundaries: [
        "<strong>Lean 4:</strong> 단조 경과 시간, 화면 내 드래그 크롭, 중첩 발췌 동치, 메모 전량 보존, 호스트 상태 머신.",
        "<strong>TLA+</strong>로 녹화 순서(48,826개 상태), 재생(4,236개), 발췌 중 원본 변경(61개)을 확인했습니다.",
        "<strong>형식 증명 밖 경계:</strong> OS 권한, 하드웨어 코덱, 한글 IME, 전원 차단 — 합성 시험과 실제 Mac에서 별도 확인.",
      ],
    },
    footer: {
      note: "MIT · macOS 15+ · 로컬 우선 화면·음성 피드백.",
    },
  },
};
