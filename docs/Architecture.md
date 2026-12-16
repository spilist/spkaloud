# 설계와 소유권

## 현재 실행 경로

    메뉴 앱 · 터미널 · 호스트 → spka (src/main.rs)
                                ├─ session → timeline ← Lean
                                │     └─ archive
                                ├─ archive
                                └─ spka-capture → ScreenCaptureKit · AVFoundation

| 경계 | 유일한 책임 | 넘지 않는 선 |
|---|---|---|
| src/main.rs | 명령 해석, 저장 위치와 실행 파일 선택 | 프레임 처리 없음 |
| src/session.rs | 폴더 잠금, 제어 소켓, 시각 부여, 이벤트 보존, 종료 합의 | 호스트별 사건 해석 없음 |
| src/archive.rs | 완료 확정, 목록과 완료본 열기 | 녹화 장치 접근 없음 |
| proofs/Timeline.lean → src/timeline.rs | 시작 기준 경과 밀리초 | 장치의 시계 일치 여부는 별도 관찰 |
| native/Capture.swift | Apple 권한, 화면과 마이크 수집, 인코딩, PNG 추출 | 회차 선택과 완료본 공개 권한 없음 |
| tests/Fixture.swift | 합성 입력을 실제 Recorder에 공급 | 실기기 스트림 시작 코드 제외 |

녹화 소유자는 저장 폴더마다 하나다. Rust가 Swift에 임시 파일 경로와 마이크 여부를 준다. 영상 첫 샘플과 요청한 마이크 샘플을 쓴 뒤 Swift가 ready와 영상 시작 시각을 보낸다. Rust가 그때 제어 소켓을 연다. 소켓에 도착한 사건은 처리한 시각을 쓴다. 외부 앱에서 일어난 실제 시각과 차이가 날 수 있다.

종료 시 입력 파이프를 닫고 Swift의 done, 길이, 누락 프레임 수와 정상 종료를 모두 확인한다. 미디어를 먼저 확정하고 manifest.json을 마지막에 이름 변경한다. 그 후에만 stop에 응답한다. manifest가 없으면 녹화 중이거나 미완성이다. 부분 파일은 보존하지만 자동 복구나 전원 손실 후 내구성은 보장하지 않는다.

## 호스트 계약

선택적 어댑터는 호스트가 소유한다. 사용자가 연결할 때 status의 문자열 id를 한 번 보관한다. 장 전환 때 spka event ID slide '{"id":"intro"}'를 인수 배열로 호출한다. 오래된 ID가 거절되면 전송을 끝낸다. 새 회차를 자동으로 따라가지 않는다. 녹화 실패가 발표 진행을 막아서는 안 된다. 공용 PC와 폰으로 발표하는 경로는 독립적이다.

inspect의 첫 JSON 줄은 요약이고 이후 줄은 수신 순서의 사건이다. 같은 ms를 허용한다. 응답 유실 시 실제로 기록됐을 수도 있다. 현재 중복 제거는 없으므로 자동 재전송하지 않는다. ID는 상관관계 확인용이며 인증 수단이 아니다. 같은 사용자 계정의 프로세스를 신뢰한다. 이벤트에 민감한 본문 대신 불투명한 식별자를 권한다. 호스트에는 원본 파일이 자동 전송되지 않는다.

## 메뉴 막대 앱

native/Menu.swift가 번들의 spka를 호출한다. Rust가 녹화 준비 후 첫 JSON 줄에 회차 ID, 마이크 여부와 범위 종류를 쓴다. 선택한 앱 이름과 창 제목은 보관하지 않는다. 앱은 저장 완료가 도착할 때까지 프로세스를 유지한다. 긴 녹화의 출력과 짧은 제어 명령은 독립적으로 읽는다. 메뉴가 열려 있지 않아도 CLI로 시작한 녹화를 제어할 수 있게 저장 폴더의 변경 때 status를 확인한다. 화면의 경과 시간은 표시에만 쓰고 표시와 중지에는 현재 회차 ID를 붙인다.

