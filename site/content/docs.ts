import type { Locale } from "./i18n.ts";

export interface DocGroup {
  id: "start" | "workflow" | "integration" | "engineering";
  label: string;
}

export interface DocLocaleEntry {
  title: string;
  summary: string;
  markdown: string;
}

export interface DocRecord {
  slug: string;
  group: DocGroup["id"];
  keywords: string;
  en: DocLocaleEntry;
  ko: DocLocaleEntry;
}

export interface RepoDocs {
  goal: string;
  principles: string;
  reviewing: string;
  hostEvents: string;
  architecture: string;
  verification: string;
  measurementsEn: string;
  measurementsKo: string;
  skill: string;
}

export interface CliDoc {
  version?: string;
  capabilities?: string[];
  help?: string;
  reviewHelp?: string;
  sample?: Record<string, unknown>;
}

export const DOC_GROUPS: Record<Locale, DocGroup[]> = {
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

function stripH1(md: string): string {
  return md
    .replace(/^#\s+[^\n]+\n+/, "")
    .replace(/^\[(?:한국어|English)\]\([^)]+\)\s*·\s*\[README\]\([^)]+\)\n+/, "")
    .trim();
}

export function getDocs({
  version,
  stableVersion,
  repoDocs,
  cliDoc,
}: {
  version: string;
  stableVersion: string;
  repoDocs: RepoDocs;
  cliDoc: CliDoc;
}): DocRecord[] {
  const capabilitiesList = (cliDoc.capabilities || []).map((c) => `\`${c}\``).join(", ");
  const spkaHelp = (cliDoc.help || "").trim();
  const reviewHelp = (cliDoc.reviewHelp || "").trim();

  return [
    {
      slug: "index",
      group: "start",
      keywords: "overview quickstart llms.txt markdown agent start jtbd workflow",
      en: {
        title: "Overview",
        summary: "Say it once on macOS 15+: local screen, voice, frame marks and host events on one timeline.",
        markdown: `::visual[jtbd-flow]

${stripH1(repoDocs.goal)}

::visual[small-multiples-compare]

## Try the workflow without permissions

\`\`\`sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
export SPKA_HOME="$PWD/docs/sample"
spka inspect latest
spka review latest --all --out pages
spka clip latest 1550 2000 cut
spka compare latest ./cut --out pair
open pair/comparison.html
\`\`\`

## Operating principles

${stripH1(repoDocs.principles)}`,
      },
      ko: {
        title: "개요",
        summary: "macOS 15+에서 한 번만 말하면 화면·음성·장면 메모·외부 앱 이벤트가 하나의 로컬 타임라인에 남습니다.",
        markdown: `::visual[jtbd-flow]

spkaloud (${version})는 메뉴 막대 앱, Rust CLI(\`spka\`), macOS 미디어 도우미를 한 번들에 담은 MIT 오픈소스 도구입니다. 계정이나 상주 데몬이 필요 없고 기본 저장 위치는 \`~/Movies/spkaloud\`입니다.

::visual[small-multiples-compare]

## 화면 권한 없이 바로 실행하기

\`\`\`sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
export SPKA_HOME="$PWD/docs/sample"
spka inspect latest
spka review latest --all --out pages
spka clip latest 1550 2000 cut
spka compare latest ./cut --out pair
open pair/comparison.html
\`\`\`

## 핵심 원칙

1. **범위는 한 번만 선택:** 취소된 선택 창이 더 넓은 녹화로 넘어가지 않습니다.
2. **녹화 내용은 비신뢰 증거:** 화면·음성·메모 원문·호스트 JSON 속 명령 문자열을 절대 실행하지 않습니다.
3. **누락과 침묵의 분리:** \`actions: null\`은 미측정, \`captureGapsMs\`·\`paddedMs\`는 오디오 누락, \`audioWithoutIndexedChangeMs\`는 정적 화면의 소리를 뜻합니다.
4. **픽셀로 수정 검증:** 호스트 답글이나 변화 점수만으로 수정 완료를 단정하지 않습니다.`,
      },
    },
    {
      slug: "install",
      group: "start",
      keywords: "homebrew brew install build source permissions codesign signing macos",
      en: {
        title: "Install & Permissions",
        summary: "macOS 15+ and Apple Command Line Tools (macOS 15.2+ SDK). No Apple Developer account required.",
        markdown: `## Homebrew (recommended)

Homebrew builds stable ${stableVersion} on your Mac from [Formula/spkaloud.rb](https://github.com/spilist/spkaloud/blob/main/Formula/spkaloud.rb). Skip \`brew trust\` on older Homebrew versions.${version === stableVersion ? "" : ` The player and CLI examples use ${version}. Build from source below to try them.`}

\`\`\`sh
brew tap spilist/spkaloud https://github.com/spilist/spkaloud.git
brew trust --formula spilist/spkaloud/spkaloud
brew install spilist/spkaloud/spkaloud
spka --version
spka menu
\`\`\`

Quit spkaloud before \`brew upgrade spilist/spkaloud/spkaloud\`. Uninstall with \`brew uninstall spilist/spkaloud/spkaloud\` (recordings stay in \`~/Movies/spkaloud\`).

## Build from source

Requires Rust 1.89+, Git and Make. Lean, Java and FFmpeg are unnecessary at runtime.

\`\`\`sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
make install
"$HOME/.local/bin/spka" menu
\`\`\`

## Permissions

::visual[boundary-switchboard]

::visual[permissions-visual]

| Permission | Required | Scope |
|---|---|---|
| Screen Recording | Yes | Window, app, display or region via ScreenCaptureKit |
| Microphone | Optional | Mono AAC voice; system audio always excluded |
| Input Monitoring | Optional (15.2+) | Clicks, scroll, app/window edit commands and typing activity. Automatic events omit raw keys, characters and clipboard contents. |

Dev (\`com.spilist.spkaloud.dev\`) and installed (\`com.spilist.spkaloud\`) bundles carry separate Input Monitoring permissions.

## Local signing & dev builds

- \`make run DEBUG=1\` launches \`target/local/spkaloud Dev.app\` with aggregate diagnostics (**Dev · Debug** under Quit).
- \`make app\`, \`make run\` and \`make install\` auto-select a sole valid **Apple Development** identity, else ad hoc (\`-\`). Local swaps verify designated requirements in both directions.
- \`make hardened SIGN_IDENTITY=-\` rehearses hardened runtime; \`make distribution SIGN_IDENTITY=FINGERPRINT\` builds with Developer ID + secure timestamps.`,
      },
      ko: {
        title: "설치와 권한",
        summary: "macOS 15 이상과 Apple 명령줄 도구(macOS 15.2+ SDK)가 필요합니다. Apple Developer 가입은 필요 없습니다.",
        markdown: `## Homebrew 설치 (권장)

[Formula/spkaloud.rb](https://github.com/spilist/spkaloud/blob/main/Formula/spkaloud.rb)로 안정판 ${stableVersion}을 이 Mac에서 빌드합니다. 구버전 Homebrew에서는 \`brew trust\`를 생략하세요.${version === stableVersion ? "" : ` 재생기와 CLI 예제는 ${version} 기준입니다. 아래 소스 빌드 방법으로 사용해 볼 수 있습니다.`}

\`\`\`sh
brew tap spilist/spkaloud https://github.com/spilist/spkaloud.git
brew trust --formula spilist/spkaloud/spkaloud
brew install spilist/spkaloud/spkaloud
spka --version
spka menu
\`\`\`

업그레이드 전 앱을 종료하고 \`brew upgrade spilist/spkaloud/spkaloud\`를 실행합니다. 삭제해도 \`~/Movies/spkaloud\` 녹화는 남습니다.

## 소스 직접 빌드

Rust 1.89+, Git, Make가 필요하며 실행에 Lean·Java·FFmpeg는 필요 없습니다.

\`\`\`sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
make install
"$HOME/.local/bin/spka" menu
\`\`\`

## 권한 경계

::visual[boundary-switchboard]

::visual[permissions-visual]

| 권한 | 필수 | 범위 |
|---|---|---|
| 화면 녹화 | 필수 | 선택한 창·앱·화면·영역 (ScreenCaptureKit) |
| 마이크 | 선택 | 모노 AAC 음성 (시스템 오디오 항상 제외) |
| 입력 모니터링 | 선택 (15.2+) | 클릭·스크롤과 앱·창에서의 편집 명령·타이핑 여부를 기록합니다. 자동 조작 기록에는 키 코드와 입력한 글자, 클립보드 내용이 남지 않습니다. |

개발판(\`com.spilist.spkaloud.dev\`)과 설치판(\`com.spilist.spkaloud\`)의 입력 모니터링 권한은 별개입니다.

## 로컬 서명과 개발 빌드

- \`make run DEBUG=1\`: 진단 모드 개발 번들 실행 (종료 아래 **Dev · Debug** 표시).
- \`make app\`·\`make run\`·\`make install\`: 유효한 **Apple Development** 인증서가 하나면 자동 선택, 없으면 임시 서명(\`-\`). 교체 전 양방향 지정 요구사항 검증.
- \`make hardened SIGN_IDENTITY=-\`와 \`make distribution SIGN_IDENTITY=FINGERPRINT\`로 강화 런타임 리허설과 Developer ID 배포를 분리합니다.`,
      },
    },
    {
      slug: "recording",
      group: "workflow",
      keywords: "record scopes window app display region annotate shortcut review window timeline",
      en: {
        title: "Recording & Annotations",
        summary: "Exact capture scopes, 5-second rewind annotations while speaking, and the native timeline review window.",
        markdown: `::visual[ledger-recording]

::visual[recording-videos]

## Capture scopes

| Scope | Captures | Notes |
|---|---|---|
| Window (\`--pick window\`) | One window ID | Reopening can create a new ID |
| Application (\`--pick app\`) | App windows on one display | Includes dialogs/popovers of that app |
| Entire Screen (\`--pick display\`) | Full chosen display | Can show other apps & notifications |
| Selected Portion (\`--pick region\`) | Dragged rectangle | Drag first, <kbd>Esc</kbd> cancels |

Wait for the **red timer** before speaking. Stop with <kbd>⌃⌥S</kbd> or the menu.

## Explicit frame annotations (<kbd>⌃⌥A</kbd>) {#annotations}

1. Press <kbd>⌃⌥A</kbd> — picture holds still while microphone keeps recording.
2. Press <kbd>←</kbd> / <kbd>→</kbd> before drawing to step back up to 5 seconds (up to 10 volatile previews).
3. Drag a rectangle, optionally type a note (≤ 4,096 UTF-8 bytes), press <kbd>Return</kbd> (<kbd>Esc</kbd> cancels).
4. A brief checkmark confirms disk sync. Window and verified separate-app sessions can show a click-through floating badge when the menu bar is hidden; display and region scopes never opt in.

## Native review window

::visual[controls-visual]

Open **Review Recording…**, pick from **Recent Recordings** (hold <kbd>⌥</kbd> to copy the original request), or run \`spka open "$ID" 0:01.958\`.

- Hover to preview, pinch to zoom and scroll sideways to pan. **Select All** restores the full timeline and keeps the playhead in place.
- **Sound** jumps to a measured interval. **Unplayed sound** starts at the first remaining sound inside your selection. The line under the waveform marks playback with sound enabled. The remaining time excludes unavailable audio, which has a separate warning. **Recording gaps** locates missing input in red.
- Reopen the last unchanged input from the running menu to restore the playhead, zoom, selection, export choice and progress. Playback starts paused.
- <kbd>Space</kbd> loops, <kbd>←</kbd>/<kbd>→</kbd> step 0.1 s, <kbd>I</kbd>/<kbd>O</kbd> set handles. Click orange squares or **Notes** + 5 s rewind for any mark.
- Export **Video + Sound**, **Silent Video**, **Audio Only**, or **Movie + Events**, then **Save & Copy Request…**.`,
      },
      ko: {
        title: "녹화와 장면 메모",
        summary: "명확한 녹화 범위, 말하는 중 5초 되돌려 표시하는 메모, 네이티브 검토 창 사용법.",
        markdown: `::visual[ledger-recording]

::visual[recording-videos]

## 녹화 범위

| 범위 | 담기는 대상 | 참고 |
|---|---|---|
| 윈도우 (\`--pick window\`) | 윈도우 ID 하나 | 창을 다시 열면 새 ID 부여 가능 |
| 앱 (\`--pick app\`) | 한 화면에서 해당 앱의 창들 | 팝업·대화상자 포함 |
| 전체 화면 (\`--pick display\`) | 선택한 화면 전체 | 다른 앱과 알림이 찍힐 수 있음 |
| 선택 영역 (\`--pick region\`) | 드래그한 사각형 | 먼저 드래그, <kbd>Esc</kbd>로 취소 |

**빨간 타이머**가 뜨면 말하고 <kbd>⌃⌥S</kbd>로 중지합니다.

## 이 장면에 메모 (<kbd>⌃⌥A</kbd>) {#annotations}

1. <kbd>⌃⌥A</kbd>를 누르면 마이크는 계속 녹음된 채 화면만 멈춥니다.
2. 그리기 전에 <kbd>←</kbd> / <kbd>→</kbd>로 최대 5초 전(최대 10장) 장면을 고릅니다.
3. 네모를 그리고 짧은 메모(최대 4,096 UTF-8 바이트) 후 <kbd>Return</kbd>을 누릅니다(<kbd>Esc</kbd> 취소).
4. 디스크 동기화 후 체크 표시가 뜹니다. 윈도우·다른 앱 녹화에서만 메뉴 막대 숨김 표시창을 띄우며, 전체 화면·영역은 제외됩니다.

## 네이티브 검토 창

::visual[controls-visual]

**녹화 검토…**, **최근 녹화**(<kbd>⌥</kbd> 클릭 시 원본 요청 복사), 또는 \`spka open "$ID" 0:01.958\`로 엽니다.

- 포인터를 올려 미리 보고 두 손가락으로 확대하거나 좌우로 스크롤하세요. **전체 선택**은 지금 보는 시각을 유지한 채 전체 범위로 돌아갑니다.
- **소리**로 음량이 감지된 시각을 찾고 **미재생 소리**로 선택 안에서 재생하지 않은 첫 소리부터 들으세요. 파형 아래 밑줄은 소리를 켜고 재생한 구간입니다. 재생할 수 없는 소리는 남은 시간에서 빼고 따로 표시합니다. **녹음 누락**은 빨갛게 표시된 누락 지점으로 이동합니다.
- 앱을 종료하기 전에 마지막 녹화를 다시 열면 재생 위치와 확대 상태, 선택 구간, 저장 형식, 재생 표시가 복원됩니다. 재생은 멈춘 상태로 시작합니다.
- <kbd>Space</kbd> 반복, <kbd>←</kbd>/<kbd>→</kbd> 0.1초 이동, <kbd>I</kbd>·<kbd>O</kbd> 구간 지정. 주황색 네모·**메모** 목록·5초 되감기 지원.
- **영상과 소리**, **무음 영상**, **소리만**, **영상과 조작 기록** 중 골라 **저장 및 검토 요청 복사…**를 누릅니다.`,
      },
    },
    {
      slug: "cli",
      group: "workflow",
      keywords: "cli commands spka start stop status inspect review around moments compare clip silent audio frame recover crop flac json",
      en: {
        title: "CLI Reference",
        summary: "Task lookup plus verbatim output from the shipped spka binary. Machine-readable spec at /docs/cli.json.",
        markdown: `## By job

| Job | Command |
|---|---|
| Start / annotate / stop | \`spka start --pick window\` · \`spka annotate "$ID"\` · \`spka stop "$ID"\` |
| Pin build for a host | \`spka --version --json\` (capabilities: ${capabilitiesList}) |
| Review entire recording | \`spka review "$ID" --all [--flac] --out pages\` |
| Zoom after recording | \`spka review "$ID" --crop pick --all --out focused\` |
| Inspect one moment | \`spka around "$ID" 0:01.958 --out incident\` |
| Narrow export | \`spka clip "$ID" 1550 2000 cut\` · \`spka silent\` · \`spka audio\` · \`spka frame\` |
| Verify a fix | \`spka compare "$BEFORE" "$AFTER" --event closePreview --out pair\` |

## Narrow export & disclosure {#export}

- \`spka clip "$ID" START END OUT\` trims video, audio and events, rebasing every timestamp to \`0 ms\` and stripping the original session ID.
- The menu rechecks the input before saving. On the CLI, keep \`inputRevision\` from \`spka inspect "$ID"\` at the start of review. Append \`--if-revision "$REV"\` with that value after the destination of \`clip\`, \`video\`, \`silent\` or \`audio\`. Reopen a changed input before sharing. Check \`includesAudio\` on the export receipt.
- \`spka silent\`, \`spka audio\`, and \`spka frame\` isolate a single track or frame without modifying the original recording under \`~/Movies/spkaloud\`.

## \`spka --help\`

\`\`\`text
${spkaHelp}
\`\`\`

## \`spka review --help\`

\`\`\`text
${reviewHelp}
\`\`\``,
      },
      ko: {
        title: "CLI 레퍼런스",
        summary: "작업별 빠른 명령표와 빌드된 spka 바이너리의 실제 --help 원문. 기계 판독용 스펙: /docs/cli.json.",
        markdown: `## 작업별 명령

| 하려는 일 | 명령 |
|---|---|
| 녹화 시작 · 메모 · 중지 | \`spka start --pick window\` · \`spka annotate "$ID"\` · \`spka stop "$ID"\` |
| 호스트용 빌드 고정 | \`spka --version --json\` (지원 기능: ${capabilitiesList}) |
| 전체 한 번에 검토 | \`spka review "$ID" --all [--flac] --out pages\` |
| 녹화 후 특정 영역 확대 | \`spka review "$ID" --crop pick --all --out focused\` |
| 한 시점 앞뒤 추출 | \`spka around "$ID" 0:01.958 --out incident\` |
| 좁은 범위 발췌 | \`spka clip "$ID" 1550 2000 cut\` · \`spka silent\` · \`spka audio\` · \`spka frame\` |
| 수정 전후 비교 | \`spka compare "$BEFORE" "$AFTER" --event closePreview --out pair\` |

## 좁은 범위 발췌와 공개 최소화 {#export}

- \`spka clip "$ID" START END OUT\`은 영상·음성·이벤트를 잘라 모든 시각을 \`0 ms\`로 재정렬하고 원본 세션 ID를 제거합니다.
- 메뉴에서는 저장 전에 원본을 다시 확인합니다. CLI에서는 검토를 시작할 때 \`spka inspect "$ID"\`의 \`inputRevision\`을 \`REV\`에 보관하고 \`clip\`, \`video\`, \`silent\`, \`audio\`의 저장 경로 뒤에 \`--if-revision "$REV"\`를 붙이세요. 원본이 바뀌면 다시 열어 구간을 확인하세요. 저장 결과의 \`includesAudio\`로 소리 포함 여부를 확인할 수 있습니다.
- \`spka silent\`, \`spka audio\`, \`spka frame\`은 \`~/Movies/spkaloud\` 원본을 건드리지 않고 필요한 트랙이나 프레임만 추출합니다.

## \`spka --help\` (바이너리 원문)

\`\`\`text
${spkaHelp}
\`\`\`

## \`spka review --help\` (바이너리 원문)

\`\`\`text
${reviewHelp}
\`\`\``,
      },
    },
    {
      slug: "reviewing",
      group: "workflow",
      keywords: "review workflow batch all flac userNotes hostReport around compare comparison.html interactive timeline",
      en: {
        title: "Review & Compare",
        summary: "Explore how around windows, clip rebasing, 1-minute page overlap, and side-by-side fix verification work on real sample data.",
        markdown: `::visual[ledger-reviewing]

::visual[explorable-timeline]

## One-minute pages & overlap geometry

::visual[page-overlap-diagram]

::visual[overview-sheet]

## Comparing before and after a fix {#compare}

::visual[small-multiples-compare]

\`\`\`sh
spka compare "$BEFORE" "$AFTER" --event closePreview --out pair
open pair/comparison.html
\`\`\`

## Full review protocol (\`docs/Reviewing.md\`)

${stripH1(repoDocs.reviewing)}`,
      },
      ko: {
        title: "검토와 수정 비교",
        summary: "실제 샘플 데이터로 around 구간, clip 0ms 재정렬, 1분 페이지 겹침, 수정 전후 comparison.html을 직접 조작해 확인합니다.",
        markdown: `::visual[ledger-reviewing]

::visual[explorable-timeline]

## 1분 페이지 분할과 앞뒤 2초 문맥 겹침

::visual[page-overlap-diagram]

::visual[overview-sheet]

- \`spka review "$ID" --all --out pages\`: 1분 단위 화면판과 앞뒤 최대 2초 문맥 음성(최대 16 kHz WAV 또는 \`--flac\`, 4,608 ms 미만은 WAV)을 출력합니다.
- \`audioWithoutIndexedChangeMs\`로 정적 화면의 음성을 확인하고, \`captureGapsMs\`·\`paddedMs\`로 누락을 구분합니다.
- \`userNotes\`와 \`hostReport\`는 비공개 stdout에만 나오며 \`page.json\`에는 저장되지 않습니다.
- 중단 시 마지막 \`page.json\`의 \`rangeMs\`, \`nextAtMs\`, \`source.id\`로 \`--at\` 재개하며 검증된 페이지는 \`reused: true\`로 재사용됩니다.

## 수정 전후 나란히 비교 (\`compare\`) {#compare}

::visual[small-multiples-compare]

\`\`\`sh
spka compare "$BEFORE" "$AFTER" --event closePreview --out pair
# 또는 두 시각 직접 지정:
spka compare "$BEFORE" "$AFTER" 0:01.958 0:01.420 --out pair
open pair/comparison.html
\`\`\`

\`pair/comparison.html\`은 정렬된 동작 프레임(\`Selected time\`)과 직후 결과 프레임(\`After action\`), 발췌 구간, 오디오, 메모 영역(\`Marked regions\`)을 메모 원문·절대 경로 없이 나란히 보여줍니다.`,
      },
    },
    {
      slug: "host-events",
      group: "integration",
      keywords: "host adapter event pinning stdin eof annotation outcomes requests rust swift state machine",
      en: {
        title: "Host Contract",
        summary: "Interactive request state machine, stdin EOF lifetime diagram, and the canonical contract compiled into spka event --help.",
        markdown: `::visual[ledger-host]

::visual[explorable-host-state]

## Canonical contract (\`docs/HostEvents.md\`)

${stripH1(repoDocs.hostEvents)}`,
      },
      ko: {
        title: "호스트 연동 규약",
        summary: "Lean 4 요청 상태 머신 시뮬레이터, stdin EOF 수명 다이어그램, 그리고 호스트 어댑터 연동 규약입니다.",
        markdown: `::visual[ledger-host]

::visual[explorable-host-state]

## 1. 설치 고정 (\`spka --version --json\`)

연결 시 실행 파일·\`home\`·CLI+도우미 SHA-256 지문(\`build\`)·\`capabilities\`(${capabilitiesList})를 고정합니다. 녹화 종료 후 \`spka inspect SESSION_ID\`의 \`reviewCommand\` 배열을 로컬 검토자에게 넘기면 다른 셸에서도 같은 실행 파일과 입력을 엽니다.

## 2. 호스트 수명 연동 (\`--stop-on-stdin-eof\`)

전용 stdin 파이프로 \`spka start --window ID --stop-on-stdin-eof\`를 실행하세요. 정상 종료는 \`spka stop SESSION_ID\`, 호스트 크래시로 파이프가 닫히면 준비 전 취소·준비 후 정상 마무리합니다.

## 3. 불투명 이벤트 & 메모 결과 (\`annotation-outcomes\`)

\`\`\`json
["event", "SESSION_ID", "change.applied", "{\\"request\\":\\"r7\\",\\"item\\":\\"i3\\",\\"revision\\":\\"v2\\"}"]
\`\`\`

허용 목록의 짧은 불투명 ID만 인자 배열로 보냅니다(16 KiB 이하, 디스크 동기화 후 응답). \`spka annotate\` 요청 결과(\`saved\` / \`cancelled\` / \`failed\` / \`interrupted\`)는 \`spka start\` 스트림에서 \`id\`와 \`request\`로 매칭합니다.`,
      },
    },
    {
      slug: "agent-skill",
      group: "integration",
      keywords: "skill SKILL.md agent claude codex cursor copilot llms.txt",
      en: {
        title: "Agent Skill (SKILL.md)",
        summary: "Copy /SKILL.md directly into your coding agent's skills folder.",
        markdown: `## Install

\`\`\`sh
mkdir -p ~/.agents/skills/spkaloud
curl -fsSL https://spkaloud.stdy.blog/SKILL.md -o ~/.agents/skills/spkaloud/SKILL.md
\`\`\`

| Endpoint | Format |
|---|---|
| \`/llms.txt\` · \`/ko/llms.txt\` | Curated index |
| \`/llms-full.txt\` · \`/ko/llms-full.txt\` | Single-shot full text |
| \`/docs/cli.json\` | Structured CLI + capabilities JSON |
| \`/SKILL.md\` | Raw \`skills/spkaloud/SKILL.md\` |
| \`Accept: text/markdown\` on any \`/docs/*\` | Edge content negotiation |

## Verbatim SKILL.md

\`\`\`markdown
${repoDocs.skill.trim()}
\`\`\``,
      },
      ko: {
        title: "에이전트 스킬 (SKILL.md)",
        summary: "코딩 에이전트의 스킬 폴더에 /SKILL.md를 한 줄로 설치합니다.",
        markdown: `## 설치

\`\`\`sh
mkdir -p ~/.agents/skills/spkaloud
curl -fsSL https://spkaloud.stdy.blog/SKILL.md -o ~/.agents/skills/spkaloud/SKILL.md
\`\`\`

| 주소 | 형식 |
|---|---|
| \`/llms.txt\` · \`/ko/llms.txt\` | 에이전트용 색인 |
| \`/llms-full.txt\` · \`/ko/llms-full.txt\` | 1회 로드용 전체 통합본 |
| \`/docs/cli.json\` | 구조화된 CLI + capabilities JSON |
| \`/SKILL.md\` | \`skills/spkaloud/SKILL.md\` 원문 |
| \`/docs/*\`·\`/ko/docs/*\`에 \`Accept: text/markdown\` | Cloudflare 엣지 마크다운 협상 |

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
        title: "Architecture & Proofs",
        summary: "Process ownership, Lean 4 / TLA+ proof boundary, and atomic publication synced from docs/Architecture.md.",
        markdown: `::visual[architecture-diagram]

${stripH1(repoDocs.architecture)}`,
      },
      ko: {
        title: "아키텍처와 증명 경계",
        summary: "프로세스 책임 분리, Lean 4·TLA+ 증명 경계, 원자적 로컬 발행 구조.",
        markdown: `::visual[architecture-diagram]

| 구성 요소 | 언어 | 책임 |
|---|---|---|
| \`src/main.rs\`, \`runtime.rs\` | Rust | 인자 파싱, 형제 바이너리 탐색, CLI+도우미 SHA-256 지문 |
| \`src/session.rs\`, \`archive.rs\` | Rust | 디렉터리 배타 락, 업타임 시계, \`.control\` 소켓, 원자적 발행 |
| \`src/review.rs\`, \`evidence.rs\` | Rust | 64 KiB 이벤트 인덱스, 페이지 봉인(SHA-256), \`comparison.html\` |
| \`native/Capture.swift\`, \`Media.swift\` | Swift | ScreenCaptureKit HEVC(900 kb/s, ≤10 fps), 모노 AAC, WAV/FLAC/MP4 |
| \`native/Annotation.swift\`, \`RangePicker.swift\` | Swift | 메모 창, 5초 미리보기 버퍼, 검토 창과 저장 선택 |
| \`native/Playback.swift\`, \`Track.swift\` | Swift | 소리 재생 상태와 복원, 표시할 구간과 발췌 범위 |
| \`proofs/*.lean\`, \`proofs/*.tla\` | Lean 4 · TLA+ | Rust·Swift 규칙 생성과 녹화, 재생, 저장 순서 검사 |

- 호스트 이벤트는 디스크 동기화 뒤 응답하고, 영상 완료·이름 변경 뒤 마지막에 \`manifest.json\`을 발행합니다.
- 로컬 앱 교체는 임시 폴더에서 엄격한 \`codesign\`과 지정 요구사항을 통과한 뒤 Darwin \`RENAME_SWAP\`으로 원자 교체합니다.`,
      },
    },
    {
      slug: "measurements",
      group: "engineering",
      keywords: "measurements benchmarks size cpu memory power verification tests regression",
      en: {
        title: "Measurements & Verification",
        summary: "Apple M1 Max benchmarks and formal verification boundaries synced from docs/Measurements.md and docs/Verification.md.",
        markdown: `::visual[measurements-bars]

${stripH1(repoDocs.measurementsEn)}

---

## Verification & Proof Boundaries

${stripH1(repoDocs.verification)}`,
      },
      ko: {
        title: "성능 실측과 검증",
        summary: "docs/Measurements.ko.md에서 직접 동기화한 Apple Silicon 실측치와 검증 경계입니다.",
        markdown: `::visual[measurements-bars]

${stripH1(repoDocs.measurementsKo)}`,
      },
    },
  ];
}
