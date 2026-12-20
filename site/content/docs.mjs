export const DOC_GROUPS = {
  en: [
    { id: "start", label: "Getting Started" },
    { id: "workflow", label: "Workflow & CLI" },
    { id: "integration", label: "Hosts & Agents" },
    { id: "engineering", label: "Architecture & Proof" },
  ],
  ko: [
    { id: "start", label: "시작하기" },
    { id: "workflow", label: "워크플로 & CLI" },
    { id: "integration", label: "호스트 & 에이전트" },
    { id: "engineering", label: "설계 & 검증" },
  ],
};

function stripH1(md) {
  return md.replace(/^#\s+[^\n]+\n+/, "").trim();
}

export function getDocs({ version, repoDocs, cliDoc }) {
  const capabilitiesList = (cliDoc.capabilities || []).map((c) => `\`${c}\``).join(", ");
  const spkaHelp = (cliDoc.help || "").trim();
  const reviewHelp = (cliDoc.reviewHelp || "").trim();

  return [
    {
      slug: "index",
      group: "start",
      keywords: "overview quickstart llms.txt markdown agent start",
      en: {
        title: "spkaloud Documentation",
        summary: "Local screen and voice recording for macOS 15+, built so a human or coding agent can find the exact moment and verify a fix without asking twice.",
        markdown: `> **For coding agents:** Fetch \`https://spkaloud.stdy.blog/llms.txt\` for the curated map, \`https://spkaloud.stdy.blog/llms-full.txt\` for single-shot context, \`https://spkaloud.stdy.blog/docs/cli.json\` for structured CLI help and capabilities, \`https://spkaloud.stdy.blog/SKILL.md\` for the portable skill, or send \`Accept: text/markdown\` to any \`/docs/*\` URL.

${stripH1(repoDocs.goal)}

## Quick map by task

| Goal | Read next | Direct Markdown |
|---|---|---|
| Install via Homebrew or source, manage macOS permissions | [Install & Permissions](/docs/install/) | \`/docs/install.md\` |
| Record a window/region, freeze & annotate frames, use the review window | [Recording & Annotations](/docs/recording/) | \`/docs/recording.md\` |
| Look up every \`spka\` command, flags, and live \`--help\` output | [CLI Reference](/docs/cli/) | \`/docs/cli.md\` |
| Review long recordings page by page and compare before/after fixes | [Review Workflow](/docs/reviewing/) | \`/docs/reviewing.md\` |
| Emit host events, pin builds, bind capture to stdin EOF | [Host Contract](/docs/host-events/) | \`/docs/host-events.md\` |
| Give a coding agent the portable spkaloud skill | [Portable Agent Skill](/docs/agent-skill/) | \`/SKILL.md\` |
| Inspect ownership, Lean 4 proofs, TLA+ models, and measurements | [Architecture](/docs/architecture/) · [Measurements](/docs/measurements/) | \`/docs/architecture.md\` |

## Five-minute check without capture permissions

\`\`\`sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
export SPKA_HOME="$PWD/docs/sample"
spka inspect latest
spka moments latest
spka around latest 1958
spka review latest --all --out pages
spka clip latest 1550 2000 cut
spka compare latest ./cut --out pair
open pair/comparison.html
\`\`\`

## Operating principles

${stripH1(repoDocs.principles)}`,
      },
      ko: {
        title: "spkaloud 문서",
        summary: "macOS 15+용 로컬 화면·음성 피드백 녹화 도구. 사람과 코딩 에이전트가 정확한 문제 시점을 찾고 수정 결과를 한 번에 검증할 수 있도록 설계했습니다.",
        markdown: `> **코딩 에이전트 안내:** 전체 문서 지도는 \`https://spkaloud.stdy.blog/ko/llms.txt\`(영문 \`/llms.txt\`), 통합 문맥은 \`/ko/llms-full.txt\`, 기계 판독용 CLI 스펙은 \`/docs/cli.json\`, 휴대용 스킬은 \`/SKILL.md\`를 읽으세요. 모든 \`/ko/docs/*\` 및 \`/docs/*\` URL은 \`Accept: text/markdown\` 헤더를 지원합니다.

## spkaloud 소개

spkaloud (${version})는 macOS 15+ 메뉴 막대 앱, Rust CLI(\`spka\`), macOS 미디어 도우미를 1.66 MB 단일 번들에 담은 MIT 오픈소스 도구입니다.

- **계정, 클라우드 업로드, 상주 데몬 없음.** 모든 녹화는 \`~/Movies/spkaloud\`(또는 \`SPKA_HOME\`)에만 저장됩니다.
- **하나의 로컬 명령 인터페이스.** 메뉴 막대 앱, 터미널, 선택적 외부 호스트 앱, 코딩 에이전트가 모두 같은 \`spka\` 명령을 사용합니다.
- **추측 대신 증거.** 영상, 마이크 음성, 직접 표시한 메모, 선택적 조작 기록, 외부 앱 이벤트가 밀리초 단위 하나의 타임라인을 공유합니다.

## 목적별 문서 지도

| 하려는 일 | 문서 | 마크다운 직접 주소 |
|---|---|---|
| Homebrew·소스 설치, macOS 권한 설정, 로컬 서명 | [설치와 권한](/ko/docs/install/) | \`/ko/docs/install.md\` |
| 녹화 범위 선택, 장면 멈춤·메모, 네이티브 검토 창 | [녹화와 메모](/ko/docs/recording/) | \`/ko/docs/recording.md\` |
| 모든 \`spka\` 명령, 실제 \`--help\`, 지원 capabilities | [CLI 레퍼런스](/ko/docs/cli/) | \`/ko/docs/cli.md\` |
| 긴 녹화 한 번에 검토하기, 수정 전후 나란히 비교 | [검토 워크플로](/ko/docs/reviewing/) | \`/ko/docs/reviewing.md\` |
| 호스트 앱 이벤트 연동, 빌드 고정, stdin EOF 종료 | [호스트 연동 규약](/ko/docs/host-events/) | \`/ko/docs/host-events.md\` |
| 코딩 에이전트에 휴대용 스킬 설치하기 | [에이전트 스킬](/ko/docs/agent-skill/) | \`/SKILL.md\` |
| 아키텍처, Lean 4·TLA+ 증명 범위, Apple Silicon 실측치 | [아키텍처와 증명](/ko/docs/architecture/) · [성능과 검증](/ko/docs/measurements/) | \`/ko/docs/architecture.md\` |

## 화면 권한 없이 5분 체험하기

\`\`\`sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
export SPKA_HOME="$PWD/docs/sample"
spka inspect latest
spka moments latest
spka around latest 1958
spka review latest --all --out pages
spka clip latest 1550 2000 cut
spka compare latest ./cut --out pair
open pair/comparison.html
\`\`\``,
      },
    },
    {
      slug: "install",
      group: "start",
      keywords: "homebrew brew install build source permissions codesign signing macos",
      en: {
        title: "Install, Permissions & Local Builds",
        summary: "Install spkaloud via Homebrew or from source on macOS 15+, understand required vs. optional permissions, and manage local signing.",
        markdown: `> **Requirements:** macOS 15+ and Apple Command Line Tools (macOS 15.2+ SDK). No Apple Developer account required.

## Install with Homebrew (recommended)

Homebrew builds the stable ${version} release directly on your Mac from [Formula/spkaloud.rb](https://github.com/spilist/spkaloud/blob/main/Formula/spkaloud.rb). Review the formula before trusting it. Skip \`brew trust\` on older Homebrew versions that lack it.

\`\`\`sh
brew tap spilist/spkaloud https://github.com/spilist/spkaloud.git
brew trust --formula spilist/spkaloud/spkaloud
brew install spilist/spkaloud/spkaloud
spka --version
spka menu
\`\`\`

- Look for the speech bubble icon in the macOS menu bar.
- **Upgrade:** Quit spkaloud first, then run \`brew update && brew upgrade spilist/spkaloud/spkaloud\`.
- **Uninstall:** \`brew uninstall spilist/spkaloud/spkaloud\`. Existing recordings stay in \`~/Movies/spkaloud\`.

## Build from source without Homebrew

Requires Rust 1.89+, Git, Make, and Apple Command Line Tools (\`xcode-select --install\`). Lean, Java, and FFmpeg are unnecessary at runtime.

\`\`\`sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
make install
"$HOME/.local/bin/spka" menu
\`\`\`

Installs to \`~/Applications/spkaloud.app\` and symlinks \`~/.local/bin/spka\`. Quit before \`git pull --ff-only && make install\`.

## First-run macOS permissions

| Permission | Required? | What it enables |
|---|---|---|
| **Screen Recording** | Required | Capture the selected window, app, display or region via ScreenCaptureKit. |
| **Microphone** | Optional | Record mono AAC narration alongside video. System audio is excluded. |
| **Input Monitoring** | Optional (macOS 15.2+) | Log clicks/scroll and, for app/window scopes, selected edit commands and typing activity. Never logs typed characters, raw keys or clipboard contents. |

Development (\`com.spilist.spkaloud.dev\`) and installed (\`com.spilist.spkaloud\`) copies have separate Input Monitoring permissions. Use **Interactions → Request Access for This App…** or **Show This App in Finder** from the menu.

## Local signing & development builds

- \`make run DEBUG=1\` launches \`target/local/spkaloud Dev.app\` with aggregate diagnostics enabled (**Dev · Debug** under Quit).
- \`make app\`, \`make run\`, and \`make install\` auto-select a sole valid **Apple Development** identity when available, otherwise default to ad hoc signing. Set \`SIGN_IDENTITY\` to disambiguate or to \`-\` for ad hoc.
- Local upgrades verify designated requirements in both directions before replacing an existing app.
- \`make hardened SIGN_IDENTITY=-\` rehearses hardened runtime packaging in \`target/hardened\`; \`make distribution SIGN_IDENTITY=FINGERPRINT\` requires a valid Developer ID Application certificate.`,
      },
      ko: {
        title: "설치, 권한 및 로컬 빌드",
        summary: "macOS 15+에서 Homebrew 또는 소스로 spkaloud를 설치하고, 필수·선택 권한과 로컬 서명 규칙을 확인합니다.",
        markdown: `> **요구 사항:** macOS 15 이상, Apple 명령줄 도구(macOS 15.2+ SDK). Apple Developer 가입은 필요 없습니다.

## Homebrew로 설치 (권장)

Homebrew가 [Formula/spkaloud.rb](https://github.com/spilist/spkaloud/blob/main/Formula/spkaloud.rb)로 안정판 ${version}을 이 Mac에서 직접 빌드합니다. 포뮬러를 먼저 검토하고 신뢰하세요. \`brew trust\`가 없는 구버전에서는 해당 줄을 생략합니다.

\`\`\`sh
brew tap spilist/spkaloud https://github.com/spilist/spkaloud.git
brew trust --formula spilist/spkaloud/spkaloud
brew install spilist/spkaloud/spkaloud
spka --version
spka menu
\`\`\`

- 메뉴 막대에서 말풍선 아이콘을 찾으세요.
- **업그레이드:** 실행 중인 앱을 먼저 종료한 뒤 \`brew update && brew upgrade spilist/spkaloud/spkaloud\`를 실행합니다.
- **삭제:** \`brew uninstall spilist/spkaloud/spkaloud\`. 녹화는 \`~/Movies/spkaloud\`에 남습니다.

## Homebrew 없이 직접 빌드

Rust 1.89+, Git, Make, Apple 명령줄 도구(\`xcode-select --install\`)가 필요합니다. 실행 시 Lean, Java, FFmpeg는 필요 없습니다.

\`\`\`sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
make install
"$HOME/.local/bin/spka" menu
\`\`\`

앱은 \`~/Applications/spkaloud.app\`에 설치되고 CLI 링크는 \`~/.local/bin/spka\`에 생성됩니다. 업데이트 전 앱을 종료하고 \`git pull --ff-only && make install\`을 실행하세요.

## macOS 권한 경계

| 권한 | 필수 여부 | 용도 |
|---|---|---|
| **화면 녹화** | 필수 | 선택한 윈도우, 앱, 화면 또는 영역을 ScreenCaptureKit으로 녹화합니다. |
| **마이크** | 선택 | 화면과 함께 모노 AAC 목소리를 녹음합니다. 시스템 오디오는 항상 제외됩니다. |
| **입력 모니터링** | 선택 (macOS 15.2+) | 클릭·스크롤과 앱·윈도우 범위의 일부 편집 명령 및 타이핑 여부를 기록합니다. 입력한 글자·원시 키·클립보드 내용은 절대 저장하지 않습니다. |

개발판(\`com.spilist.spkaloud.dev\`)과 설치판(\`com.spilist.spkaloud\`)의 입력 모니터링 권한은 별개입니다. 메뉴의 **조작 기록 → 이 앱에 권한 요청…** 또는 **Finder에서 이 앱 보기**를 사용하세요.

## 로컬 서명과 개발 빌드

- \`make run DEBUG=1\`은 개발용 번들(\`target/local/spkaloud Dev.app\`)을 진단 모드로 실행합니다(메뉴 종료 아래 **Dev · Debug**).
- \`make app\`, \`make run\`, \`make install\`은 유효한 **Apple Development** 인증서가 하나면 자동 선택하고 없으면 임시 서명(\`-\`)을 사용합니다.
- 교체 전 양방향 지정 요구사항(designated requirement)을 검증하므로 임시 서명본이 인증서 서명 설치판을 덮어쓰지 않습니다.
- \`make hardened SIGN_IDENTITY=-\`와 \`make distribution SIGN_IDENTITY=FINGERPRINT\`는 강화된 런타임 리허설과 Developer ID 패키징을 분리합니다.`,
      },
    },
    {
      slug: "recording",
      group: "workflow",
      keywords: "record scopes window app display region annotate shortcut review window timeline",
      en: {
        title: "Recording, Annotations & Review Window",
        summary: "How capture scopes work, how to freeze and annotate an earlier frame while talking, and how to scrub or trim in the native review window.",
        markdown: `## Capture scopes

spkaloud never silently widens your capture target or switches to following the foreground app.

| Scope | What enters the movie | Notes |
|---|---|---|
| **Window…** (\`--pick window\`) | One specific window ID | Reopening the window can assign a new ID. |
| **Application…** (\`--pick app\`) | Multiple windows of one app on the chosen display | Useful when dialogs or popovers open alongside the main window. |
| **Entire Screen…** (\`--pick display\`) | Full chosen display | Can show other apps and notifications. |
| **Selected Portion…** (\`--pick region\`) | Dragged rectangle on one display | Drag first, press <kbd>Esc</kbd> to cancel. Bounds are rechecked after permission prompts. |

Wait for the **red timer** in the menu bar before speaking. Press <kbd>⌃⌥S</kbd> or choose **Stop Recording** to end.

## Explicit frame annotations (<kbd>⌃⌥A</kbd>) {#annotations}

1. **Freeze without losing audio:** Press <kbd>⌃⌥A</kbd> (or choose **Annotate Frame…**). The recorded picture holds still while your microphone keeps recording.
2. **Step back up to 5 seconds:** Press <kbd>←</kbd> / <kbd>→</kbd> before drawing to pick an earlier preview from the volatile ring buffer (up to 10 snapshots within 5 seconds).
3. **Draw and submit:** Drag a rectangle, optionally type a note (up to 4,096 UTF-8 bytes), and press <kbd>Return</kbd>. <kbd>Esc</kbd> cancels.
4. **Synced confirmation:** A brief checkmark replaces the menu bar icon only after the note reaches the synced \`events.jsonl\`.
5. **Hidden menu bar indicator:** Window and verified separate-app captures can display a click-through floating badge when the menu bar is hidden; display and region scopes never opt in.

## Native Review Window

Open **Review Recording…**, pick from **Recent Recordings** (hold <kbd>⌥</kbd> to copy its original review request directly), or run \`spka open "$ID" 0:01.958\`.

- Hover to preview, pinch to zoom, scroll sideways to pan, click **Select All** to reset.
- <kbd>Space</kbd> loops selection, <kbd>←</kbd>/<kbd>→</kbd> step 0.1 s, <kbd>I</kbd>/<kbd>O</kbd> set bounds. Click orange squares or open **Notes** to jump to any mark, and use the 5-second rewind button for lead-in.
- Export **Video + Sound**, **Silent Video**, **Audio Only**, or **Movie + Events**, then choose **Save & Copy Request…**.`,
      },
      ko: {
        title: "녹화 범위, 장면 메모 및 검토 창",
        summary: "녹화 대상 범위 규칙, 말하는 도중 최대 5초 전 장면에 메모 남기기, 네이티브 검토 창의 타임라인과 구간 선택 사용법을 설명합니다.",
        markdown: `## 녹화 대상 범위

spkaloud는 선택한 대상을 몰래 넓히거나 활성 앱을 따라 전환하지 않습니다.

| 범위 | 영상에 담기는 내용 | 참고 |
|---|---|---|
| **윈도우…** (\`--pick window\`) | 특정 윈도우 ID 하나 | 창을 닫았다 다시 열면 새 ID가 부여될 수 있습니다. |
| **앱…** (\`--pick app\`) | 선택한 화면에서 해당 앱의 여러 창 | 보조 팝업·대화상자를 함께 보여줄 때 적합합니다. |
| **전체 화면…** (\`--pick display\`) | 선택한 디스플레이 전체 | 다른 앱과 알림이 함께 찍힐 수 있습니다. |
| **선택 영역…** (\`--pick region\`) | 한 화면에서 드래그한 사각형 | 먼저 드래그하고 <kbd>Esc</kbd>로 취소합니다. 권한 창 뒤 영역을 재검증합니다. |

메뉴 막대의 **빨간 타이머**가 녹화 시작 신호입니다. <kbd>⌃⌥S</kbd> 또는 **녹화 중지** 메뉴로 종료합니다.

## 이 장면에 메모 (<kbd>⌃⌥A</kbd>) {#annotations}

1. **화면만 멈추고 마이크는 계속 녹음:** 녹화 중 <kbd>⌃⌥A</kbd> 또는 **이 장면에 메모…**를 선택하세요.
2. **최대 5초 전으로 되돌리기:** 그리기 전에 <kbd>←</kbd> / <kbd>→</kbd>로 직전 5초 이내의 이전 미리보기 장면(최대 10개)을 고릅니다.
3. **영역 표시와 저장:** 문제 부분에 네모를 그리고 필요하면 짧은 메모(최대 4,096 UTF-8 바이트) 후 <kbd>Return</kbd>을 누릅니다. <kbd>Esc</kbd>는 취소입니다.
4. **디스크 저장 확인:** 메모가 \`events.jsonl\`에 동기화된 뒤에만 메뉴 막대에 잠깐 체크 표시가 뜹니다.
5. **메뉴 막대 숨김 표시창:** 윈도우 하나 또는 다른 앱 녹화에서만 클릭 통과 작은 표시창을 띄우며, 전체 화면·선택 영역에서는 메뉴 막대에만 표시합니다.

## 네이티브 검토 창

**녹화 검토…**, **최근 녹화**(<kbd>⌥</kbd> 클릭 시 원본 검토 요청 바로 복사), 또는 \`spka open "$ID" 0:01.958\`로 엽니다.

- 타임라인 호버 미리보기, 두 손가락 확대, 좌우 스크롤, **전체 선택**으로 초기화.
- <kbd>Space</kbd> 구간 반복, <kbd>←</kbd>/<kbd>→</kbd> 0.1초 이동, <kbd>I</kbd>·<kbd>O</kbd> 구간 지정. 주황색 네모·**메모** 목록·5초 되감기 버튼으로 표시 시점을 확인합니다.
- **영상과 소리**, **무음 영상**, **소리만**, **영상과 조작 기록** 중 고른 뒤 **저장 및 검토 요청 복사…**를 사용하세요.`,
      },
    },
    {
      slug: "cli",
      group: "workflow",
      keywords: "cli commands spka start stop status inspect review around moments compare clip silent audio frame recover crop flac json",
      en: {
        title: "CLI Reference",
        summary: "Generated directly from spka --help, spka review --help and spka --version --json — zero drift from the shipped binary.",
        markdown: `> **Machine-readable JSON:** Fetch \`https://spkaloud.stdy.blog/docs/cli.json\` for structured \`version\`, \`capabilities\`, \`help\`, \`reviewHelp\`, and live sample outputs.
> **Capabilities in ${version}:** ${capabilitiesList}

## \`spka --help\` (verbatim from binary)

\`\`\`text
${spkaHelp}
\`\`\`

## \`spka review --help\` (verbatim from binary)

\`\`\`text
${reviewHelp}
\`\`\`

## Export & disclosure boundaries {#export}

- \`spka clip INPUT START END NEW_FOLDER\` writes a new folder with MP4 + rebased \`events.jsonl\` (starting at \`0 ms\`, transport session ID removed). Passing the folder as \`INPUT\` includes events; passing only \`recording.mp4\` excludes adjacent logs.
- \`spka video\` exports movie + audio without events.
- \`spka silent\` exports video only (no sound, no events).
- \`spka audio\` exports mono PCM WAV at source sample rate.
- \`spka frame\` refuses to overwrite an existing file.
- \`spka recover ID NEW_FILE.mp4\` exports a readable prefix from an interrupted session without promoting the source.`,
      },
      ko: {
        title: "CLI 레퍼런스",
        summary: "실제 빌드된 spka 바이너리의 --help, review --help, --version --json에서 직접 생성한 CLI 레퍼런스입니다.",
        markdown: `> **기계 판독용 JSON:** \`https://spkaloud.stdy.blog/docs/cli.json\`에서 \`version\`, \`capabilities\`, \`help\`, \`reviewHelp\`, 샘플 실출력 JSON을 바로 받을 수 있습니다.
> **${version} 지원 capabilities:** ${capabilitiesList}

## \`spka --help\` (바이너리 출력 원문)

\`\`\`text
${spkaHelp}
\`\`\`

## \`spka review --help\` (바이너리 출력 원문)

\`\`\`text
${reviewHelp}
\`\`\`

## 내보내기 및 공개 경계 {#export}

- \`spka clip INPUT START END NEW_FOLDER\`: 영상 + \`0 ms\` 기준 재정렬된 \`events.jsonl\`(전송 세션 ID 제거)을 새 폴더에 저장합니다. 폴더를 \`INPUT\`으로 넘기면 이벤트를 읽고, \`recording.mp4\`만 넘기면 인접 로그를 읽지 않습니다.
- \`spka video\`: 이벤트 없이 영상과 소리만 추출합니다.
- \`spka silent\`: 소리와 이벤트를 모두 제외한 무음 MP4를 추출합니다.
- \`spka audio\`: 원래 샘플링 주파수의 모노 PCM WAV를 추출합니다.
- \`spka frame\`: 기존 파일 덮어쓰기를 거부합니다.
- \`spka recover ID NEW_FILE.mp4\`: 중단된 회차의 재생 가능한 앞부분만 원본 승격 없이 새 파일로 복구합니다.`,
      },
    },
    {
      slug: "reviewing",
      group: "workflow",
      keywords: "review workflow batch all flac userNotes hostReport around compare comparison.html",
      en: {
        title: "Review Workflow & Comparing Fixes",
        summary: "Canonical review and comparison workflow synced directly from docs/Reviewing.md.",
        markdown: `> **Canonical source:** Synced verbatim from \`docs/Reviewing.md\`. [Open live Before/After comparison.html ↗](/demo/compare/comparison.html)

${stripH1(repoDocs.reviewing)}

## Comparing before and after a fix {#compare}

\`\`\`sh
spka compare "$BEFORE" "$AFTER" --event closePreview --out pair
# Or with explicit timestamps:
spka compare "$BEFORE" "$AFTER" 0:01.958 0:01.420 --out pair
\`\`\`

\`pair/comparison.html\` places the aligned action frame (\`Selected time\`) and the settled post-action frame (\`After action\`) side by side, together with excerpt windows, audio controls, marked regions, and links to \`evidence.json\`. [Inspect the live generated comparison.html ↗](/demo/compare/comparison.html)`,
      },
      ko: {
        title: "검토 워크플로와 수정 전후 비교",
        summary: "긴 녹화를 빠짐없이 검토하고, 정적 화면의 음성을 확인하며, 중단 후 이어서 처리하고, comparison.html로 수정 결과를 검증하는 절차입니다.",
        markdown: `> **영문 정본:** \`docs/Reviewing.md\` (\`/docs/reviewing.md\`) · [실제 수정 전/후 comparison.html 보기 ↗](/demo/compare/comparison.html)

## 1. 입력 고정과 커버리지 확인

사용자가 지정한 ID, 폴더, 영상 경로로 \`spka inspect "$INPUT"\`을 실행합니다. 최근 녹화가 요청된 경우에만 \`latest\`를 한 번 해석해 \`id\`를 고정하세요. 결론 전에 \`coverage\`를 확인합니다(\`audio: false\`는 트랙 없음, \`actions: null\`은 미측정, \`log: "damaged"\`는 손상 보고).

## 2. 한 번에 전체 검토 (\`--all\`)

\`\`\`sh
spka review "$ID" --all --out pages
\`\`\`

- 1분 단위 페이지(\`pageMs\`)와 앞뒤 최대 2초 문맥(\`contextMs\`)으로 나뉘며 오디오 0초는 \`contextMs[0]\`에 맞춥니다.
- 기본은 최대 16 kHz 모노 WAV이며, 수신 클라이언트가 FLAC을 지원하면 \`--out DIR\` 바로 앞에 \`--flac\`을 붙입니다(문맥 포함 4,608 ms 미만은 항상 WAV — 반환된 \`audio\` 경로를 따르세요).
- \`audioWithoutIndexedChangeMs\`로 정적 화면의 음성을 확인하고, \`captureGapsMs\`·\`paddedMs\`로 누락 구간을 구분합니다.
- \`userNotes\`와 마지막 줄 \`hostReport\`는 비공개 표준 출력에만 나오며 \`page.json\`에는 저장하지 않습니다.
- 중단 시 마지막 \`page.json\`의 \`rangeMs\`, \`nextAtMs\`, \`source.id\`로 \`--at\` 재개하며 검증된 페이지는 \`reused: true\`로 재사용됩니다.

## 3. 정밀 확인 (\`around\`, \`frame\`, \`audio\`)

\`\`\`sh
spka around "$ID" 0:01.958 --out incident
spka frame "$ID" 0:02.000 after.png
spka audio "$ID" 0:00 0:05 voice.wav
\`\`\`

메모 시각을 지정하면 표시 직전 최대 5초부터 \`untilMs + 1.5초\`까지 확장하고, 표시 영역(\`region-1.png\`, …)을 저장 순서대로 추출합니다.

## 4. 수정 전후 나란히 비교 (\`compare\`) {#compare}

\`\`\`sh
spka compare "$BEFORE" "$AFTER" --event closePreview --out pair
# 또는 두 시각을 직접 지정:
spka compare "$BEFORE" "$AFTER" 0:01.958 0:01.420 --out pair
\`\`\`

\`pair/comparison.html\`은 정렬된 동작 프레임(\`Selected time\`)과 직후 결과 프레임(\`After action\`), 발췌 구간, 오디오 컨트롤, 메모 영역(\`Marked regions\`), 기타 표본 프레임, \`evidence.json\` 링크를 나란히 보여줍니다. 메모 원문과 절대 경로는 HTML에 넣지 않습니다.`,
      },
    },
    {
      slug: "host-events",
      group: "integration",
      keywords: "host adapter event pinning stdin eof annotation outcomes requests rust swift",
      en: {
        title: "Optional Host Contract",
        summary: "Canonical contract compiled directly from docs/HostEvents.md into spka event --help.",
        markdown: `> **Canonical source:** Compiled verbatim from \`docs/HostEvents.md\` into \`spka event --help\`.

${stripH1(repoDocs.hostEvents)}`,
      },
      ko: {
        title: "외부 호스트 앱 연동 규약",
        summary: "호스트 앱이 빌드 고정, stdin EOF 녹화 수명 연동, 불투명 이벤트 기록, 메모 결과 추적, 요청 상태 검증을 구현하는 규약입니다.",
        markdown: `> **영문 정본:** \`spka event --help\` 또는 \`/docs/host-events.md\`

## 1. 설치와 빌드 고정 (\`spka --version --json\`)

연결 시점에 사용자가 선택한 실행 파일로 \`spka --version --json\`을 실행해 \`executable\`, \`home\`, CLI+도우미 SHA-256 지문인 \`build\`, 그리고 필요한 \`capabilities\`(${capabilitiesList})를 확인합니다. 녹화 종료 후에는 \`spka inspect SESSION_ID\`의 \`reviewCommand\` 배열을 로컬 검토자에게 넘기세요.

## 2. 호스트 수명 연동 (\`--stop-on-stdin-eof\`)

\`stop-on-stdin-eof\` 기능을 확인한 뒤 전용 stdin 파이프를 열어 \`spka start --window ID --stop-on-stdin-eof\`를 실행합니다. 정상 종료는 \`spka stop SESSION_ID\`로 마치고, 호스트가 예기치 않게 종료되어 파이프가 닫히면 준비 전에는 취소, 준비 후에는 정상 종료와 동일하게 녹화를 마무리합니다.

## 3. 불투명 이벤트 기록

\`\`\`json
["event", "SESSION_ID", "change.applied", "{\\"request\\":\\"r7\\",\\"item\\":\\"i3\\",\\"revision\\":\\"v2\\"}"]
\`\`\`

허용 목록의 짧은 불투명 ID만 인자 배열로 전달하세요(경로·제목·입력 내용·토큰·개인정보 제외). 16 KiB 이내 요청이 디스크에 동기화된 뒤 응답합니다. 응답이 유실돼도 자동 재전송하지 말고 회차가 바뀌면 연결을 끊으세요.

## 4. 메모 결과 추적 (\`annotation-outcomes\`)

\`spka annotate SESSION_ID\`가 \`request\` 번호를 반환하면, 장시간 실행 중인 \`spka start\` 스트림에서 \`saved\`(\`savedAnnotationMs\` 포함), \`cancelled\`, \`failed\`, \`interrupted\` 중 하나의 결과를 수신합니다.

## 5. 요청 상태 검증 (\`hostReport\`)

\`data.request\`와 \`data.revision\`을 1–64자 ASCII 영숫자/\`._-\`로 보내면 \`spka review ID --all\` 마지막 줄과 \`spka events ID --requests\`가 \`ambiguous\`, \`unverified\`, \`applied\`, \`confirmed\` 상태를 로그 순서대로 집계합니다. 실제 UI 변화는 반드시 프레임으로 확인하세요.`,
      },
    },
    {
      slug: "agent-skill",
      group: "integration",
      keywords: "skill SKILL.md agent claude codex cursor copilot llms.txt",
      en: {
        title: "Portable Agent Skill (SKILL.md)",
        summary: "Install the standalone spkaloud skill in any agent harness so it can review recordings, verify fixes, or implement a host adapter safely.",
        markdown: `> **Direct raw skill URL:** \`https://spkaloud.stdy.blog/SKILL.md\`

## Install in one command

spkaloud never modifies your agent directories automatically. Copy \`SKILL.md\` explicitly:

\`\`\`sh
mkdir -p ~/.agents/skills/spkaloud
curl -fsSL https://spkaloud.stdy.blog/SKILL.md -o ~/.agents/skills/spkaloud/SKILL.md
\`\`\`

## Machine-readable endpoints on spkaloud.stdy.blog

| Endpoint | Purpose |
|---|---|
| \`/llms.txt\` · \`/ko/llms.txt\` | Curated maps with agent guidance and absolute \`.md\` links |
| \`/llms-full.txt\` · \`/ko/llms-full.txt\` | Full documentation concatenated for single-shot context |
| \`/docs/cli.json\` | Structured \`version\`, \`capabilities\`, live \`--help\`, and sample JSON outputs |
| \`/SKILL.md\` | Raw \`skills/spkaloud/SKILL.md\` verbatim |
| \`Accept: text/markdown\` on any \`/docs/*\` URL | Edge content negotiation returning clean Markdown directly |

## Verbatim SKILL.md

\`\`\`markdown
${repoDocs.skill.trim()}
\`\`\``,
      },
      ko: {
        title: "휴대용 에이전트 스킬 (SKILL.md)",
        summary: "코딩 에이전트가 spkaloud 녹화를 안전하게 검토하고 호스트 어댑터를 구현하도록 SKILL.md를 설치합니다.",
        markdown: `> **원문 스킬 주소:** \`https://spkaloud.stdy.blog/SKILL.md\`

## 한 줄로 설치하기

spkaloud 앱은 에이전트 디렉터리를 자동으로 수정하지 않습니다. 사용하는 에이전트의 스킬 경로에 명시적으로 복사하세요.

\`\`\`sh
mkdir -p ~/.agents/skills/spkaloud
curl -fsSL https://spkaloud.stdy.blog/SKILL.md -o ~/.agents/skills/spkaloud/SKILL.md
\`\`\`

## spkaloud.stdy.blog의 에이전트 엔드포인트

| 주소 | 용도 |
|---|---|
| \`/llms.txt\` · \`/ko/llms.txt\` | 에이전트 지침과 절대 \`.md\` 주소가 담긴 문서 색인 |
| \`/llms-full.txt\` · \`/ko/llms-full.txt\` | 1회 컨텍스트 로드용 전체 문서 통합본 |
| \`/docs/cli.json\` | \`version\`, \`capabilities\`, 실제 \`--help\`, 샘플 실출력 JSON |
| \`/SKILL.md\` | 저장소의 \`skills/spkaloud/SKILL.md\` 원문 그대로 |
| 모든 \`/docs/*\`·\`/ko/docs/*\`에 \`Accept: text/markdown\` | Cloudflare 엣지에서 순수 마크다운 직접 반환 |

## SKILL.md 원문

\`\`\`markdown
${repoDocs.skill.trim()}
\`\`\``,
      },
    },
    {
      slug: "architecture",
      group: "engineering",
      keywords: "architecture rust swift lean tla+ proofs ownership design boundaries",
      en: {
        title: "Architecture & Ownership",
        summary: "Canonical ownership map and lifecycle design synced directly from docs/Architecture.md.",
        markdown: `> **Canonical source:** Synced verbatim from \`docs/Architecture.md\`.

${stripH1(repoDocs.architecture)}`,
      },
      ko: {
        title: "아키텍처와 책임 분리",
        summary: "Rust(명령·회차·보관), Swift(macOS 캡처·UI), Lean 4·TLA+ 검증 및 원자적 로컬 발행 구조입니다.",
        markdown: `> **영문 정본:** \`docs/Architecture.md\` (\`/docs/architecture.md\`)

## 프로세스 구조

녹화하지 않을 때는 백그라운드 데몬이 돌지 않습니다. 메뉴, 셸, 선택적 호스트 앱이 모두 \`spkaloud.app\` 안의 같은 \`spka\` 바이너리를 호출합니다.

\`\`\`text
메뉴   ───┐
터미널 ───┼─ spka ─┬─ session ── spka-capture ── ScreenCaptureKit / AVFoundation
호스트 ───┘        ├─ archive ── 로컬 파일 (~/Movies/spkaloud)
                   └─ review  ── 미디어 도우미 ── AVFoundation / AppKit
\`\`\`

## 모듈별 책임

| 구성 요소 | 언어 | 책임 |
|---|---|---|
| \`src/main.rs\`, \`src/runtime.rs\` | Rust | 인자 파싱, 형제 바이너리 탐색, 녹화 홈 해석, CLI+도우미 SHA-256 지문 |
| \`src/session.rs\`, \`src/archive.rs\` | Rust | 디렉터리 배타 락, 업타임 시계, 로컬 \`.control\` 소켓, 원자적 발행 |
| \`src/review.rs\`, \`src/evidence.rs\` | Rust | 진단, 64 KiB 이벤트 블록 인덱스, 페이지네이션, SHA-256 봉인, \`comparison.html\` |
| \`src/activity.rs\` | Rust | 허용된 조작 이벤트 스키마만 엄격하게 재구성 |
| \`native/Capture.swift\`, \`Media.swift\`, \`Visual.swift\` | Swift | ScreenCaptureKit HEVC(900 kb/s, ≤10 fps, ≤2560×2160), 모노 AAC(48 kb/s), 128×72 휘도 변화 인덱스, WAV/FLAC/MP4 내보내기 |
| \`native/Annotation.swift\`, \`RangePicker.swift\`, \`Menu.swift\` | Swift | 정지 장면 오버레이, 최근 5초 휘발성 프리뷰 버퍼, 네이티브 검토 창, 영·한 메뉴 |
| \`proofs/*.lean\`, \`proofs/Recording.tla\` | Lean 4 · TLA+ | Rust·Swift 실행 규칙 코드 생성 및 유한 상태 동시성 모델 검사 |

## 원자적 로컬 발행

- 호스트 이벤트는 디스크 동기화 뒤 응답하고, 영상 파일 동기화·이름 변경 뒤 마지막에 \`manifest.json\`을 발행합니다.
- \`spka review --out\`은 \`source.json\`에 파일 리비전을 묶고 재시도 시 \`page.json\`·\`sheet.png\`·오디오 전체의 SHA-256 봉인을 검증합니다.
- 로컬 앱 업데이트는 임시 형제 폴더에서 엄격한 \`codesign\`과 지정 요구사항을 통과한 뒤에만 Darwin \`RENAME_SWAP\`으로 원자 교체합니다.`,
      },
    },
    {
      slug: "measurements",
      group: "engineering",
      keywords: "measurements benchmarks size cpu memory power verification tests regression",
      en: {
        title: "Measurements & Verification",
        summary: "Canonical Apple Silicon benchmarks and formal verification boundaries synced from docs/Measurements.md and docs/Verification.md.",
        markdown: `> **Canonical sources:** Synced from \`docs/Measurements.md\` and \`docs/Verification.md\`.

${stripH1(repoDocs.measurementsEn)}

---

## Verification & Proof Boundaries

${stripH1(repoDocs.verification)}`,
      },
      ko: {
        title: "성능 실측과 검증 경계",
        summary: "저장소의 docs/Measurements.ko.md에서 직접 동기화한 Apple Silicon 실측치와 검증 방법입니다.",
        markdown: `> **원문 출처:** 저장소의 \`docs/Measurements.ko.md\`에서 직접 동기화합니다. 영문 증명·검증 표 전체는 \`/docs/measurements.md\`를 참고하세요.

${stripH1(repoDocs.measurementsKo)}`,
      },
    },
  ];
}
