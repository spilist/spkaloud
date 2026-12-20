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
      journey: "How it works",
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
      title: "Record a bug while explaining it. Your agent finds the moment and proves the fix visually.",
      sub: "Skip multi-screenshot bug reports. Capture once on Mac — everything stays local, nothing is uploaded.",
      installCta: "Install on Mac",
      docsCta: "Documentation",
      meta: [
        "macOS 15+",
        "MIT · Free",
        "1.66 MB · Local-only",
      ],
      story: {
        step1Tag: "1 · Record & speak",
        step1Title: "Show the bug once while narrating",
        step1Quote: "“I closed the preview on slide 18. Why am I back on slide 1?”",
        events: [
          { ms: 29, label: "0.0s", caption: "Slide 18 preview opens" },
          { ms: 1958, label: "1.96s", caption: "Click Close (×)" },
          { ms: 2121, label: "2.12s", caption: "Jumps back to slide 1" },
        ],
        step2Tag: "2 · Paste to your agent",
        step2Title: "Paste one line into your coding agent",
        agentUserLabel: "You paste",
        agentUserPrompt: "Review this recording where closing slide 18 jumps back to slide 1: ~/Movies/spkaloud/2026-12-17…",
        agentReplyLabel: "Agent finds & fixes",
        agentCmd: "spka around latest 1958",
        agentReply: "Confirmed: after closing at 1.96s, the editor resets to slide 01/24 at 2.30s. Fixed the close handler to preserve slide 18.",
        step3Tag: "3 · Verify before & after",
        step3Title: "Compare the exact moment after the fix",
        beforeLabel: "Before · right after closing",
        beforeBadge: "01 / 24 · Bug",
        afterLabel: "After · right after closing",
        afterBadge: "18 / 24 · Fixed",
        openCompare: "Open visual Before / After report ↗",
      },
    },
    install: {
      kicker: "Install",
      title: "Up and running in one minute on macOS 15+.",
      note: "Requires Apple Command Line Tools (macOS 15.2+ SDK). Skip brew trust on older Homebrew versions. Recordings stay in ~/Movies/spkaloud.",
      label: "Homebrew install",
    },
    journey: {
      kicker: "How it works",
      title: "Three steps from noticing a bug to verifying the fix.",
      chapters: [
        {
          id: "capture",
          num: "01 · Capture & Point",
          title: "Pick only what you want to share, and rewind 5 seconds if the bug just happened.",
          summary: "Record a single window, app, display or dragged region — never silently widened. Press <kbd>⌃⌥A</kbd> while speaking to freeze the picture, step back up to 5 seconds, draw a box, and keep talking.",
          docHref: "/docs/recording/",
          docLabel: "Recording & marks →",
          modes: [
            {
              id: "scope",
              label: "Pick scope & record",
              video: "/media/guide-en.mp4",
              poster: "/media/guide-en.png",
              cmd: "spka start --pick window",
            },
            {
              id: "annotate",
              label: "Rewind 5s & mark",
              video: "/media/annotate-en.mp4",
              poster: "/media/annotate-en.png",
              cmd: "spka annotate \"$ID\"",
            },
          ],
          extraDetailsTitle: "macOS permission prompts",
          extraImage: "/media/permissions-en.png",
          extraImageAlt: "Screen required; microphone and Input Monitoring optional.",
        },
        {
          id: "review",
          num: "02 · Review & Share Narrowly",
          title: "Scan long recordings cheaply, and cut only the seconds that need to leave your Mac.",
          summary: "Scrub waveforms, note marks and actions in the native review window — or let your agent scan 1-minute sheets with audio. Export only a trimmed clip, silent video, or audio while keeping the original local.",
          docHref: "/docs/reviewing/",
          docLabel: "Interactive review docs →",
          modes: [
            {
              id: "timeline",
              label: "Review timeline & pages",
              video: "/media/review-en.mp4",
              poster: "/media/review-en.png",
              cmd: "spka review \"$ID\" --all --out pages",
            },
            {
              id: "share",
              label: "Trim & pick tracks",
              video: "/media/share-en.mp4",
              poster: "/media/share-en.png",
              cmd: "spka clip \"$ID\" 1550 2000 excerpt",
            },
          ],
        },
        {
          id: "verify",
          num: "03 · Verify Visually",
          title: "Repeat the same action after a fix and compare both screens side by side.",
          summary: "Even when the second recording has different timing (1.96 s vs 1.42 s), spkaloud aligns the same action and places the before/after outcome frames side by side in a self-contained local report.",
          docHref: "/docs/reviewing/#compare",
          docLabel: "Comparison docs →",
          liveDemoHref: "/demo/compare/comparison.html",
          liveDemoLabel: "Open live Before / After report ↗",
          modes: [
            {
              id: "compare",
              label: "Side-by-side report",
              video: "/media/verify-en.mp4",
              poster: "/media/verify-en.png",
              cmd: "spka compare \"$BEFORE\" \"$AFTER\" --event closePreview --out pair",
            },
          ],
        },
      ],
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
      journey: "사용 흐름",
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
      title: "버그를 말하면서 찍어 넘기세요. 에이전트가 원인을 찾고, 수정 결과까지 화면으로 확인합니다.",
      sub: "스크린샷 여러 장과 긴 설명 대신, Mac 화면과 목소리 한 번으로 끝내세요. 모든 녹화는 내 Mac에만 남습니다.",
      installCta: "Mac에 설치하기",
      docsCta: "문서 보기",
      meta: [
        "macOS 15+",
        "MIT · 무료",
        "1.66 MB · 클라우드 업로드 없음",
      ],
      story: {
        step1Tag: "1 · 말하며 녹화",
        step1Title: "문제가 나는 화면을 말하면서 한 번만 찍습니다",
        step1Quote: "“18장에서 미리보기를 닫았는데, 왜 1장으로 돌아가죠?”",
        events: [
          { ms: 29, label: "0.0초", caption: "18장 미리보기 열림" },
          { ms: 1958, label: "1.96초", caption: "닫기(×) 클릭" },
          { ms: 2121, label: "2.12초", caption: "1장으로 튕김 (버그)" },
        ],
        step2Tag: "2 · 에이전트에 붙여넣기",
        step2Title: "복사된 요청을 에이전트에 붙여넣습니다",
        agentUserLabel: "내가 붙여넣은 요청",
        agentUserPrompt: "이 녹화에서 18장 미리보기를 닫을 때 1장으로 돌아가는 문제를 확인해줘: ~/Movies/spkaloud/2026-12-17…",
        agentReplyLabel: "에이전트 분석 · 수정",
        agentCmd: "spka around latest 1958",
        agentReply: "1.96초 닫기 클릭 직후(2.30초) 슬라이드가 01/24로 초기화되는 원인을 확인해 닫기 핸들러를 수정했습니다.",
        step3Tag: "3 · 수정 전후 화면으로 확인",
        step3Title: "같은 동작 직후 화면을 나란히 대조합니다",
        beforeLabel: "수정 전 · 닫기 직후",
        beforeBadge: "01 / 24 · 버그",
        afterLabel: "수정 후 · 닫기 직후",
        afterBadge: "18 / 24 · 정상 유지",
        openCompare: "수정 전·후 비교 리포트 열어보기 ↗",
      },
    },
    install: {
      kicker: "설치",
      title: "Homebrew로 1분 만에 설치합니다.",
      note: "macOS 15 이상과 Apple 명령줄 도구(macOS 15.2+ SDK)가 필요합니다. 구버전 Homebrew에서는 brew trust 줄을 생략하세요. 녹화는 ~/Movies/spkaloud에만 저장됩니다.",
      label: "Homebrew 설치",
    },
    journey: {
      kicker: "사용 흐름",
      title: "버그 발견부터 수정 확인까지 세 단계.",
      chapters: [
        {
          id: "capture",
          num: "01 · 찍고 가리키기",
          title: "고른 창만 녹화하고, 방금 지나간 문제도 5초 되돌려 표시합니다.",
          summary: "원하는 창·앱·화면·드래그 영역만 찍고 절대 몰래 넓히지 않습니다. 말하는 도중 <kbd>⌃⌥A</kbd>를 누르면 마이크는 유지한 채 화면만 멈추고 최대 5초 전 장면까지 되돌려 네모로 표시할 수 있습니다.",
          docHref: "/ko/docs/recording/",
          docLabel: "녹화와 메모 문서 →",
          modes: [
            {
              id: "scope",
              label: "범위 선택 · 녹화",
              video: "/media/guide-ko.mp4",
              poster: "/media/guide-ko.png",
              cmd: "spka start --pick window",
            },
            {
              id: "annotate",
              label: "5초 되돌려 메모",
              video: "/media/annotate-ko.mp4",
              poster: "/media/annotate-ko.png",
              cmd: "spka annotate \"$ID\"",
            },
          ],
          extraDetailsTitle: "macOS 권한 안내 보기",
          extraImage: "/media/permissions-ko.png",
          extraImageAlt: "화면 필수, 마이크와 입력 모니터링 선택 권한 안내.",
        },
        {
          id: "review",
          num: "02 · 훑어보고 필요한 구간만 공유",
          title: "긴 녹화도 타임라인으로 빠르게 찾고, 필요한 구간만 잘라 건넵니다.",
          summary: "네이티브 검토 창에서 음성 파형·메모·조작을 바로 훑거나, 에이전트가 1분 단위 화면판과 음성으로 빠짐없이 검토합니다. 원본은 Mac에 남기고 필요한 구간·트랙(영상+소리, 무음, 음성만)만 발췌합니다.",
          docHref: "/ko/docs/reviewing/",
          docLabel: "인터랙티브 검토 문서 →",
          modes: [
            {
              id: "timeline",
              label: "타임라인 · 페이지 검토",
              video: "/media/review-ko.mp4",
              poster: "/media/review-ko.png",
              cmd: "spka review \"$ID\" --all --out pages",
            },
            {
              id: "share",
              label: "필요한 구간만 발췌",
              video: "/media/share-ko.mp4",
              poster: "/media/share-ko.png",
              cmd: "spka clip \"$ID\" 1550 2000 excerpt",
            },
          ],
        },
        {
          id: "verify",
          num: "03 · 수정 전후 화면으로 검증",
          title: "고친 뒤 같은 동작을 다시 찍어 두 화면을 나란히 비교합니다.",
          summary: "수정 전(1.96초)과 수정 후(1.42초)의 타이밍이 달라도 같은 동작 시점을 자동으로 맞춰, 동작 순간과 직후 결과를 로컬 HTML 비교 리포트 한 장에 나란히 띄워 줍니다.",
          docHref: "/ko/docs/reviewing/#compare",
          docLabel: "비교 기능 문서 →",
          liveDemoHref: "/demo/compare/comparison.html",
          liveDemoLabel: "실제 수정 전·후 비교 리포트 ↗",
          modes: [
            {
              id: "compare",
              label: "나란히 비교 리포트",
              video: "/media/verify-ko.mp4",
              poster: "/media/verify-ko.png",
              cmd: "spka compare \"$BEFORE\" \"$AFTER\" --event closePreview --out pair",
            },
          ],
        },
      ],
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
