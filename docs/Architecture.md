# 설계와 소유권

## 현재 실행 경로

    사용자 · 선택한 호스트 → spka (src/main.rs)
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

## Mac 앱 후보

사람에게는 메뉴 막대, 자동화에는 CLI를 제공한다. 새 앱을 도입할 때도 세션 규칙과 보관 절차는 Rust 한 곳에 둔다. 메뉴의 표시와 중지 동작은 기존 명령을 사용한다. 시스템 선택기와 스트림은 같은 네이티브 프로세스에서 관리한다. 선택 결과인 SCContentFilter를 문자열로 바꿔 프로세스 사이에 넘긴다는 가정을 두지 않는다. 첫 실험은 Rust가 시작한 캡처 프로세스가 직접 선택기를 띄우는 방식이다. 서명된 번들에서 권한 귀속과 취소를 먼저 확인한다.

창·화면 선택은 [시스템 선택기](https://developer.apple.com/documentation/screencapturekit/sccontentsharingpicker)로 검토한다. 임의 영역은 별도 드래그 UI와 [sourceRect](https://developer.apple.com/documentation/screencapturekit/scstreamconfiguration/sourcerect)가 필요하다. 선택을 취소하거나 창을 닫으면 전체 화면으로 대체하지 않는다. 창 이동, 다른 배율과 외부 모니터 경계를 확인한 뒤 영역 지원을 판단한다.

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

선택을 자동으로 넓히거나 포커스를 따라가지 않는다. 현재 첫 구현은 주 화면 전체만 지원한다. 위 표는 메뉴 앱을 위한 설계이며 새 창 포함 여부와 다른 공간으로 이동했을 때의 실제 결과는 확인해야 한다.
