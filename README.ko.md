**Mac에서 화면과 목소리를 녹화하고, 내 에이전트에게 문제 전후를 보여 주세요.**

[웹사이트 · 문서](https://spkaloud.stdy.blog/ko/) · [English](README.md) · [설치](#설치) · [CLI](#cli) · [저장 공간](#앱과-녹화-파일-용량) · [MIT](https://github.com/spilist/spkaloud/blob/main/LICENSE)

“18장에서 미리보기를 닫았는데, 왜 첫 장으로 돌아가죠?”

[![미리보기를 닫자 18장에서 첫 장으로 돌아가는 예시](docs/media/review.png)](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/sample/2026-12-17-06-04-46-633/recording.mp4)

[5초 샘플 영상 · 69kB](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/sample/2026-12-17-06-04-46-633/recording.mp4) · [필요한 부분만 보내기](#피드백-검토)

## 설치

macOS 15 이상과 [Apple 명령줄 도구](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/)(macOS 15.2 이상 SDK)가 필요합니다. 도구가 없다면 먼저 `xcode-select --install`을 실행하세요. Apple Developer 가입은 필요 없습니다.

**Homebrew**로 [안정판 0.6.1](https://github.com/spilist/spkaloud/releases/tag/v0.6.1)을 이 Mac에서 빌드합니다. [포뮬러](Formula/spkaloud.rb)를 검토하고 이 포뮬러만 신뢰하세요. `brew trust`가 없는 구버전에서는 해당 줄을 생략합니다.

```sh
brew tap spilist/spkaloud https://github.com/spilist/spkaloud.git
brew trust --formula spilist/spkaloud/spkaloud
brew install spilist/spkaloud/spkaloud
spka --version
spka menu
```

메뉴 막대의 말풍선을 클릭하면 녹화를 시작할 수 있습니다.

<details>
<summary>업데이트, 삭제, 소스 빌드</summary>

업데이트 전에는 앱을 종료하고 `brew upgrade spilist/spkaloud/spkaloud`를 실행하세요. 로컬 임시 서명이라 재빌드하면 macOS가 권한을 다시 물을 수 있습니다. 삭제는 `brew uninstall spilist/spkaloud/spkaloud`입니다. 녹화는 `~/Movies/spkaloud`에 남습니다.

[Rust 1.89 이상](https://rustup.rs/), Git, Make와 첫 빌드용 인터넷 연결이 필요합니다. 실행에 Lean, Java, FFmpeg는 필요 없습니다.

```sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
make install
"$HOME/.local/bin/spka" menu
```

앱은 `~/Applications`에 설치됩니다. CLI를 사용하려면 `~/.local/bin`을 PATH에 추가하세요. 업데이트하려면 앱을 종료하고 `git pull --ff-only`와 `make install`을 실행하세요. 삭제할 때는 앱과 CLI 링크만 지우면 됩니다.

개발할 때는 실행 중인 앱을 종료한 뒤 `make run DEBUG=1`을 실행하세요. 메뉴의 **spkaloud 종료** 아래에 **Dev · Debug**가 표시됩니다. 유효한 Apple Development 인증서가 하나면 `make run`과 `make install` 모두 그 인증서를 사용합니다. 없으면 임시 서명을 사용합니다. 여러 개면 `SIGN_IDENTITY`에 인증서 지문을 지정하거나 임시 서명용 `-`를 지정하세요. 로그인 키체인이 잠겨 있으면 Mac에서 직접 잠금을 해제하세요. 임시 서명에서 전환할 때는 권한을 다시 요청할 수 있습니다. 이미 인증서로 서명된 앱과 호환되지 않는 업데이트는 교체 전에 중단됩니다. 진단 기록을 끄려면 종료 후 `make run`을 실행하세요.

</details>

## 앱과 녹화 파일 용량

Homebrew로 설치한 spkaloud 0.6.1은 약 2.2 MB입니다.

| 녹화 시간 | MP4 용량 |
|---|---:|
| 1분 | 5.7 MB |
| 10분 | 55.2 MB |
| 30분 | 약 166 MB |
| 1시간 | 약 331 MB |

2560 × 1440 화면에서 글을 스크롤하며 소리와 함께 녹화했습니다. 30분과 1시간은 10분 녹화를 기준으로 한 예상치입니다. 화면 변화와 해상도, 소리에 따라 용량이 달라집니다.

## 첫 녹화

1. 메뉴 막대의 말풍선을 클릭하세요. 목소리를 담으려면 **마이크**를 켭니다.
2. **윈도우…** 메뉴에서 보여 줄 창을 고르세요. 타이머가 시작되면 문제를 재현하면서 기대한 동작을 말하세요.
3. **⌃⌥S**로 중지하세요. 녹화는 `~/Movies/spkaloud`에 저장됩니다.

[![윈도우 선택, 설명, 녹화 중지, 다시 보기](docs/media/guide-ko.png)](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-ko.mp4)

문제 장면이 지나갔다면 녹화 중 **⌃⌥A**를 누르세요. 그리기 전에 **←** 또는 **→**로 최대 5초 전까지 돌아갈 수 있습니다. 네모를 그린 뒤 **Return**으로 저장하거나 **Esc**로 취소하세요.

<details>
<summary>권한, 녹화 범위와 단축키</summary>

[12초 사용 안내 · 무음](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-ko.mp4) · 창 하나는 `윈도우…`, 같은 화면에서 여러 창을 오갈 때는 `앱…`을 고릅니다. `선택 영역…`은 드래그하고 Esc로 취소합니다. **⌃⌥S** 또는 메뉴로 중지합니다.

메뉴 막대가 숨겨져도 윈도우 하나를 녹화하거나 다른 앱을 녹화한다고 확인된 경우에는 작은 표시창으로 시간과 사용 가능한 단축키를 보여 줍니다. 전체 화면이나 선택 영역을 녹화하면 표시창까지 찍힐 수 있어 메뉴 막대에만 표시합니다.

메모가 저장되면 메뉴 막대에 잠깐 체크 표시가 뜹니다. 검토할 때 주황색 네모를 누르거나 **메모** 목록에서 원하는 장면을 고르세요. 여러 메모가 겹쳐도 각각 선택할 수 있습니다. 5초 되감기 버튼을 누르면 선택한 구간 안에서 직전 상황을 재생합니다. 세로 막대에 포인터를 올리면 외부 앱이 보낸 이벤트 이름이 보입니다. 함께 보내려면 저장 형식에 **이벤트**가 포함된 항목을 고르세요. 이벤트에는 메모와 조작 기록, 외부 앱이 보낸 데이터가 들어갑니다. 자동 조작 기록을 꺼도 직접 저장한 메모는 남습니다.

### 처음 뜨는 권한 창

![화면만 필수입니다. 말하려면 마이크, 클릭 기록에는 입력 모니터링을 허용하세요.](docs/media/permissions-ko.png)

macOS와 앱의 안내를 간략히 그렸습니다. 요청이 뜨지 않으면 **시스템 설정 → 개인정보 보호 및 보안**에서 확인하세요. 영역 설정 중에도 macOS 기록 표시가 뜰 수 있습니다. **빨간 타이머**가 녹화 시작 신호입니다.

- **목소리** · 마이크를 켜면 메뉴 아이콘이 입력 크기에 반응합니다. 기기 소리는 담지 않습니다. 메뉴에서 녹화하는 동안 마이크 입력이 30초간 아주 작거나 저장 공간이 256MiB 미만이면 경고가 표시됩니다. 동작 줄이기가 켜져 있거나 CLI에서 시작한 녹화는 고정 아이콘입니다.
- **조작 기록** · macOS 15.2 이상에서 선택할 수 있습니다. 클릭과 스크롤, 앱·윈도우에서는 일부 편집 명령과 타이핑 여부도 기록합니다. 자동 조작 기록에는 입력한 글자나 클립보드 내용이 남지 않습니다. 영상에는 다른 문서와 알림이 보일 수 있습니다.

개발판과 설치판의 입력 모니터링 권한은 별개입니다. 같은 번들 ID를 쓰는 다른 빌드가 있으면 그 복사본이 권한 항목을 가질 수 있으므로 오래된 복사본을 제거하거나 등록 해제하세요. **조작 기록** 메뉴에서 **이 앱에 권한 요청…** 항목을 선택하세요. 요청이 뜨지 않으면 메뉴가 아직 권한이 없다는 안내를 보여 주고 그 실행에서는 재시도를 숨깁니다. **Finder에서 이 앱 보기**로 현재 앱을 찾고 시스템 설정에서 해당 앱을 허용한 뒤 다시 실행하세요. 이전 복사본이 권한 항목을 계속 잡고 있으면 `tccutil reset ListenEvent com.spilist.spkaloud`로 이 앱의 항목만 초기화하세요. 녹화 중 `spka status`의 `input`이 `off`면 해당 녹화에는 조작이 기록되지 않습니다.

</details>

## 피드백 검토

**녹화 검토…** 메뉴를 열고 양쪽 손잡이로 보낼 구간을 고르세요. **스페이스**로 확인한 뒤 **영상과 소리** 또는 **무음 영상**을 골라 **저장…** 버튼을 누르세요. 원본은 그대로 남습니다.

**이 Mac의 에이전트에게 맡기려면** 선택한 부분은 **저장 및 검토 요청 복사…**, 전체 녹화와 이벤트는 **원본 검토 요청 복사**를 누르세요. 요청문과 로컬 경로가 복사됩니다. 붙여 넣기 전에 에이전트가 파일을 어디서 처리하는지 확인하세요.

<details>
<summary>다시 듣기와 구간 선택</summary>

**최근 녹화**에는 미리보기, 길이와 MP4 용량이 표시됩니다. ⌥를 누른 채 항목을 선택하면 원본 검토 요청을 복사합니다. 검토 창에서는 타임라인에 포인터를 올려 미리 보고, 두 손가락으로 확대하거나 좌우로 스크롤하세요. **전체 선택**을 누르면 지금 보고 있는 시각을 유지한 채 확대가 풀립니다.

![현재 00:02.000, 선택 00:00.900 – 00:03.600, 길이 2.7초](docs/media/controls-ko.png)

**남은 소리**를 누르면 선택 구간에서 아직 재생하지 않은 첫 소리부터 이어집니다. 중간에 쉬는 시간도 그대로 들립니다. 파형 아래 밑줄은 소리를 켜고 재생한 구간입니다. 재생할 수 없는 소리는 남은 시간에서 빼고 따로 표시합니다. **녹음 누락**을 누르면 빨간색으로 표시된 누락 지점으로 이동합니다.

메뉴에서 같은 녹화를 다시 열면 재생 위치와 확대 상태, 선택 구간, 저장 형식이 복원됩니다. 재생은 멈춘 상태로 시작합니다. 마지막으로 검토한 녹화 한 건의 상태만 앱을 종료할 때까지 메모리에 남습니다.

1. 파란 점을 눌러 조작 시점으로 이동하고 양쪽 손잡이로 구간을 고릅니다. 스페이스로 반복 재생하고 방향키로 0.1초씩 움직입니다. I와 O는 시작과 끝을 정합니다.
2. 목소리를 빼려면 **무음 영상**을 고르세요. **영상·소리·이벤트**를 선택하면 마이크 소리와 함께 메모, 조작 기록, 외부 앱이 보낸 데이터가 저장됩니다. 녹화마다 가능한 형식만 표시됩니다.
3. **저장 및 검토 요청 복사…** 후 같은 Mac의 에이전트에 붙여 넣으세요. 이벤트는 별도로 선택해야 포함됩니다. 조작 기록을 꺼 둔 녹화에도 메모와 외부 앱 데이터가 있을 수 있습니다.

외부에 공유할 때는 영상과 음성을 먼저 확인하세요. [OpenAI 동영상 이해](https://help.openai.com/en/articles/20001708-analyze-uploaded-videos-with-video-understanding)를 지원하는 클라이언트에 MP4를 첨부할 수 있습니다. 음성 전달은 모델과 클라이언트에 따라 다릅니다. HEVC를 읽지 못하면 H.264 사본을 사용하세요.

</details>

## CLI

설치 후 저장소 최상위 폴더에서 실행하세요. 화면과 음성을 합성한 5초 예제라 녹화 권한이 필요 없습니다.

```sh
(
  export SPKA_HOME="$PWD/docs/sample"
  spka clip latest 00:01.550 00:02.600 cut &&
  spka compare latest ./cut --event closePreview --out pair &&
  open pair/comparison.html
)
```

미리보기를 닫는 시점은 원본에서 **00:01.958**, 잘라낸 영상에서 **00:00.408**입니다. 수정 전후를 비교하려면 같은 동작을 다시 녹화해 두 번째 입력으로 지정하세요.

[원본의 주요 장면 보기](docs/media/overview.png)

<details>
<summary>검토, 내보내기, 외부 앱 연동 명령어</summary>

**내 녹화 검토** · 사용자가 지정한 회차를 우선하세요. `spka inspect latest`는 가장 최근 완료본의 ID, 영상·이벤트 경로, 음량 최고치, 조작 집계와 점검 사항을 JSON 한 줄로 반환합니다. 이후에는 해당 ID를 고정하세요. `events ID 시작 끝`은 밀리초 단위로 시작을 포함하고 끝을 제외합니다. `frame`은 기존 파일을 덮어쓰지 않습니다. 새 녹화나 외부 전송은 요청이 있을 때만 합니다.

| 같은 회차에서 찾기 | 명령 |
|---|---|
| 검토 창에서 해당 시점 열기 | `spka open "$ID" 00:01.958` |
| 허용한 구간 안에서만 앞뒤 확인 | `spka around "$ID" 00:01.958 00:01.900 00:02.100` |
| 짧은 변화와 조작이 모인 시점 찾기 | `spka moments "$ID" 0:01 0:04` |
| 앞뒤 화면, 소리와 조작 요약 추출 | `spka around "$ID" 00:01.958 --out evidence` |
| 수정 전후 같은 동작의 시각 맞추기 | `spka compare "$BEFORE" "$AFTER" 00:01.958 00:02.430 --out pair` |
| 두 녹화에서 같은 외부 앱 이벤트 찾기 | `spka compare "$BEFORE" "$AFTER" --event request.sent` |
| 소리와 이벤트 제외 | `spka silent "$ID" 00:01 00:03 cut.mp4` |
| 화면 변화, 조작 수, 음량을 최대 12개 구간으로 요약 | `spka overview "$ID" sheet.png` |
| 음성만 듣기 | `spka audio "$ID" 0:01 0:04 voice.wav` |
| 고른 로컬 어댑터로 전사하기 | `spka transcribe "$ID" 0:01 0:04 --adapter /absolute/path` |
| 영상과 시작 시각을 0으로 맞춘 이벤트 | `spka clip "$ID" 0:01 0:04 excerpt` |

`spka events ./excerpt`로 발췌 시작 시각에 맞춘 이벤트를 읽습니다. 영상 경로만 지정하면 같은 폴더의 다른 파일은 읽지 않습니다. [명령 설계](docs/CommandDesign.md)

**검토한 원본 확인** · 메뉴에서는 저장 전에 원본이 바뀌었는지 자동으로 확인합니다. CLI에서는 검토를 시작할 때 `spka inspect "$ID"`의 `inputRevision` 값을 `REV`에 보관하세요. `frame`, `video`, `silent`, `audio`, `clip`의 저장 경로 뒤에 `--if-revision "$REV"`를 붙이면 같은 검사를 합니다. `compare`는 두 입력 뒤에 `--if-revision BEFORE_REV AFTER_REV`를 넣거나, `--out`을 생략해 미리 본 뒤 결과의 `next`에서 `NEW_DIR`만 새 폴더 이름으로 바꿔 실행하세요. 원본이 바뀌면 다시 열어 구간을 확인하세요. 저장 결과의 `includesAudio`로 소리 포함 여부를 확인하세요. 녹화 폴더에 마이크를 켰다는 기록이 없으면 영상에서 소리를 제외합니다.

**화면이 멈춰 있을 때 한 말 찾기** · 재생 창의 **소리** 메뉴에서 시간을 고르면 저장 범위를 유지한 채 재생 위치만 이동합니다. `spka moments "$ID"`의 `soundMs`에도 소리가 감지된 구간이 밀리초 단위로 나옵니다. 잡음이 포함되거나 작은 목소리가 빠질 수 있습니다. null이면 쓸 수 있는 음량 측정값이 없습니다. 녹음이 누락된 시각은 `captureGapsMs`에서 확인하세요. 이 값이 null이면 누락 시각을 알 수 없습니다.

**긴 녹화 검토** · `spka review "$ID" --out pages`로 시간 표시가 있는 화면판과 같은 구간의 음성(있는 경우)을 받습니다. 주황색 네모 옆 숫자는 해당 구간의 메모 수입니다. `annotations` 배열에 담긴 명령으로 각 시점을 확인하고 `next`가 null일 때까지 따라가세요. 한 번에 1분씩, 앞뒤 최대 2초를 함께 제공합니다. `--out` 앞에 시작과 끝을 지정하면 모든 페이지가 그 안에 머뭅니다. `--out`을 생략하면 파일을 쓰지 않습니다. `moments`는 해당 구간의 메모 전부와 자동 후보 최대 24개를 보여 주고, 기본 탐색 범위에서 빠진 구간은 `outsideDefaultWindowsMs`로 알려 줍니다.

**이어서 검토하기** · 마지막 `page.json`에서 범위(`rangeMs`)와 다음 시작 시각(`nextAtMs`)을 확인하세요. 예를 들어 `spka review "$ID" --at 60000 --out pages`로 이어갑니다. 처음 지정한 범위가 있다면 `--at` 앞에 그대로 넣으세요. null이면 파일 생성이 끝났다는 뜻입니다. 실제로 듣고 본 구간은 따로 확인하세요.

**한 번에 검토하기** · `spka review "$ID" --all --out pages`를 실행하면 페이지마다 JSON 한 줄이 나옵니다. 출력에 메모 원문(`userNotes`)이 포함되니 비공개로 다루세요. [연결한 앱](docs/HostEvents.md)에서 요청을 보냈다면 마지막 줄의 `hostReport`에서 답글·적용·확인을 구분하고 실제 화면과 대조하세요. 두 항목 모두 페이지 파일에는 저장하지 않습니다.

`timeline`에서 같은 열의 화면·조작·소리를 함께 보세요. 화면 변화가 없어도 소리가 감지된 구간은 `audioWithoutIndexedChangeMs`에 표시됩니다. × 뒤의 숫자는 같은 화면을 합친 표본 수입니다. 검토용 음성은 기본적으로 최대 16kHz 모노 WAV입니다. 받는 도구가 FLAC을 읽을 수 있으면 `spka review "$ID" --all --flac --out pages`로 같은 음성을 무손실 압축하세요. 말과 말 사이의 쉼도 유지됩니다. 앞뒤 문맥을 포함해 4.608초보다 짧은 페이지는 WAV로 저장됩니다. 각 결과의 `audio`에서 파일 경로를 확인하세요. `paddedMs`와 `captureGapsMs`에서 소리가 빠진 구간을 확인하세요. 원래 샘플링 주파수로 들으려면 `spka audio`를 쓰세요.

**필요할 때 로컬에서 전사하기** · `spka transcribe "$ID" 0:01 0:04 --adapter /absolute/path`는 녹화·클립·영상·오디오 파일을 비공개 임시 폴더의 16kHz 모노 PCM16 음성으로 바꾸고 `--adapter` 또는 `SPKA_ASR`로 고른 로컬 실행 파일에 넘깁니다. 어댑터는 `status`, `prepare`, `run`을 받습니다. `status`는 모델이 없으면 종료 코드 42를 내고, `prepare`는 사용자가 요청할 때만 실행됩니다. `run`은 표준 입력으로 JSON 객체 하나를 받고 `ms`, `until`, `text`, 선택적 `digest`가 담긴 JSON 줄을 출력합니다. spka는 순서·겹침·답변 경계·캐시 digest를 검증하고 시각을 원본 녹화 기준으로 되돌립니다. 호스트는 `--job-stdin`으로 답변 경계와 캐시 digest를 보내고 최종 결과 전에 검증된 구간 줄을 받아 이어서 처리할 수 있습니다. 모델 선택과 다운로드, 네트워크 정책은 선택한 실행 파일의 몫입니다. 기본 모델은 없고 녹화와 검토는 어댑터 없이도 동작합니다. 전체 규약은 `spka transcribe --help`에 있습니다.

**녹화 후 한 영역만 확대하기** · `spka review "$ID" --crop pick --all --out focused`를 실행하고 녹화 화면 위에서 드래그하세요. Esc로 취소합니다. 창을 옮겨도 선택 영역은 고정됩니다. 원본과 음성, 이벤트 기록은 그대로 남으니 공유 전에 따로 확인하세요.

**메모 시각이 가물가물하면** · `spka around "$ID" 03:25`처럼 조회하세요. 주변 메모마다 `annotations`에 표시한 순간을 다시 보는 `exact`와 메모 전후 최대 1분씩 보는 `context` 명령이 나옵니다. `NEW_DIR`은 새 폴더 이름으로 바꾸세요. 조작 기록이 꺼져 있을 때 단축키를 눌렀다는 메모는 작성자의 진술로만 확인할 수 있습니다.

녹화마다 빈 폴더에서 시작하세요. 보관함 녹화는 `page.json`의 `source.id`로 이어갈 수 있습니다. 외부 파일은 원본 경로를 따로 보관하세요. 같은 명령을 반복하면 기존 결과를 검증하고 재사용합니다(`reused: true`). 화면 구성이나 동작 요약이 달라지거나 CLI 또는 렌더링 도우미가 바뀌면 새 하위 폴더에 저장합니다. `page.json`의 `rendererBuild`를 `spka --version --json`의 `build`와 대조할 수 있습니다. 영상이 바뀌거나 결과 파일이 손상됐다면 다른 출력 폴더를 지정하세요.

`next` 배열을 그대로 spka 인자로 사용할 수 있습니다. `coverage`에서 로그의 유무와 손상을 확인하세요. 조작 수가 null이면 측정값이 없다는 뜻입니다. `open`은 전체 자료를 열고 창을 닫을 때까지 기다립니다. 일부만 전달하려면 발췌본을 사용하세요.

`moments`는 직접 표시한 시점을 우선합니다. `annotation`의 `rect`는 왼쪽 위를 기준으로 한 x, y, 너비, 높이의 비율입니다. 해당 시각에 `spka around "$ID" 00:01.250 --out detail`을 실행하면 원본 프레임과 함께 그 시각에 표시한 모든 영역을 저장 순서대로 `region-1.png`, `region-2.png` 등으로 저장합니다.

시간은 밀리초 또는 `분:초.밀리초`입니다. 화면 표본은 짧은 변화를 놓칠 수 있습니다. 음량은 발화 여부를 판정하지 않습니다. 외부에 공유하기 전에 영상과 이벤트를 모두 확인하세요.

영상 명령에는 ID 대신 로컬 MP4·MOV 경로를 쓸 수 있습니다. `around`는 보통 앞뒤 최대 1.5초를 봅니다. 메모 시각을 지정하면 표시 직전 최대 5초부터 작성 완료 후 1.5초까지 포함합니다. `--out` 없이 실행하면 필요한 명령을 먼저 알려 줍니다. `compare`의 두 시각은 종류와 JSON 데이터가 모두 일치하는 외부 앱 이벤트가 하나로 확정될 때 생략할 수 있습니다. `comparison.html`을 열면 직접 지정한 두 시각의 화면이 먼저 나옵니다. 공통 동작으로 맞춘 경우 양쪽에 이후 화면이 있으면 그 화면을 먼저 보여줍니다. 각 화면의 + 표시는 해당 녹화의 기준 시각에서 얼마나 지났는지 알려 줍니다.

에이전트에서 이 절차를 쓰려면 [spkaloud 폴더](skills/spkaloud/SKILL.md)를 해당 에이전트의 스킬 디렉터리에 복사하세요. 앱은 스킬을 자동으로 설치하지 않습니다.

[에이전트용 선택 설치 스킬](skills/spkaloud/SKILL.md) · [검토 예시](docs/Reviewing.md) · [샌드박스 실험](docs/Isolation.md)

중단된 회차는 `spka recent`에서 ID를 확인하고 `spka recover "$ID" recovered.mp4`로 재생 가능한 부분을 새 파일에 저장합니다. 읽을 수 있는 조각이 남아 있어야 합니다.

### 녹화와 외부 앱 연결

다른 앱에서 연결할 때는 `spka --version --json`으로 [실행 파일과 녹화 폴더를 확인하세요](docs/HostEvents.md#pin-one-installation). 녹화 후 `spka inspect "$ID"`가 돌려주는 `reviewCommand` 배열을 사용하면 새 셸에서도 같은 녹화를 검토할 수 있습니다.

별도 프로세스에서 `spka start --pick window`를 계속 실행합니다. 준비 응답의 `id`를 셸 변수 `ID`에 한 번만 보관하세요.

| 작업 | 명령 |
|---|---|
| 외부 앱 어댑터 구현 | `spka event --help` · [연동 규약](docs/HostEvents.md) |
| 녹화 중인 장면에 표시 | `spka annotate "$ID"` · [저장과 취소 구분하기](docs/HostEvents.md#follow-a-note) |
| 활성 회차 확인 | `spka status` |
| 화면 전환 기록 | `spka event "$ID" view '{"id":"settings"}'` |
| 해당 회차 종료 | `spka stop "$ID"` |

`spka start`의 기본값은 윈도우 선택과 마이크 켜짐입니다. 음성을 빼려면 `--screen-only`를 추가합니다. 대상은 하나만 지정합니다. 호스트 앱이 종료될 때 녹화도 마치려면 [표준 입력 파이프](docs/HostEvents.md#bind-a-recording-to-the-host-lifetime)와 `--stop-on-stdin-eof`를 사용합니다.

| 옵션 | 범위 |
|---|---|
| `--pick app`, `--pick window`, `--pick display`, `--pick region` | 직접 선택 |
| `--app NAME` | 주 화면에서 이름이나 번들 ID가 정확히 일치하는 앱 하나 |
| `--window ID`, `--display ID`, `--display main` | 특정 창이나 화면 |
| `--region 10,20,800,600` | 주 화면 왼쪽 위 기준 x, y, 폭, 높이. 단위는 포인트 |

회차가 바뀌면 전송을 멈추세요. 응답이 유실돼도 자동 재전송하면 중복될 수 있습니다. ID는 인증 수단이 아닙니다. 저장 위치를 바꿀 때는 모든 프로세스에서 같은 `SPKA_HOME`을 사용합니다.

`spka list`에는 미완성 회차도 나옵니다. `spka latest`는 유효한 최근 녹화를 찾습니다. `spka actions`로 조작 기록 설정을 읽고 `spka actions on` 또는 `off`로 바꿉니다.

</details>

[llms.txt](https://spkaloud.stdy.blog/ko/llms.txt) · [개발과 측정](docs/Measurements.ko.md) · [핵심 원칙(영문)](docs/Principles.md) · [설계(영문)](docs/Architecture.md) · [검증(영문)](docs/Verification.md) · [설계에 참고한 프로젝트](docs/Research.md)
