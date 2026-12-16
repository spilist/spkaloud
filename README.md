# spkaloud

Mac에서 화면을 보며 말한 내용을 로컬에 저장하고, 불편했던 순간에 메모를 붙인다. macOS 15 이상에서 Rust와 Xcode로 빌드한다.

## 메뉴 막대에서 시작하기

```sh
make
open target/spkaloud.app
```

메뉴 막대의 원 아이콘에서 마이크를 확인한 뒤 대상을 고른다. 장표 사용성 테스트라면 **앱 전체**를 골라 장표를 선택한다. 같은 앱의 다른 프로젝트와 발표자 노트가 담길 수 있다. 청중 화면만 필요하면 **창 하나**를 고른다. 화면 전체와 영역 지정은 범위 안의 다른 앱과 알림도 녹화한다. 영역 지정은 주 화면에서 드래그하고 Esc로 취소한다.

빨간 아이콘과 경과 시간이 뜨면 말하기 시작한다. 작업 중 ⌃⌥M 또는 메뉴의 **순간 표시**로 메모 시각을 남긴다. 단축키가 이미 쓰이고 있으면 메뉴를 이용한다. **녹화 중지** 후 **녹화 폴더 열기**로 결과를 찾는다. 마이크는 기본으로 켜져 있으며 시스템 소리는 포함하지 않는다.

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
