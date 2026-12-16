# spkaloud

Mac에서 화면을 보며 말한 내용을 로컬에 저장하고, 불편했던 순간에 메모를 붙인다. macOS 15 이상에서 Rust와 Xcode로 빌드한다.

**현재는 주 화면 전체와 마이크가 녹화된다.** 다른 앱과 알림도 보일 수 있다. 시스템 소리는 포함하지 않는다. 창 선택이나 메뉴 막대 앱은 아직 없다.

```sh
make
./target/release/spka start
```

화면과 마이크 권한을 허용하고 Recording이 표시된 뒤 시작한다. 마이크 없이 쓰려면 start --screen-only를 사용한다. Ctrl+C로 마치고 완료 요약을 기다린다. 다른 터미널에서도 다음 명령을 쓸 수 있다.

```sh
cd target/release
./spka mark "미리보기를 닫으니 편집 위치를 잃었다"
./spka status
./spka stop
./spka list
```

아래 ID는 status 또는 list에서 받은 값으로 바꾼다. 녹화 중에만 event가 동작한다. 완료 후 inspect로 사건별 ms를 찾아 frame으로 한 장을 꺼낸다.

```sh
./spka event ID slide '{"id":"intro"}'
./spka inspect ID
./spka frame ID 1200 moment.png
```

기본 위치는 ~/Movies/spkaloud/ID 다. SPKA_HOME으로 변경할 수 있다. recording.mov, events.jsonl, manifest.json을 같은 폴더에 보관한다. 두 실행 파일은 함께 둔다. HEVC 영상 목표 320 kbps와 AAC 음성 48 kbps를 합치면 시간당 약 166 MB이며 실제 용량은 달라진다.

[목표](docs/Goal.md) · [설계와 호스트 계약](docs/Architecture.md) · [검증과 다음 순서](docs/Verification.md) · [원칙](docs/Principles.md)