native/Selection.swift가 [시스템 선택기](https://developer.apple.com/documentation/screencapturekit/sccontentsharingpicker)와 녹화 스트림을 한 프로세스에서 연결한다. 선택 범위를 바꾸지 않도록 유형을 하나로 제한한다. 주 화면 영역 지정은 별도의 투명 패널에서 선택한 사각형을 [sourceRect](https://developer.apple.com/documentation/screencapturekit/scstreamconfiguration/sourcerect)에 전달한다. 선택 취소 시 미디어가 생기지 않은 빈 회차만 정리한다.

## 기술 선택

런타임은 Rust와 macOS 기본 프레임워크로 끝난다. 파일과 로컬 소켓으로 충분한 동안 별도 DB, 백그라운드 서비스, 플러그인 런타임을 두지 않는다. 두 번째 실행 환경이 동일한 계산을 필요로 할 때 Wasm 비용을 비교한다. 자막과 분석은 사용자가 고른 외부 도구에 맡긴다.

[Skydive](https://openai.com/index/meet-skydive/)에서 참고한 질문은 사용자가 맥락을 다시 설명하는 수고를 어떻게 줄일지다. [Nonstrict](https://github.com/nonstrict-hq/ScreenCaptureKit-Recording-example/blob/main/Sources/sckrecording/main.swift)의 마지막 프레임 연장과 [Cap](https://github.com/CapSoftware/Cap/blob/main/crates/recording/src/sources/screen_capture/macos.rs)의 제한된 대기열과 손실 관측을 참고했다.

## 녹화 범위가 바뀌는 순간

장표의 미리보기와 청중 화면은 별도 NSWindow로 열릴 수 있다. 처음 고른 창의 자식이라고 가정하지 않는다. [앱 필터](https://developer.apple.com/documentation/screencapturekit/sccontentfilter/init(display:including:exceptingwindows:))는 지정한 디스플레이에서 선택한 앱이 소유한 창을 대상으로 한다.

| 목적 | 권장 선택 | 사용자가 알아야 할 한계 |
|---|---|---|
| 편집 과정을 말로 설명하기 | 이 화면의 장표 앱 전체 | 다른 프로젝트와 발표자 노트도 노출될 수 있다. 다른 모니터와 외부 브라우저는 범위 밖이다. |
| 발표 영상 전달하기 | 이미 열린 청중 창 하나 | 창을 닫았다가 다시 열면 새 대상이다. |
| 브라우저와 장표 사이를 오가기 | 사용자가 직접 선택한 화면 | 다른 앱과 알림도 담긴다. |

선택을 자동으로 넓히거나 포커스를 따라가지 않는다. 새 창 포함 여부와 다른 공간으로 이동했을 때의 실제 결과는 확인해야 한다.

## 조작 기록의 경계

native/Activity.swift는 녹화 대상과 동의가 확인된 뒤에만 동작한다. 시스템의 입력 모니터링 허용과 앱의 동의는 별개다. 첫 영상 샘플 이후 수집을 시작하고 녹화 종료 시 해제한다. macOS 15.2 이전, 권한 거절, 선택 식별 실패에는 조작 기록 없이 진행한다.

- 포인터는 화면 좌표의 최상단 창이 전면 앱에 속하는지 확인한다. 선택 앱과 창이 있으면 소유자와 창 번호도 맞아야 한다. 창이나 선택 영역 기준 0~1 좌표만 보존한다. 이동은 80 ms 간격으로 표본화하고 스크롤은 방향 전환 또는 100 ms마다 합산한다.
- 편집 동작은 선택한 앱 프로세스에 한정한다. 다른 앱 활성화, 보안 입력, 선택 창 구분 실패, 선택 앱의 창이 다른 화면에 걸친 경우 건너뛴다. 단축키는 물리적 키 위치를 기준으로 지원하는 명령으로 분류한다. 실제 앱에서 그 명령이 실행됐다는 증거는 아니다. 일반 입력은 최대 초당 한 건의 typing으로 합친다.
- src/activity.rs는 캡처 프로세스가 보낸 한 줄에서 허용한 동작과 수치만 JSON으로 재구성한다. 새로운 필드나 임의 문자열을 그대로 전달하지 않는다. 외부 호스트가 명시적으로 제공한 event와 mark는 별도 계약이다.
- src/session.rs가 제한된 대기열에서 사건을 꺼내 시각을 붙인다. ms는 처리 시각이므로 창 조회, 집계와 대기 비용이 포함된다. 조작은 종료 시, 북마크와 호스트 이벤트는 응답 전에 동기화한다. input 필드는 시작 당시 사용 가능 범위이며 개별 동작의 수집 성공을 보증하지 않는다.

## 메뉴 막대 상태

native/Mark.swift에서 같은 말풍선과 파형을 그려 메뉴와 앱 아이콘에 쓴다. 대기는 외곽선, 녹화 중은 채워진 모양과 시간으로 구분한다. 파형은 마이크 크기를 측정하지 않는 2초 주기의 상태 표시다. 동작 줄이기를 켜면 첫 프레임을 유지한다. tools/Icon.swift는 빌드할 때만 실행한다.
