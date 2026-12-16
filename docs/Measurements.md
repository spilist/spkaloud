# Measuring spkaloud

[한국어](Measurements.ko.md) · [README](../README.md)

## Reproduce

Run in a graphical Mac login. In addition to the [build prerequisites](../README.md#install), install [Lean via elan](https://lean-lang.org/install/) for the version pinned in `lean-toolchain`, the Rust components `rustfmt` and `clippy`, and FFmpeg with ffprobe and libx264. The optional model check needs Java and [tla2tools.jar](https://github.com/tlaplus/tlaplus/releases). Use an absolute path to the jar.

```sh
make measure
make model TLA_JAR=/absolute/path/to/tla2tools.jar
```

`make measure` runs `make check` first. It verifies generated Swift and Rust against their Lean sources, builds the menu and the test helper, feeds synthetic media to the recorder and runs one timed session. After that, `target/measure` repeats just the timed session. No real microphone, screen or keyboard input is needed. The fixture uses a separate recording directory and test preferences.

## Screen recording

One full-display recording of reading, scrolling and selecting text with a microphone produced a **5.72 MB** MOV in 97.06 s (1440 × 930, 960 HEVC frames, mono AAC). That is **3.53 MB/min** using decimal units. The encoder reported zero dropped video frames. This measures the movie alone. A visible cursor does not establish event delivery. Rapid motion, video playback and other resolutions may give different results.

A local MP4 remux produced 5.69 MB with matching encoded video and audio hashes. The reported AAC start changed by 44 ms because the priming metadata differed. This comparison does not establish playback sync in other clients.

## Reference run

Apple M1 Max, macOS 27.0.1, arm64, Command Line Tools with Swift 6.4.2 and macOS SDK 27.2, Rust 1.93.0. The reference build is [ad0375a](https://github.com/spilist/spkaloud/commit/ad0375a).

- **Size.** Sum of the file lengths inside the ad hoc signed release bundle, including its CLI, helper, icon and signatures. The result was 1.25 MB (1,251,149 bytes). Build tools, downloaded dependencies, file system allocation and recordings are excluded.
- **Idle.** Launched the release menu process with an empty recording directory, waited three seconds and sampled `ps -o rss=,%cpu=,time= -p PID` once a second for ten samples. Median RSS was 46,224 KiB. CPU was displayed as 0.0% at each sample and cumulative CPU time stayed at 0.12 s at the displayed precision. This does not measure recording load, energy use or unique physical memory.
- **Control path.** Each call in [the runner](../tools/measure.rs) starts a new release CLI, talks to the recording owner over a Unix socket and waits for process exit. A bookmark includes the event log’s data sync. p95 uses the 48th sorted observation of 50. Latency excludes menu drawing.
- **Media.** [The fixture](../tests/Fixture.swift) feeds timestamp-paced 640 × 360 test frames at 10 fps for three seconds and a 48 kHz tone for five seconds. The last frame extends through the final two seconds. The output is HEVC and mono AAC in MOV. The drop counter covers video backpressure at the encoder. It cannot see frames the OS never delivers.

| Run | Status median / p95 | Bookmark median / p95 | MOV bytes | Dropped |
|---|---:|---:|---:|---:|
| 1 | 2.753 / 3.552 ms | 7.981 / 10.010 ms | 164,104 | 0 |
| 2 | 2.676 / 4.651 ms | 7.900 / 10.244 ms | 164,196 | 0 |
| 3 | 3.190 / 4.869 ms | 7.025 / 10.010 ms | 164,104 | 0 |
| Separate clean clone | 3.295 / 6.205 ms | 7.985 / 11.608 ms | 164,104 | 0 |

The separate clone checks reproducibility. Real captures also depend on the display, compositing, microphone, audio hardware and permissions.

The [updated build](https://github.com/spilist/spkaloud/commit/7301581) measured 1.27 MB (1,273,421 bytes). A fresh run of 50 calls per command gave 3.29 ms median for status and 7.96 ms for a bookmark. The synthetic movie was 164 kB with zero encoder drops.

Direct MP4 capture measured 1.27 MB for the bundle, 3.68 ms for status and 7.90 ms for bookmarks (medians of 50 calls). The five-second MP4 was 164 kB with zero encoder drops. A separate tone delayed by 180 ms began at 180.04 ms after decoding. The real-world size above is from the earlier MOV recorder.

## Verification boundaries

| Source | Executable rules or model |
|---|---|
| [Timeline.lean](../proofs/Timeline.lean) | Saturating elapsed time in Rust |
| [Crop.lean](../proofs/Crop.lean) | Integer bounds in Swift |
| [Route.lean](../proofs/Route.lean) | Swift target dispatch and area selection order |
| [Session.lean](../proofs/Session.lean) | Swift pointer bounds, setup and track conditions, Rust command scope and media validity |
| [Recording.tla](../proofs/Recording.tla) | Finite protocol model with review, cancellation, display change before start, two saved events, interruption and publication |

Lean checks pure rules. The build compares emitted files during `make check`. TLC explores a separate model. Neither tool proves the compiler, the translation to source strings, macOS interfaces or the whole application. See [verification notes in Korean](Verification.md) for field checks.
