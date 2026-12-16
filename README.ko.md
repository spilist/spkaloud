# spkaloud

[English](README.md) · [설치](#설치) · [CLI](#cli) · [성능](#성능) · [MIT](LICENSE)

**Mac에서 쓰던 그대로 작업하며 불편한 점을 말하세요.** 내 에이전트가 화면과 말소리, 조작 시각을 함께 확인할 수 있습니다. 녹화는 Mac에 저장되며 자동으로 전송되지 않습니다.

## 첫 녹화

[![창을 고르고 말하면서 녹화한 뒤 다시 보는 과정](docs/media/guide-ko.gif)](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-ko.mp4)

[12초 사용 안내 영상 · MP4](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-ko.mp4) · 메뉴를 간략히 그린 무음 예시입니다. macOS 권한 창은 환경에 따라 다릅니다.

창 하나는 `윈도우…`, 같은 화면에서 여러 창을 오가는 작업은 `앱…`을 고릅니다. `선택 영역…`은 드래그하고 Esc로 취소합니다. 중지는 **⌃⌥S** 또는 메뉴의 **녹화 중지**를 사용하세요.

### 처음 뜨는 권한 창

![화면은 필수, 마이크는 음성용, 조작 기록은 선택입니다. 시작 막대가 보이면 녹화 시작을 누르세요.](docs/media/permissions-ko.png)

macOS와 앱의 안내를 간략히 그렸습니다. 이미 허용한 창은 생략될 수 있습니다. 막히면 **시스템 설정 → 개인정보 보호 및 보안**에서 화면 기록, 마이크 또는 입력 모니터링을 확인하세요. 처음 영역을 준비할 때는 화면 기록 표시가 먼저 켜질 수 있습니다. **빨간 타이머**가 녹화 시작 신호입니다.

기기 소리는 녹음하지 않습니다. 조작 기록은 입력한 글자와 클립보드 내용을 저장하지 않습니다. 영상에는 알림과 다른 문서가 보일 수 있습니다. 공유 전 영상·음성·이벤트를 확인하세요.

## 피드백이 나온 순간 찾기

![11.8초에 18장에서 미리보기를 닫고 12.2초에 편집기가 1장으로 돌아가는 예시](docs/media/review-ko.png)

> “첫 장으로 돌아가네요”라고 말한 곳을 찾아 직전과 직후의 화면을 비교해 줘. 내가 한 말과 화면에서 확인한 사실을 구분하고, 소리를 듣지 못했다면 알려줘.

[OpenAI 동영상 이해](https://help.openai.com/en/articles/20001708-analyze-uploaded-videos-with-video-understanding)를 지원하는 GPT‑6.3 Astra Work 또는 Codex에 공유 가능한 `recording.mp4`를 첨부할 수 있습니다. 음성 전달은 모델과 클라이언트에 따라 다릅니다. HEVC를 읽지 못하면 H.264 사본을 사용하세요.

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

## CLI

에이전트는 먼저 기존 녹화부터 확인하세요. 새 녹화는 사용자가 요청할 때만 시작합니다. `ID`에는 응답의 문자열을 그대로 사용합니다.

```sh
export PATH="$HOME/.local/bin:$PATH"
spka latest
ID=REPLACE_WITH_RECORDING_ID
spka inspect "$ID"
spka frame "$ID" 11800 before.png
spka frame "$ID" 12200 after.png
```

`inspect`는 첫 줄에 완료 정보, 이후 줄에 사건을 JSON으로 출력합니다. `ms`는 시작 후 밀리초입니다. 파일은 `~/Movies/spkaloud/<ID>/`의 `recording.mp4`, `events.jsonl`, `manifest.json`입니다.

### 녹화와 외부 앱 연결

별도 프로세스에서 `spka start --pick window`를 계속 실행합니다. 준비 응답의 `id`를 한 번만 보관하세요.

```sh
spka status
ID=REPLACE_WITH_LIVE_ID
spka event "$ID" slide '{"id":"intro"}'
spka stop "$ID"
```

`spka start`의 기본값은 윈도우 선택과 마이크 켜짐입니다. 음성을 빼려면 `--screen-only`를 추가합니다. 대상은 하나만 지정합니다.

| 옵션 | 범위 |
|---|---|
| `--pick app`, `--pick window`, `--pick display`, `--pick region` | 직접 선택 |
| `--app NAME` | 주 화면에서 이름이나 번들 ID가 정확히 일치하는 앱 하나 |
| `--window ID`, `--display ID`, `--display main` | 특정 창이나 화면 |
| `--region 10,20,800,600` | 주 화면 왼쪽 위 기준 x, y, 폭, 높이. 단위는 포인트 |

회차가 바뀌면 전송을 멈추세요. 응답이 유실돼도 자동 재전송하면 중복될 수 있습니다. ID는 인증 수단이 아닙니다. 저장 위치를 바꿀 때는 모든 프로세스에서 같은 `SPKA_HOME`을 사용합니다.

`spka list`에는 미완성 회차도 나옵니다. `spka latest`는 유효한 최근 녹화를 찾습니다. `spka actions`로 조작 기록 설정을 읽고 `spka actions on` 또는 `off`로 바꿉니다.

## 성능

**39초에 3.30MB** · 전체 화면과 마이크를 담은 실제 MP4 한 건입니다. 움직임과 해상도에 따라 달라집니다.

| Apple M1 Max에서 측정한 항목 | 결과 |
|---|---:|
| 메뉴 앱, CLI, 도우미, 아이콘 합계 | 1.23MB |
| 대기 중 메뉴의 물리 메모리 부담 | 12.0MiB |
| 2분 합성 녹화 중 세 프로세스의 최대 표본 메모리 | 33.5MiB |
| CLI 상태 조회 중앙값 | 2.84~3.10ms |
| 외부 앱 이벤트 저장 중앙값 | 7.01~7.94ms |

[100회 반복, 녹화 중 CPU와 전력 추정, 15분 분량의 가속 실험](docs/Measurements.ko.md)

## 구현이 보장하는 범위

Rust가 회차·명령·보관을 담당합니다. Swift는 AppKit, ScreenCaptureKit, AVFoundation을 사용합니다. Lean 4에서 두 언어의 실행 규칙을 생성하고 TLA+로 유한 모델의 처리 순서를 검사합니다.

- **대상 선택**에서 영역은 먼저 드래그합니다. 확정한 사각형이 화면 안에 들어와야 합니다.
- **녹화 준비**에는 실제 영상과 요청한 마이크 샘플이 필요합니다. 대화형 준비 확인이 필요한 경우 사용자가 시작을 눌러야 녹화기를 만듭니다.
- **포인터 범위**는 화면과 영역에서 창 정보에 의존하지 않습니다. 앱과 창은 소유 확인이 실패하면 포인터를 제외합니다.
- **자동 편집 명령**은 앱과 윈도우 녹화에서만 허용합니다.
- **완료 판정**에는 양수인 재생 시간과 완료 정보에 기록된 크기에 맞는 비어 있지 않은 파일이 필요합니다. 모델에서는 기록을 저장한 뒤 응답하고 미디어를 확정한 뒤 완료 상태를 공개합니다.

증명 범위는 생성 규칙과 모델에 한정됩니다. OS 권한, 실제 장치 입력, 코드 생성기 자체, 전원 차단 시 내구성은 별도 검증이 필요합니다.

[개발과 측정](docs/Measurements.ko.md) · [핵심 원칙](docs/Principles.md) · [설계](docs/Architecture.md) · [검증](docs/Verification.md)
