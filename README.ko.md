# spkaloud

[English](README.md) · [설치](#설치) · [CLI](#cli) · [성능](#성능) · [MIT](LICENSE)

**Mac에서 불편한 순간을 만나면 말하면서 ⌃⌥M을 누르세요.** 녹화를 처음부터 돌려보지 않고도 그때의 화면과 메모를 꺼낼 수 있습니다.

메뉴 막대 앱과 Rust CLI를 합쳐 **1.27MB**입니다. 화면과 마이크 음성, 시각이 찍힌 조작 기록은 내 Mac에 남습니다. 계정이나 서버, 구독이 필요 없습니다.

[![창을 고르고 말하면서 녹화한 뒤 북마크를 남기고 다시 보는 과정](docs/media/guide-ko.gif)](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-ko.mp4)

[12초 사용 안내 영상 · MP4](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-ko.mp4) · 메뉴를 간략히 그린 무음 예시입니다. macOS 권한 창은 환경에 따라 다릅니다.

## 설치

**macOS 15 이상**에서 소스를 직접 빌드합니다. 조작 기록은 macOS 15.2부터 지원합니다.

| 필요한 것 | 확인하는 명령 |
|---|---|
| macOS 15.2 이상 SDK가 있는 [Apple Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/) 또는 Xcode | `xcode-select -p`, `xcrun --sdk macosx --show-sdk-version` |
| [Rust](https://rustup.rs/) 1.89 이상과 Cargo | `rustc --version`, `cargo --version` |
| Git, Make, 첫 빌드에 쓸 인터넷 연결 | `git --version`, `make --version` |

Apple 개발 도구가 없다면 `xcode-select --install`로 먼저 설치하세요. Rust를 설치한 뒤에는 새 터미널을 엽니다. Lean으로 생성한 코드가 리포에 포함되어 있어 설치할 때 Lean, Java, FFmpeg는 필요 없습니다.

```sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
make install
open "$HOME/Applications/spkaloud.app"
```

![터미널에서 설치한 뒤 메뉴 막대의 말풍선을 찾는 방법](docs/media/install-ko.png)

화면 위 **메뉴 막대의 말풍선**을 찾으세요. Dock에는 창이 뜨지 않습니다. 앱은 `~/Applications`에 설치되고 `~/.local/bin/spka`는 앱 안의 CLI를 가리킵니다. 내 Mac에서 임시 서명하므로 sudo나 Apple 개발자 계정이 필요 없습니다.

<details>
<summary>업데이트, 서명, 삭제</summary>

앱을 종료하고 리포에서 `git pull --ff-only`와 `make install`을 다시 실행합니다. 임시 서명으로 재빌드하면 macOS가 권한을 다시 물을 수 있습니다. 키체인에 개발자 인증서가 있다면 처음부터 같은 인증서로 `make install SIGN_IDENTITY="Apple Development"`를 사용하세요. 앱의 위치를 옮기면 CLI 링크도 바꿔야 합니다.

삭제하려면 앱을 종료하고 CLI 링크를 지운 뒤 앱을 휴지통으로 옮기세요. 녹화 파일은 `~/Movies/spkaloud`에 남습니다.

</details>

## 첫 녹화

1. 말풍선을 누르고 **마이크**를 확인하세요. 창 하나만 담으려면 `윈도우…`, 같은 화면에서 같은 앱의 여러 창을 따라가려면 `앱…`을 고릅니다. `선택 영역…`을 누르면 원하는 화면에서 바로 드래그할 수 있습니다. Esc로 취소합니다.
2. 원하는 권한을 허용하세요. 시작 막대가 보이면 macOS 안내를 확인한 뒤 **녹화 시작**을 누릅니다. 빨간 아이콘과 경과 시간이 뜨면 말하세요.
3. 불편한 순간에 `⌃⌥M`으로 북마크를 남기고 `⌃⌥S`로 녹화를 마칩니다. 단축키가 안 되면 메뉴를 쓰세요. **최근 녹화 열기**로 영상을 보고 아래 CLI로 북마크 시각을 찾을 수 있습니다.

처음 영역을 준비할 때는 선택한 범위에서 마이크 없이 스트림을 잠시 열고 받은 프레임을 버립니다. 녹화 전에도 macOS의 화면 사용 표시가 보일 수 있습니다. 대화형 선택 중 마이크를 새로 허용할 때도 시작 막대가 뜹니다. 같은 권한으로 다시 녹화하면 보통 곧장 시작합니다. 시스템 소리는 녹음하지 않습니다.

**공유 전 확인하세요.** 전체 화면이나 영역에는 다른 앱과 알림이, 앱 녹화에는 다른 문서가 담길 수 있습니다. 선택 기능인 **조작 기록**은 입력 모니터링 권한을 사용합니다. 포인터 동작을 남기고, 앱과 윈도우에서는 일부 편집 명령과 타이핑 여부도 기록합니다. 자동 이벤트에는 글자, 원시 키 코드, 클립보드 내용을 저장하지 않습니다. **영상에는 민감한 정보가 그대로 보일 수 있습니다.** 메모와 연결한 앱에서 보낸 이벤트도 함께 확인하세요.

## 북마크로 피드백 찾기

말을 멈추지 않고 “방금 여기”를 표시하려면 `⌃⌥M`을 누르세요. `events.jsonl`에 녹화 시작부터 지난 밀리초와 함께 `mark`가 남습니다. 영상은 그대로 이어집니다. 에이전트에 “북마크 앞뒤 5초를 보고, 내가 한 말과 화면에서 일어난 일을 구분해 줘”라고 요청할 수 있습니다.

[OpenAI 동영상 이해](https://help.openai.com/en/articles/20001708-analyze-uploaded-videos-with-video-understanding)를 지원하는 GPT‑6.3 Astra Work 또는 Codex에서는 공유 가능한 MP4나 WebM을 첨부하세요. 앱은 MOV로 저장합니다. 업로드에 MP4가 필요하면 QuickTime 호환 영상을 변환할 수 있는 도구로 사본을 만들고 말소리와 화면이 맞는지 확인하세요. 음성 전달은 모델과 클라이언트에 따라 달라집니다. 시각이 적힌 답변만으로 음성을 들었다고 판단할 수 없습니다.

## CLI

메뉴만으로 녹화할 수 있습니다. 아래는 내 에이전트나 스크립트가 녹화를 제어하고 필요한 순간을 찾을 때 쓰는 명령입니다.

```sh
export PATH="$HOME/.local/bin:$PATH"
spka start --pick window
```

녹화를 시작한 터미널은 열어 두세요. 다른 터미널에서 아래 명령을 실행합니다. `ID`에는 `spka status`가 돌려준 녹화 ID를 넣으세요.

```sh
export PATH="$HOME/.local/bin:$PATH"
spka status
ID=REPLACE_WITH_RECORDING_ID
spka mark "$ID" "미리보기를 닫으니 편집 위치를 잃었다"
spka stop "$ID"
spka inspect "$ID"
```

아래 1200 자리에 북마크의 `ms` 값을 넣으면 그 순간의 화면을 꺼냅니다.

```sh
spka frame "$ID" 1200 moment.png
```

폴더명은 녹화 시작 현지 시각입니다(예: `2026-12-17-09-30-05-123`). 회차별로 `~/Movies/spkaloud/` 아래에 영상 `recording.mov`, 기록 `events.jsonl`, 완료 정보 `manifest.json`이 저장됩니다. 위치를 바꾸려면 모든 프로세스에 같은 `SPKA_HOME`을 지정하세요.

<details>
<summary>대상 선택과 외부 앱·에이전트 연결</summary>

`spka start`의 기본값은 윈도우 선택과 마이크 켜짐입니다. 음성을 빼려면 `--screen-only`를 추가합니다. 대상은 하나만 지정합니다.

| 옵션 | 범위 |
|---|---|
| `--pick app`, `--pick window`, `--pick display`, `--pick region` | 직접 선택 |
| `--app NAME` | 주 화면에서 이름이나 번들 ID가 정확히 일치하는 앱 하나 |
| `--window ID`, `--display ID`, `--display main` | 특정 창이나 화면 |
| `--region 10,20,800,600` | 주 화면 왼쪽 위 기준 x, y, 폭, 높이. 단위는 포인트 |

외부 앱에서 `spka event "$ID" slide '{"id":"intro"}'`로 장 전환을 기록할 수 있습니다. 연결할 때 녹화 ID를 한 번만 읽고, 회차가 바뀌면 전송을 중단하세요. ID는 이전 회차에 대한 명령을 구분하는 용도입니다. 같은 macOS 계정의 프로세스는 신뢰합니다. 시각은 수신 기준이며 재전송 시 중복될 수 있습니다.

`spka list`에는 미완성 회차도 나옵니다. `spka latest`는 유효한 최근 녹화를 찾습니다. `spka actions`로 조작 기록 설정을 읽고 `spka actions on` 또는 `off`로 바꿉니다.

</details>

## 성능

**실사용 97초에 5.72MB**였습니다. 1440 × 930 전체 화면에서 문서를 스크롤하며 마이크로 설명한 한 건으로, 분당 약 3.53MB입니다. 화면 움직임에 따라 달라집니다.

Apple M1 Max, macOS 27.0.1, arm64 로컬 빌드에서 측정했습니다. [측정 방법과 한계](docs/Measurements.ko.md)

| 항목 | 실측값 |
|---|---:|
| 앱, CLI, 녹화 도우미, 아이콘을 합친 설치 크기 | **1.27MB** |
| 대기 중 메뉴 프로세스의 상주 메모리 중앙값 | **45.1MiB** |
| CLI 실행을 포함한 상태 조회 | 중앙값 **3.29ms** |
| CLI 실행과 디스크 동기화를 포함한 북마크 저장 | 중앙값 **7.96ms** |
| 640 × 360 합성 영상 5초, HEVC + AAC | **164kB**, 누락 0프레임 |

CLI는 명령별로 50번 실행했습니다. 대기 메모리는 이전 기준 빌드에서 측정했습니다. 화면의 복잡도와 해상도, 기기 부하에 따라 결과가 달라집니다. 짧은 예시로 장시간 녹화 용량을 예측할 수는 없습니다.

## 구현이 보장하는 범위

Rust가 회차·명령·보관을 담당합니다. Swift는 AppKit, ScreenCaptureKit, AVFoundation을 사용합니다. Lean 4에서 두 언어의 실행 규칙을 생성하고 TLA+로 유한 모델의 처리 순서를 검사합니다.

- **대상 선택**에서 영역은 먼저 드래그합니다. 확정한 사각형이 화면 안에 들어와야 합니다.
- **녹화 준비**에는 실제 영상과 요청한 마이크 샘플이 필요합니다. 대화형 준비 확인이 필요한 경우 사용자가 시작을 눌러야 녹화기를 만듭니다.
- **포인터 범위**는 화면과 영역에서 창 정보에 의존하지 않습니다. 앱과 창은 소유 확인이 실패하면 포인터를 제외합니다.
- **자동 편집 명령**은 앱과 윈도우 녹화에서만 허용합니다.
- **완료 판정**에는 양수인 재생 시간과 완료 정보에 기록된 크기에 맞는 비어 있지 않은 파일이 필요합니다. 모델에서는 기록을 저장한 뒤 응답하고 미디어를 확정한 뒤 완료 상태를 공개합니다.

증명 범위는 생성 규칙과 모델에 한정됩니다. OS 권한, 실제 장치 입력, 코드 생성기 자체, 전원 차단 시 내구성은 별도 검증이 필요합니다.

[개발과 측정](docs/Measurements.ko.md) · [핵심 원칙](docs/Principles.md) · [설계](docs/Architecture.md) · [검증](docs/Verification.md)
