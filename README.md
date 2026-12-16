# spkaloud

Mac에서 화면을 보며 말한 내용을 로컬에 저장하고, 불편했던 순간에 메모를 붙인다. macOS 15 이상에서 Rust와 Xcode로 빌드한다.

## 메뉴 막대에서 시작하기

```sh
make
open target/spkaloud.app
```

메뉴 막대의 말풍선 아이콘에서 마이크를 확인한 뒤 대상을 고른다. 장표 사용성 테스트라면 **앱**을 골라 장표를 선택한다. 같은 앱의 다른 프로젝트와 발표자 노트가 담길 수 있다. 청중 화면만 필요하면 **윈도우**를 고른다. 화면 전체와 영역 지정은 범위 안의 다른 앱과 알림도 녹화한다. 영역 지정은 주 화면에서 드래그하고 Esc로 취소한다.

빨간 아이콘과 경과 시간이 뜨면 말하기 시작한다. 작업 중 ⌃⌥M 또는 메뉴의 **북마크 추가**로 메모 시각을 남긴다. ⌃⌥S 또는 **녹화 중지**로 마치고 **최근 녹화 열기**로 확인한다. 녹화 중에만 단축키를 독점 요청한다. 등록이 거절되거나 VoiceOver가 켜져 있을 때는 메뉴를 이용한다. 메뉴의 마이크는 처음에는 켜져 있고 이후 선택을 기억한다. 시스템 소리는 포함하지 않는다. CLI에서는 별도로 --screen-only를 지정한다.

## 조작 기록

macOS 15.2부터 선택 대상을 확인할 수 있으면 처음에 조작 기록 동의를 묻는다. **조작 기록**을 클릭해 켜거나 끈다. 체크는 켜짐, 가로줄은 설정은 켜졌지만 시스템 권한이 필요한 상태다. 이때 **입력 모니터링 권한 필요…**를 눌러 설정을 연다. `spka actions`는 상태만 읽고 `spka actions on`과 `spka actions off`는 다음 녹화 설정을 바꾼다. 동의하고 macOS 입력 모니터링 권한이 있으면 이후 녹화에 자동으로 포함한다. 거절해도 영상과 마이크는 사용할 수 있다.

| 녹화 중 메뉴 | events.jsonl에 남는 정보 |
|---|---|
| 조작 기록 | 포인터, 일부 편집·이동 동작, 1초 단위 타이핑 여부 |
| 포인터만 | 이동과 드래그 표본, 클릭·더블클릭·우클릭, 버튼 놓기, 스크롤 |
| 조작 기록 꺼짐 | 직접 남긴 북마크와 호스트 이벤트만 |

앱과 창에서만 편집 동작을 기록한다. 단일 창 선택 중 같은 앱의 다른 창이 열려 있거나 포커스가 불확실하면 동작을 생략한다. 화면과 영역은 포인터만 기록한다. 자동 이벤트에는 글자, 원시 키 코드, 클립보드 내용, 창 제목을 넣지 않는다. **녹화 영상 자체에는 화면에 보이는 민감한 정보가 그대로 담길 수 있다.** 공유 전 영상과 직접 입력한 메모를 확인한다.

## CLI와 에이전트

```sh
cd target/release
./spka start --pick app
```

대상을 하나만 선택한다. 생략하면 주 화면 전체가 녹화된다.

| 선택 | 의미 |
|---|---|
| --pick app, --pick window, --pick display | 사용자가 macOS 선택기에서 결정 |
| --app NAME | 주 화면의 실행 중인 앱 이름 또는 번들 ID와 정확히 하나가 일치할 때만 시작 |
| --window ID, --display ID | 현재 장치의 창 또는 화면 번호 |
| --region pick, --region 10,20,800,600 | 주 화면에서 직접 선택하거나 왼쪽 위 기준 x,y,폭,높이를 포인트로 지정 |

권한을 허용하고 첫 JSON 줄에 회차 id가 표시된 뒤 시작한다. 선택 취소 시 cancelled가 반환된다. 마이크 없이 쓰려면 start --screen-only를 사용한다. Ctrl+C로 마치고 완료 요약을 기다린다. 다른 터미널에서도 다음 명령을 쓸 수 있다.

```sh
cd target/release
./spka mark "미리보기를 닫으니 편집 위치를 잃었다"
./spka status
./spka stop
./spka latest
./spka list
```

에이전트는 spka mark ID TEXT, spka stop ID처럼 회차를 명시해 다른 녹화를 건드리지 않도록 한다. 아래 ID는 status 또는 list에서 받은 값으로 바꾼다. 녹화 중에만 event가 동작한다. 완료 후 inspect로 사건별 ms를 찾아 frame으로 한 장을 꺼낸다.

```sh
./spka event ID slide '{"id":"intro"}'
./spka inspect ID
./spka frame ID 1200 moment.png
```

기본 위치는 ~/Movies/spkaloud/ID 다. SPKA_HOME으로 변경할 수 있다. recording.mov, events.jsonl, manifest.json을 같은 폴더에 보관한다. 두 실행 파일은 함께 둔다. HEVC 영상 목표 320 kbps와 AAC 음성 48 kbps를 합치면 시간당 약 166 MB이며 실제 용량은 달라진다.

[목표](docs/Goal.md) · [설계와 호스트 계약](docs/Architecture.md) · [검증과 다음 순서](docs/Verification.md) · [원칙](docs/Principles.md)
