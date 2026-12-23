export type Locale = "en" | "ko";

export interface JourneyStep {
  name: string;
  instruction: string;
  video: string;
  poster: string;
  docHref: string;
  docLabel: string;
}

export interface DevTab {
  id: string;
  label: string;
  code: string;
}

export interface UiCopy {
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
  };
  install: {
    title: string;
    note: string;
    label: string;
  };
  journey: {
    title: string;
    allDocs: string;
    steps: JourneyStep[];
  };
  boundaries: {
    title: string;
    questions: [string, string][];
  };
  developers: {
    tabs: DevTab[];
  };
  footer: {
    note: string;
  };
}

export const SITE_URL = "https://spkaloud.stdy.blog";
export const REPO_URL = "https://github.com/spilist/spkaloud";
export function reportPath(lang: Locale): string {
  return lang === "ko" ? "/demo/compare/comparison.ko.html" : "/demo/compare/comparison.html";
}

export const INSTALL_CMD = `brew tap spilist/spkaloud https://github.com/spilist/spkaloud.git
brew trust --formula spilist/spkaloud/spkaloud
brew install spilist/spkaloud/spkaloud
spka menu`;

const HOST_CMD = `spka --version --json
spka start --window "$WIN_ID" --screen-only --stop-on-stdin-eof`;

const SAMPLE_CMD = `(
  export SPKA_HOME="$PWD/docs/sample"
  spka clip latest 00:01.550 00:02.600 cut &&
  spka compare latest ./cut --event closePreview --out pair &&
  open pair/comparison.html
)`;

