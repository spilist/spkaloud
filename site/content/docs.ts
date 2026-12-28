import { INSTALL_CMD, reportPath, type Locale } from "./i18n.ts";

export interface DocGroup {
  id: "start" | "workflow" | "developer";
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
  readmeEn: string;
  readmeKo: string;
  hostEvents: string;
  architecture: string;
  skill: string;
}

export interface CliDoc {
  version?: string;
  help?: string;
  reviewHelp?: string;
  sample?: Record<string, unknown>;
}

export const DOC_GROUPS: Record<Locale, DocGroup[]> = {
  en: [
    { id: "start", label: "Getting Started" },
    { id: "workflow", label: "Using spkaloud" },
    { id: "developer", label: "Developers" },
  ],
  ko: [
    { id: "start", label: "시작하기" },
    { id: "workflow", label: "사용법" },
    { id: "developer", label: "개발자 문서" },
  ],
};

function storageGuide(readme: string, title: string): DocLocaleEntry {
  const section = readme.split(`\n## ${title}\n`)[1]?.split("\n## ")[0].trim();
  if (!section) throw new Error(`Missing README section ${title}`);
  const [summary, ...body] = section.split("\n\n");
  return { title, summary, markdown: body.join("\n\n") };
}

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
  const spkaHelp = (cliDoc.help || "").trim();
  const reviewHelp = (cliDoc.reviewHelp || "").trim();

  return [
    {
      slug: "index",
      group: "start",
      keywords: "overview start record stop first workflow 사용법 처음 녹화 시작 중지",
      en: {
        title: "Your first recording",
        summary: "Show someone what went wrong while you explain what you expected.",
        markdown: `[Install spkaloud](/docs/install/), then click the speech bubble in the menu bar.

1. Turn on **Microphone** if you want to talk.
2. Choose **Window…** and pick the window to show. When the timer starts, repeat the action.
3. Press <kbd>⌃⌥S</kbd> to stop. Choose **Review Recording…** to watch it.

::visual[guide-video]

[Add a note](/docs/recording/#annotations) · [Send a clip](/docs/reviewing/#share) · [Compare a fix](/docs/reviewing/#compare)`,
      },
      ko: {
        title: "첫 녹화",
        summary: "문제가 생긴 화면을 보여 주면서 기대했던 동작을 말로 남기세요.",
        markdown: `[spkaloud를 설치](/ko/docs/install/)한 뒤 메뉴 막대의 말풍선을 클릭하세요.

1. 목소리를 담으려면 **마이크**를 켜세요.
2. **윈도우…**를 누르고 보여 줄 창을 고르세요. 타이머가 시작되면 문제를 재현하세요.
3. <kbd>⌃⌥S</kbd>로 중지한 뒤 **녹화 검토…**에서 다시 보세요.

::visual[guide-video]

[장면에 메모 남기기](/ko/docs/recording/#annotations) · [일부만 보내기](/ko/docs/reviewing/#share) · [수정 전후 비교하기](/ko/docs/reviewing/#compare)`,
      },
    },
    {
      slug: "install",
      group: "start",
      keywords: "homebrew brew install upgrade uninstall build source permissions macos 설치 업데이트 삭제 권한 마이크",
      en: {
        title: "Install and set up",
        summary: "Use Homebrew on macOS 15 or later. The app runs from the menu bar.",
        markdown: `## Install

With [Homebrew](https://brew.sh/) and [Apple Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/) installed, run these commands in Terminal. If your version of Homebrew lacks \`brew trust\`, skip that line.

\`\`\`sh
${INSTALL_CMD}
\`\`\`

Click the speech bubble to [start recording](/docs/). Homebrew builds stable ${stableVersion} on your Mac. [App and recording sizes](/docs/measurements/)

## Permissions

Allow screen recording. Turn on the microphone to include your voice. Input Monitoring is optional and lets you find clicks and scrolls later.

If a prompt is missing, open **System Settings → Privacy & Security** and check the permission for the copy of spkaloud you launched.

## Update or remove

Quit the app first. Use \`brew upgrade spilist/spkaloud/spkaloud\` to update or \`brew uninstall spilist/spkaloud/spkaloud\` to remove it. Recordings stay in \`~/Movies/spkaloud\`.

[Build ${version} from source](https://github.com/spilist/spkaloud#install)`,
      },
      ko: {
        title: "설치와 권한",
        summary: "macOS 15 이상에서 Homebrew로 설치합니다. 앱은 메뉴 막대에서 열 수 있습니다.",
        markdown: `## 설치

[Homebrew](https://brew.sh/ko/)와 [Apple 명령줄 도구](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/)를 설치한 뒤 터미널에서 실행하세요. 구버전 Homebrew에 \`brew trust\`가 없으면 해당 줄을 건너뛰세요.

\`\`\`sh
${INSTALL_CMD}
\`\`\`

메뉴 막대의 말풍선을 클릭하면 [녹화를 시작](/ko/docs/)할 수 있습니다. Homebrew로 설치되는 버전은 안정판 ${stableVersion}입니다. [앱과 녹화 파일 용량](/ko/docs/measurements/)

## 권한

화면 기록을 허용하세요. 목소리도 담으려면 마이크를 허용하세요. 나중에 클릭과 스크롤을 찾고 싶을 때만 입력 모니터링을 켜세요.

권한 요청이 뜨지 않으면 **시스템 설정 → 개인정보 보호 및 보안**에서 지금 실행한 앱의 권한을 확인하세요.

## 업데이트와 삭제

먼저 앱을 종료하세요. 업데이트는 \`brew upgrade spilist/spkaloud/spkaloud\`, 삭제는 \`brew uninstall spilist/spkaloud/spkaloud\`입니다. 녹화는 \`~/Movies/spkaloud\`에 남습니다.

[소스에서 ${version} 빌드하기](https://github.com/spilist/spkaloud/blob/main/README.ko.md#설치)`,
      },
    },
    {
      slug: "measurements",
      group: "start",
      keywords: "storage size disk space MB minutes 녹화 시간 용량 저장 공간 분",
      en: storageGuide(repoDocs.readmeEn, "App and recording sizes"),
      ko: storageGuide(repoDocs.readmeKo, "앱과 녹화 파일 용량"),
    },
    {
      slug: "recording",
      group: "workflow",
      keywords: "screen window app region annotate shortcut recording note 화면 윈도우 영역 녹화 단축키 메모",
      en: {
        title: "Record and add a note",
        summary: "Choose what to show. If a problem flashes past, go back up to five seconds to mark it.",
        markdown: `## Choose what to record

| What you need | Choose |
|---|---|
| A single window | Window… |
| Several windows of one app on one display | Application… |
| Part of the screen | Selected Portion… |
| Everything on one display | Entire Screen… |

A display or area can include notifications and other apps. Turn off **Microphone** to leave out your voice. The app does not capture system audio.

## Add a note {#annotations}

1. While recording, press <kbd>⌃⌥A</kbd> or choose **Add Note…**. The picture pauses while the microphone stays on if enabled.
2. Before drawing, use <kbd>←</kbd> or <kbd>→</kbd> to find the frame.
3. Draw a box, add an optional note and press <kbd>Return</kbd>. Press <kbd>Esc</kbd> to cancel.

::visual[annotate-video]

## Finish

Press <kbd>⌃⌥S</kbd> or choose **Stop Recording**. Open **Show Recordings** to find the file, or [review and share a clip](/docs/reviewing/).`,
      },
      ko: {
        title: "녹화와 장면 메모",
        summary: "보여 줄 범위를 고르세요. 문제가 순식간에 지나가도 최대 5초 전까지 돌아가 표시할 수 있습니다.",
        markdown: `## 녹화 범위 고르기

| 보여 줄 화면 | 메뉴 |
|---|---|
| 창 하나 | 윈도우… |
| 한 화면에 있는 같은 앱의 여러 창 | 앱… |
| 직접 그린 사각형 안쪽 | 선택 영역… |
| 한 화면 전체 | 전체 화면… |

화면 전체나 선택 영역에는 알림과 다른 앱도 보일 수 있습니다. 목소리를 빼려면 **마이크**를 끄세요. Mac에서 재생되는 시스템 소리는 따로 녹음하지 않습니다.

## 장면에 메모 남기기 {#annotations}

1. 녹화 중 <kbd>⌃⌥A</kbd>를 누르거나 **이 장면에 메모…**를 고르세요. 화면이 멈춰도 켜 둔 마이크는 계속 녹음합니다.
2. 그리기 전에 <kbd>←</kbd> 또는 <kbd>→</kbd>로 원하는 장면을 찾으세요.
3. 네모를 그리고 필요하면 메모를 쓰세요. <kbd>Return</kbd>으로 저장하거나 <kbd>Esc</kbd>로 취소하세요.

::visual[annotate-video]

## 녹화 끝내기

<kbd>⌃⌥S</kbd>를 누르거나 **녹화 중지**를 고르세요. **녹화 폴더 열기**에서 파일을 찾거나 [필요한 부분만 저장](/ko/docs/reviewing/)할 수 있습니다.`,
      },
    },
    {
      slug: "reviewing",
      group: "workflow",
      keywords: "review playback trim save share audio compare agent 재생 검토 저장 공유 구간 영상 소리 에이전트 비교",
      en: {
        title: "Review and share",
        summary: "Choose Review Recording… for the last recording, or pick an earlier one in Recent Recordings.",
        markdown: `## Find the moment

Choose a note to jump to it. Drag the handles around the part you need. Press <kbd>Space</kbd> to play the selection and use <kbd>←</kbd> or <kbd>→</kbd> to adjust by a tenth of a second.

If you see **Check audio output**, check your Mac’s sound output and choose **Retry**. To review the picture in the meantime, choose **Silent Video** and press <kbd>Space</kbd>. To save with sound, switch back to **Video + Sound**. Press <kbd>Space</kbd> when you’re ready to listen.

## Save a clip {#share}

Choose **Video + Sound**, **Silent Video** or **Audio Only**, then **Save…**. The original stays on your Mac. Play the saved clip once before sending it to check the picture and sound.

::visual[share-video]

## Ask an agent on this Mac

- **Save & Copy Request…** saves the selection and copies a request with its path.
- **Copy Original Review Request** points to the whole recording folder, including notes and activity.

Pasting gives your agent a local path. Check where it processes files. To send a clip to someone on another Mac, attach the saved file.

## Compare a fix {#compare}

Record the same action after a fix. Switch between **At the action** and **Just after** in the sample report. Both previews close on slide 18. After 0.38 seconds, one editor has jumped to slide 1 and the other still shows slide 18.

[Try the comparison](${reportPath("en")}) · [Create a report with the CLI](/docs/cli/#compare)`,
      },
      ko: {
        title: "다시 보기와 공유",
        summary: "메뉴에서 ‘녹화 검토…’를 누르세요. 이전 영상은 ‘최근 녹화’에서 고를 수 있습니다.",
        markdown: `## 장면 찾기

메모를 선택하면 그 장면으로 이동합니다. 양쪽 손잡이로 필요한 구간을 고르세요. <kbd>스페이스</kbd>로 재생하고 <kbd>←</kbd> 또는 <kbd>→</kbd>로 0.1초씩 이동할 수 있습니다.

**소리 출력을 확인하세요**가 뜨면 Mac의 소리 출력 장치를 확인하고 **재시도**를 누르세요. 화면부터 보려면 **무음 영상**을 고르고 <kbd>스페이스</kbd>를 누르세요. 소리까지 저장하려면 **영상과 소리**로 돌아오세요. 미리보기는 일시정지되므로 들을 준비가 되면 <kbd>스페이스</kbd>를 누르세요.

## 필요한 부분만 저장하기 {#share}

**영상과 소리**, **무음 영상**, **소리만** 중 하나를 고르고 **저장…**을 누르세요. 원본은 그대로 남습니다. 보내기 전에 저장한 파일을 한 번 재생해 화면과 소리를 확인하세요.

::visual[share-video]

## 이 Mac의 에이전트에게 맡기기

- **저장 및 검토 요청 복사…**는 선택한 구간을 저장하고 그 경로를 복사합니다.
- **원본 검토 요청 복사**는 메모와 이벤트까지 담긴 녹화 폴더를 가리킵니다.

붙여 넣기 전에 에이전트가 파일을 어디서 처리하는지 확인하세요. 다른 Mac을 쓰는 사람에게는 저장한 파일을 직접 보내세요.

## 수정 전후 비교하기 {#compare}

수정한 뒤 같은 동작을 다시 녹화하세요. 예시 보고서에서 **동작 순간**과 **직후 화면**을 번갈아 보세요. 둘 다 18장에서 미리보기를 닫았는데, 0.38초 뒤 수정 전에는 첫 장으로 돌아가고 수정 후에는 18장에 머뭅니다.

[비교 보고서 열기](${reportPath("ko")}) · [명령어로 보고서 만들기](/ko/docs/cli/#compare)`,
      },
    },
    {
      slug: "cli",
      group: "developer",
      keywords: "cli commands spka start stop status inspect review around moments compare clip silent audio frame recover crop flac json",
      en: {
        title: "CLI Reference",
        summary: "Run the sample from the repository root to see where the same action falls in the original and in a clip.",
        markdown: `::visual[developer-examples]

## Commands

These examples use ${version}. Check your installed build with \`spka --version --json\`. Follow the arguments returned by \`inspect\` and \`review\`. Keep any \`--if-revision\` value when changing the output path.

| Job | Command |
|---|---|
| Start / annotate / stop | \`spka start --pick window\` · \`spka annotate "$ID"\` · \`spka stop "$ID"\` |
| Pin build for a host | \`spka --version --json\` |
| Open a reviewed moment | \`spka open "$ID" --if-revision "$REV" 00:01.958\` |
| Review entire recording | \`spka review "$ID" --all [--flac] --out pages\` |
| Zoom after recording | \`spka review "$ID" --crop pick --all --out focused\` |
| Inspect one moment | \`spka around "$ID" 00:01.958 --out incident\` |
| Narrow export | \`spka clip "$ID" 00:01.550 00:02.600 cut\` · \`spka silent\` · \`spka audio\` · \`spka frame\` |
| Verify a fix | \`spka compare "$BEFORE" "$AFTER" --event closePreview --out pair\` |

## Compare recordings {#compare}

Enter the position of the same action in each recording. Switch between **At the action** and **Just after** in the [sample report](${reportPath("en")}) to compare both recordings at once.

\`\`\`sh
spka compare before.mp4 after.mp4 00:01.958 00:01.420 --out pair &&
open pair/comparison.html
\`\`\`

If \`spka --version --json\` lists \`compare-if-revision\`, omit \`--out pair\` to preview the match. To save it, use the returned \`next\` arguments, replacing only \`NEW_DIR\`. A change to either input stops the save. With \`compare-manifest-revisions\`, check that \`beforeRevision\` and \`afterRevision\` in \`comparison.json\` match the preview in the same order.

## Export a selection {#export}

::visual[explorable-timeline]

- \`spka clip "$ID" START END OUT\` trims video, audio and events, sets the clip start to \`00:00.000\` and removes the original session ID.
- The menu rechecks the input before saving. On the CLI, keep \`inputRevision\` from \`spka inspect "$ID"\` at the start of review. Append \`--if-revision "$REV"\` with that value after the destination of \`frame\`, \`clip\`, \`video\`, \`silent\` or \`audio\`. Reopen a changed input before sharing. Check \`includesAudio\` on the export receipt.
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
        summary: "저장소 최상위 폴더에서 예제를 실행하면 같은 동작이 원본과 잘라낸 영상에서 각각 언제 일어나는지 볼 수 있습니다.",
        markdown: `::visual[developer-examples]

## 작업별 명령

예제는 ${version} 기준입니다. \`spka --version --json\`으로 설치본의 지원 기능을 확인하세요. \`inspect\`와 \`review\`가 돌려준 명령에서 저장 경로를 바꿀 때도 \`--if-revision\` 값은 유지하세요.

| 하려는 일 | 명령 |
|---|---|
| 녹화 시작 · 메모 · 중지 | \`spka start --pick window\` · \`spka annotate "$ID"\` · \`spka stop "$ID"\` |
| 호스트용 빌드 고정 | \`spka --version --json\` |
| 검토한 녹화의 해당 시점 열기 | \`spka open "$ID" --if-revision "$REV" 00:01.958\` |
| 전체 한 번에 검토 | \`spka review "$ID" --all [--flac] --out pages\` |
| 녹화 후 특정 영역 확대 | \`spka review "$ID" --crop pick --all --out focused\` |
| 한 시점 앞뒤 추출 | \`spka around "$ID" 00:01.958 --out incident\` |
| 좁은 범위 발췌 | \`spka clip "$ID" 00:01.550 00:02.600 cut\` · \`spka silent\` · \`spka audio\` · \`spka frame\` |
| 수정 전후 비교 | \`spka compare "$BEFORE" "$AFTER" --event closePreview --out pair\` |

## 비교 보고서 만들기 {#compare}

같은 동작이 각 영상의 몇 분 몇 초에 나오는지 입력하세요. [예시 보고서](${reportPath("ko")})에서 **동작 순간**과 **직후 화면**을 번갈아 누르면 두 영상이 함께 바뀝니다.

\`\`\`sh
spka compare before.mp4 after.mp4 00:01.958 00:01.420 --out pair &&
open pair/comparison.html
\`\`\`

\`spka --version --json\`에 \`compare-if-revision\`이 있으면 \`--out pair\`를 빼고 두 시점을 먼저 확인할 수 있습니다. 결과의 \`next\`에서 \`NEW_DIR\`만 새 폴더 이름으로 바꿔 실행하세요. 한쪽이라도 바뀌면 저장을 중단합니다. \`compare-manifest-revisions\`가 있으면 \`comparison.json\`의 \`beforeRevision\`과 \`afterRevision\`이 미리 본 입력과 순서까지 일치하는지 확인하세요.

## 선택 구간 저장 {#export}

::visual[explorable-timeline]

- \`spka clip "$ID" START END OUT\`은 영상·음성·이벤트를 잘라 구간 시작을 \`00:00.000\`으로 맞추고 원본 세션 ID를 제거합니다.
- 메뉴에서는 저장 전에 원본을 다시 확인합니다. CLI에서는 검토를 시작할 때 \`spka inspect "$ID"\`의 \`inputRevision\`을 \`REV\`에 보관하고 \`frame\`, \`clip\`, \`video\`, \`silent\`, \`audio\`의 저장 경로 뒤에 \`--if-revision "$REV"\`를 붙이세요. 원본이 바뀌면 다시 열어 구간을 확인하세요. 저장 결과의 \`includesAudio\`로 소리 포함 여부를 확인할 수 있습니다.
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
      slug: "host-events",
      group: "developer",
      keywords: "host adapter event pinning stdin eof annotation outcomes requests rust swift state machine",
      en: {
        title: "Host Contract",
        summary: "Attach actions to a recording and match the host’s replies to the changes it reports.",
        markdown: `::visual[explorable-host-state]

## Connect to a recording

${stripH1(repoDocs.hostEvents)}`,
      },
      ko: {
        title: "호스트 연동 규약",
        summary: "녹화 중 앱에서 일어난 동작을 기록하고 요청별로 응답과 적용 결과를 확인합니다.",
        markdown: `::visual[explorable-host-state]

## 실행 파일 고정 (\`spka --version --json\`)

연결할 때 실행 파일과 녹화 폴더(\`home\`), 빌드 지문(\`build\`), 지원 기능(\`capabilities\`)을 고정하세요. 녹화가 끝나면 \`spka inspect SESSION_ID\`의 \`inputRevision\`이 종료 결과와 같은지 확인하세요. \`review-if-revision\`을 지원하면 \`reviewCommand\`에서 \`--all\` 바로 앞에 \`--if-revision\`과 그 값을 넣어 로컬 검토자에게 전달하세요.

## 앱이 종료되면 녹화 중지 (\`--stop-on-stdin-eof\`)

전용 stdin 파이프로 \`spka start --window ID --stop-on-stdin-eof\`를 실행하세요. 정상 종료는 \`spka stop SESSION_ID\`, 호스트 크래시로 파이프가 닫히면 준비 전 취소·준비 후 정상 마무리합니다.

## 이벤트와 메모 결과 (\`annotation-outcomes\`)

\`\`\`json
["event", "SESSION_ID", "change.applied", "{\\"request\\":\\"r7\\",\\"item\\":\\"i3\\",\\"revision\\":\\"v2\\"}"]
\`\`\`

허용 목록의 짧은 불투명 ID만 인자 배열로 보냅니다(16 KiB 이하, 디스크 동기화 후 응답). \`spka annotate\` 요청 결과(\`saved\` / \`cancelled\` / \`failed\` / \`interrupted\`)는 \`spka start\` 스트림에서 \`id\`와 \`request\`로 매칭합니다.`,
      },
    },
    {
      slug: "agent-skill",
      group: "developer",
      keywords: "skill SKILL.md agent claude codex cursor copilot llms.txt",
      en: {
        title: "Agent Skill (SKILL.md)",
        summary: "Give your agent the recording workflow and CLI examples.",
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
      group: "developer",
      keywords: "architecture rust swift lean tla+ proofs ownership design boundaries",
      en: {
        title: "Architecture",
        summary: "The menu and optional hosts use the same commands to record and review local files.",
        markdown: `${stripH1(repoDocs.architecture)}

[Performance tests](Measurements.md) · [Verification](Verification.md)`,
      },
      ko: {
        title: "앱 구조",
        summary: "메뉴와 외부 앱이 같은 명령으로 녹화와 검토를 실행합니다.",
        markdown: `| 구성 요소 | 언어 | 책임 |
|---|---|---|
| \`src/main.rs\`, \`runtime.rs\` | Rust | 인자 파싱, 형제 바이너리 탐색, CLI+도우미 SHA-256 지문 |
| \`src/session.rs\`, \`archive.rs\` | Rust | 디렉터리 배타 락, 업타임 시계, \`.control\` 소켓, 원자적 발행 |
| \`src/review.rs\`, \`evidence.rs\`, \`comparison.rs\` | Rust | 이벤트 인덱스, 구간 내보내기, 수정 전후 비교 보고서 |
| \`native/Capture.swift\`, \`Media.swift\` | Swift | ScreenCaptureKit HEVC(900 kb/s, ≤10 fps), 모노 AAC, WAV/FLAC/MP4 |
| \`native/Annotation.swift\`, \`RangePicker.swift\` | Swift | 메모 창, 5초 미리보기 버퍼, 검토 창과 저장 선택 |
| \`native/Playback.swift\`, \`Track.swift\` | Swift | 소리 재생 상태와 복원, 표시할 구간과 발췌 범위 |
| \`proofs/*.lean\`, \`proofs/*.tla\` | Lean 4 · TLA+ | Rust·Swift 규칙 생성과 녹화, 재생, 저장 순서 검사 |

- 호스트 이벤트는 디스크 동기화 뒤 응답하고, 영상 완료·이름 변경 뒤 마지막에 \`manifest.json\`을 발행합니다.
- 로컬 앱 교체는 임시 폴더에서 엄격한 \`codesign\`과 지정 요구사항을 통과한 뒤 Darwin \`RENAME_SWAP\`으로 원자 교체합니다.\n\n[성능 측정](Measurements.ko.md) · [검증 기록](Verification.md)`,
      },
    },
  ];
}
