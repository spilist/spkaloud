# Measuring spkaloud · 측정과 재현

[English](../README.md) · [한국어](../README.ko.md)

## Reproduce · 재현하기

Run in a graphical Mac login. In addition to the [build prerequisites](../README.md#install), install [Lean via elan](https://lean-lang.org/install/) for the version pinned in `lean-toolchain`, the Rust components `rustfmt` and `clippy`, and FFmpeg with ffprobe and libx264. The optional model check needs Java and [tla2tools.jar](https://github.com/tlaplus/tlaplus/releases). Use an absolute path to the jar.

[빌드 도구](../README.ko.md#설치)에 더해 elan으로 관리하는 Lean, Rust의 rustfmt와 clippy, libx264를 지원하는 FFmpeg와 ffprobe가 필요합니다. 모델 검사는 Java와 tla2tools.jar를 사용합니다. GUI에 로그인한 Mac에서 실행하세요.

```sh
make measure
make model TLA_JAR=/absolute/path/to/tla2tools.jar
```

`make measure` runs `make check` first. It verifies generated Swift and Rust against their Lean sources, builds the menu and the test helper, feeds synthetic media to the recorder and runs one timed session. After that, `target/measure` repeats just the timed session. No real microphone, screen or keyboard input is needed. The fixture uses a separate recording directory and test preferences.

`make measure`는 먼저 `make check`로 Lean 생성물 일치 여부, 메뉴 동작과 합성 녹화를 확인합니다. 이후 `target/measure`로 측정만 반복할 수 있습니다. 실제 마이크·화면·키 입력을 쓰지 않습니다.

## Reference run · 기준 측정

Apple M1 Max, macOS 27.0.1, arm64, Command Line Tools with Swift 6.4.2 and macOS SDK 27.2, Rust 1.93.0. The reference build is [ad0375a](https://github.com/spilist/spkaloud/commit/ad0375a).

- **Size.** Sum of the file lengths inside the ad hoc signed release bundle, including its CLI, helper, icon and signatures. The result was 1,251,149 bytes. Build tools, downloaded dependencies, file system allocation and recordings are excluded.
- **Idle.** Launched the release menu process with an empty recording directory, waited three seconds and sampled `ps -o rss=,%cpu=,time= -p PID` once a second for ten samples. Median RSS was 46,224 KiB. CPU was displayed as 0.0% at each sample and cumulative CPU time stayed at 0.12 s at the displayed precision. This does not measure recording load, energy use or unique physical memory.
- **Control path.** Each call in [the runner](../tools/measure.rs) starts a new release CLI, talks to the recording owner over a Unix socket and waits for process exit. A bookmark includes the event log’s data sync. p95 uses the 48th sorted observation of 50. Latency excludes menu drawing.
- **Media.** [The fixture](../tests/Fixture.swift) feeds timestamp-paced 640 × 360 test frames at 10 fps for three seconds and a 48 kHz tone for five seconds. The last frame extends through the final two seconds. The output is HEVC and mono AAC in MOV. The drop counter covers video backpressure at the encoder. It cannot see frames the OS never delivers.

| Run | Status median / p95 | Bookmark median / p95 | MOV bytes | Dropped |
|---|---:|---:|---:|---:|
| 1 | 2.753 / 3.552 ms | 7.981 / 10.010 ms | 164,104 | 0 |
| 2 | 2.676 / 4.651 ms | 7.900 / 10.244 ms | 164,196 | 0 |
| 3 | 3.190 / 4.869 ms | 7.025 / 10.010 ms | 164,104 | 0 |
| Separate clean clone | 3.295 / 6.205 ms | 7.985 / 11.608 ms | 164,104 | 0 |

README ranges describe the first three runs. The separate clone checks reproducibility. Real captures also depend on the display, compositing, microphone, audio hardware and permissions.

설치 용량은 앱 번들 안 파일 크기의 합입니다. 대기 상태는 실행 3초 뒤부터 1초 간격으로 10번 측정했습니다. CPU 표시값은 모두 0.0%였지만 측정 정밀도보다 작은 사용량은 보이지 않습니다. 녹화 중 부하나 전력 측정값으로 해석하면 안 됩니다.

각 명령은 새 프로세스를 시작하고 응답을 받아 종료할 때까지 쟀습니다. 북마크에는 로그 동기화가 포함됩니다. 표의 p95는 50개를 정렬했을 때 48번째 관측값입니다. 처음 세 번은 같은 환경에서 반복했고 마지막 행은 새 클론에서 재확인한 결과입니다.

영상은 3초간 초당 10프레임을 공급하고 마지막 2초는 정지 화면을 유지했습니다. 음성 대신 5초간 합성음을 넣었습니다. 누락 수는 인코더에 전달하는 시점의 집계이며 운영체제가 보내지 않은 프레임까지 셀 수는 없습니다.

## Verification boundaries · 검증 경계

| Source | Executable rules or model |
|---|---|
| [Timeline.lean](../proofs/Timeline.lean) | Saturating elapsed time in Rust |
| [Crop.lean](../proofs/Crop.lean) | Integer bounds in Swift |
| [Route.lean](../proofs/Route.lean) | Swift target dispatch and area selection order |
| [Session.lean](../proofs/Session.lean) | Swift setup and track conditions, Rust command scope and media validity |
| [Recording.tla](../proofs/Recording.tla) | Finite protocol model with review, cancellation, display change before start, two saved events, interruption and publication |

Lean checks pure rules. The build compares emitted files during `make check`. TLC explores a separate model. Neither tool proves the compiler, the translation to source strings, macOS interfaces or the whole application. See [검증과 한계](Verification.md) for field checks.