export const UI: Record<Locale, UiCopy> = {
  en: {
    skip: "Skip to main content",
    nav: {
      journey: "How it works",
      boundaries: "Privacy",
      developers: "Developers",
      measurements: "Storage",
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
      titleLine1: "Show the problem.",
      titleLine2: "Say what you expected.",
      sub: "Record your Mac screen and voice together. Share just the part a teammate or AI agent needs.",
      installCta: "Install on Mac",
      docsCta: "How it works",
      meta: ["macOS 15+", "Free", "Saved locally"],
    },
    install: {
      title: "Install on your Mac",
      note: "Run these commands in Terminal with Homebrew and Apple Command Line Tools installed. Look for the speech bubble in the menu bar.",
      label: "Homebrew install",
    },
    journey: {
      title: "How to use spkaloud",
      allDocs: "Browse all docs →",
      steps: [
        {
          name: "Record a window",
          instruction: "Choose Window… in the menu bar. When the timer starts, show the problem and say what you expected.",
          video: "/media/guide-en.mp4",
          poster: "/media/guide-en.png",
          docHref: "/docs/recording/",
          docLabel: "Recording guide",
        },
        {
          name: "Mark a moment",
          instruction: "Press ⌃⌥A. Use the arrow keys to go back up to five seconds, draw a box and press Return.",
          video: "/media/annotate-en.mp4",
          poster: "/media/annotate-en.png",
          docHref: "/docs/recording/#annotations",
          docLabel: "Add a note",
        },
        {
          name: "Find the moment",
          instruction: "Open Review Recording… and click the timeline. Step through the recording with ← and → or press Space to play.",
          video: "/media/review-en.mp4",
          poster: "/media/review-en.png",
          docHref: "/docs/reviewing/",
          docLabel: "Playback controls",
        },
        {
          name: "Send a clip",
          instruction: "Drag the handles to select a range. Choose Silent Video to leave out your voice, then save a copy.",
          video: "/media/share-en.mp4",
          poster: "/media/share-en.png",
          docHref: "/docs/reviewing/#share",
          docLabel: "What gets shared",
        },
        {
          name: "Compare a fix",
          instruction: "Repeat the same action after a change. Compare the two recordings at the action and just afterward.",
          video: "/media/verify-en.mp4",
          poster: "/media/verify-en.png",
          docHref: "/docs/reviewing/#compare",
          docLabel: "Compare recordings",
        },
      ],
    },
    boundaries: {
      title: "Saving and sharing",
      questions: [
        ["Where are my recordings?", "They stay in ~/Movies/spkaloud on your Mac. Choose Show Recordings from the menu bar to open the folder."],
        ["Can I leave out my voice?", "Turn off Microphone before recording or save a Silent Video afterward. The app does not capture system audio."],
        ["Does copying a review request send my files?", "It copies instructions and local paths. The original request points to the recording folder, including event logs. Save a clip first to share less. Check where your agent processes files before pasting."],
      ],
    },
    developers: {
      tabs: [
        {
          id: "sample",
          label: "From the repository root",
          code: SAMPLE_CMD,
        },
        {
          id: "host",
          label: "Record a window from a host app (set WIN_ID first)",
          code: HOST_CMD,
        },
        {
          id: "agent",
          label: "Coding agent",
          code: `curl -s https://spkaloud.stdy.blog/llms.txt
curl -sH "Accept: text/markdown" https://spkaloud.stdy.blog/docs/cli
curl -s https://spkaloud.stdy.blog/docs/cli.json
curl -fsSL https://spkaloud.stdy.blog/SKILL.md`,
        },
      ],
    },
    footer: {
      note: "spkaloud · macOS 15+ · MIT",
    },
  },
  ko: {
    skip: "본문으로 건너뛰기",
    nav: {
      journey: "사용법",
      boundaries: "저장과 공유",
      developers: "개발자",
      measurements: "용량",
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
      titleLine1: "문제가 생긴 순간,",
      titleLine2: "말로 남기세요.",
      sub: "Mac 화면과 목소리를 함께 녹화하세요. 필요한 부분만 골라 동료나 AI 에이전트에게 보낼 수 있습니다.",
      installCta: "Mac에 설치하기",
      docsCta: "사용법 보기",
      meta: ["macOS 15+", "무료", "Mac에 저장"],
    },
    install: {
      title: "Mac에 설치하기",
      note: "Homebrew와 Apple 명령줄 도구를 설치한 뒤 터미널에서 실행하세요. 메뉴 막대에 말풍선이 나타납니다.",
      label: "Homebrew 설치",
    },
    journey: {
      title: "이렇게 사용하세요",
      allDocs: "문서 전체 보기 →",
      steps: [
        {
          name: "창 녹화",
          instruction: "메뉴 막대에서 윈도우…를 고르세요. 타이머가 시작되면 문제를 보여 주며 기대한 동작을 말하세요.",
          video: "/media/guide-ko.mp4",
          poster: "/media/guide-ko.png",
          docHref: "/ko/docs/recording/",
          docLabel: "녹화 방법",
        },
        {
          name: "장면 표시",
          instruction: "⌃⌥A를 누르세요. 화살표로 최대 5초 전까지 돌아가 네모를 그리고 Return을 누르세요.",
          video: "/media/annotate-ko.mp4",
          poster: "/media/annotate-ko.png",
          docHref: "/ko/docs/recording/#annotations",
          docLabel: "메모 남기기",
        },
        {
          name: "다시 보기",
          instruction: "녹화 검토…에서 타임라인을 클릭하세요. ←와 →로 0.1초씩 이동하거나 스페이스로 재생할 수 있습니다.",
          video: "/media/review-ko.mp4",
          poster: "/media/review-ko.png",
          docHref: "/ko/docs/reviewing/",
          docLabel: "장면 찾기",
        },
        {
          name: "일부만 보내기",
          instruction: "양쪽 손잡이로 보낼 구간을 고르세요. 목소리를 빼려면 무음 영상을 선택하고 저장하세요.",
          video: "/media/share-ko.mp4",
          poster: "/media/share-ko.png",
          docHref: "/ko/docs/reviewing/#share",
          docLabel: "저장 형식 고르기",
        },
        {
          name: "수정 전후 비교",
          instruction: "수정 후 같은 동작을 다시 녹화하세요. 두 녹화에서 동작 순간과 직후 화면을 나란히 볼 수 있습니다.",
          video: "/media/verify-ko.mp4",
          poster: "/media/verify-ko.png",
          docHref: "/ko/docs/reviewing/#compare",
          docLabel: "녹화 비교 방법",
        },
      ],
    },
    boundaries: {
      title: "저장과 공유",
      questions: [
        ["녹화는 어디에 저장되나요?", "Mac의 ~/Movies/spkaloud 폴더에 저장됩니다. 메뉴에서 녹화 폴더 열기를 누르세요."],
        ["소리 없이 녹화할 수 있나요?", "시작 전에 마이크를 끄세요. 이미 녹화했다면 무음 영상으로 저장하세요. Mac에서 재생되는 시스템 소리는 따로 녹음하지 않습니다."],
        ["검토 요청을 복사하면 파일도 전송되나요?", "요청문과 이 Mac의 파일 경로만 복사합니다. 원본 요청은 메모와 이벤트가 담긴 폴더를 가리킵니다. 일부만 보이려면 먼저 구간을 저장하세요. 붙여 넣기 전에 에이전트가 파일을 어디서 처리하는지 확인하세요."],
      ],
    },
    developers: {
      tabs: [
        {
          id: "sample",
          label: "저장소에서 샘플 실행",
          code: SAMPLE_CMD,
        },
        {
          id: "host",
          label: "외부 앱에서 윈도우 녹화 시작 (WIN_ID 필요)",
          code: HOST_CMD,
        },
        {
          id: "agent",
          label: "코딩 에이전트",
          code: `curl -s https://spkaloud.stdy.blog/ko/llms.txt
curl -sH "Accept: text/markdown" https://spkaloud.stdy.blog/ko/docs/cli
curl -s https://spkaloud.stdy.blog/docs/cli.json
curl -fsSL https://spkaloud.stdy.blog/SKILL.md`,
        },
      ],
    },
    footer: {
      note: "spkaloud · macOS 15+ · MIT",
    },
  },
};
