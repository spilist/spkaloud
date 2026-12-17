# Measuring spkaloud

[한국어](Measurements.ko.md) · [README](../README.md)

Current encoding targets HEVC at 900 kb/s and AAC at 48 kb/s. In one synthetic run of the 0.2.0 development build the bundle totaled 1,663,478 bytes. Across 50 calls each, status median and p95 were 2.454 and 3.203 ms. Event write median and p95 were 7.031 and 7.996 ms. The five-second fixture produced a 294,603-byte MP4 with zero reported video drops. This fixture does not estimate real desktop sizes.

## Review time and coverage

With the five-second sample as SPKA_HOME input, run `spka around latest 1958 --out NEW_DIR` five times with a fresh destination each time. Median wall time for four frames and sound was 1.07 s on 0.1.0 and 0.59 s on the final local build (0.61 s in the first trial). The helper now shares one image generator. Cache and machine load were uncontrolled.

An hour of synthetic index entries at one equal-score candidate per second previously returned 24 timestamps between 0 and 23 seconds. The new selection reached all twelve five-minute windows. This measures index selection only.

### Parallel extraction

On a synthetic 60-second 640 × 360 H.264 testsrc2 movie at 8 fps with a 48 kHz AAC tone and a synthetic change every 500 ms, six alternating pairs produced identical file hashes. Median wall time for a sheet and WAV went from 0.876 s to 0.679 s. A three-second incident at 33.333 s with frames, JSON and WAV went from 0.660 s to 0.474 s. Both runs included CLI startup. Other local jobs and caches were uncontrolled.

With separate 44.1 and 48 kHz fixtures, twelve extractions per input of 31.833–34.833 s yielded one PCM hash per rate. Joining the two parts split at 33.008 s yielded the same samples as the full interval. These are examples at two sample rates, not a guarantee about arbitrary codecs.

### Indexed review

On one Mac, a 60-second 640 × 360 H.264 testsrc2 movie at 8 fps took a median of 1.68 s for a 12-frame sheet without an index and 0.56 s with a synthetic change every 500 ms. Five alternating pairs included CLI startup and PNG writing. Both paths stayed within each window. The frames differ, so this only measures cost.

Thirty one-minute planning requests over a synthetic 60,000-row log took a median of 1.24 s without an offset index and 0.86 s with 48 blocks. Three sweeps per condition returned the same windows including late-arriving notes. The timer includes process startup and excludes media export. Load and cache were uncontrolled.

## Reproduce

Run in a graphical Mac login. In addition to the [build prerequisites](../README.md#install), install [Lean via elan](https://lean-lang.org/install/) for the version pinned in `lean-toolchain`, the Rust components `rustfmt` and `clippy`, and FFmpeg with ffprobe and libx264. The optional model check needs Java and [tla2tools.jar](https://github.com/tlaplus/tlaplus/releases). Use an absolute path to the jar.

```sh
make measure
make model TLA_JAR=/absolute/path/to/tla2tools.jar
```

`make measure` runs `make check` first. It verifies generated Swift and Rust against their Lean sources, builds the menu and the test helper, feeds synthetic media to the recorder and runs one timed session. After that, `target/measure` repeats just the timed session. No real microphone, screen or keyboard input is needed. The fixture uses a separate recording directory and test preferences.

## Scrolling text

After `make check`, run `bash tools/Profile.sh` with FFmpeg including drawtext. The script feeds the production encoder a 60-second 2560 × 1440 scrolling chart of 20 px text at 10 fps with a tone. The last two seconds hold the picture. The 5,701,942-byte MP4 had zero reported video drops. At 30.5 seconds optional Tesseract matched 38 repetitions of the test phrase. This is a legibility sample, not a recognition rate. The input is decoded from disk. ScreenCaptureKit, live microphone delivery and personal footage are outside this measurement.

## Short incidents

Run `bash tools/Incidents.sh` after building. This experiment uses Python 3 and FFmpeg. Each 60-second external H.264 movie is 1280 × 720 at 10 fps. An 80 × 38 white box appears at 400 ms and every three seconds thereafter for 200 ms. A hit requires a timestamp inside the visible interval.

| Scene | Hits among 48 probes | Hits from moments | Other candidates | Wall time |
|---|---:|---:|---:|---:|
| Static control | 0 | 0 | 0 | 0.91 s |
| Flash | 4 | 20 | 0 | 1.07 s |
| Flash plus a blinking 17 × 18 distractor | 4 | 20 | 0 | 1.49 s |

The baseline counts every timestamp tried before the overview chooses twelve images. Selecting the largest change alone missed all twenty in the last condition. The chosen signal now contributes its earliest timestamp at or above 80% of its peak. These are one-off M1 Max runs on a regular synthetic pattern. They do not establish text legibility, real defect recall, dense scrolling behavior or real-time recording overhead.

## Earlier builds

The earlier bundle totaled 1,568,897 bytes. Three runs of 50 calls each during synthetic recording yielded status medians of 10.001–13.047 ms and p95 of 19.627–46.747 ms. Synced event medians were 11.324–17.225 ms and p95 was 20.211–33.216 ms. The first five-second session reported zero encoder drops. The system's one-minute load average was 11.56 before the two repeats and 17.47 after. An earlier build measured 2.526 ms and 8.059 ms medians. Load was uncontrolled, so we cannot isolate the reason for the difference. The historical measurements below apply to earlier builds.

## Field samples

Two full-screen recordings with narration. The content differed, so these are workload examples, not a container comparison. Decimal sizes cover the movie alone.

| Format | Duration | Size | Per minute |
|---|---:|---:|---:|
| MP4 | 39.00 s | 3.30 MB | 5.07 MB |
| Earlier MOV | 97.06 s | 5.72 MB | 3.53 MB |

## Finding a moment

On an Apple M1 Max, the CLI recorded a 640 × 360 synthetic pattern and a 48 kHz tone at real-time speed for ten minutes. The fixture fed the encoder directly. HEVC and AAC each measured 600 seconds, the MP4 occupied 27.86 MB, and the encoder reported zero video drops. No microphone gaps were reported. The absent pointer warning matched the absence of pointer input.

- Producing JSON and a 12-frame PNG took 1.17 s. An event at 12.095 s appeared at 1.095 s in the excerpt from 11 to 15 seconds. The WAV of the last second measured 1.000 s.
- Concatenating the same movie three times gave a 30-minute workload. Overview runs took 1.16, 1.09 and 1.48 s. These times exclude interpretation and transcription. The long file was assembled offline.
- At most 48 timestamps are sampled. Resolution, keyframe spacing, decoder and load affect timing. Brief changes can be missed.

### Previous-scene previews

A local microbenchmark reused one decoded 2560 × 1440 testsrc2 frame for 50 compression requests spaced 500 ms apart on the media clock. Ten previews occupied 727,190 bytes of JPEG data. Completion observed by polling took 3.5 ms at the median and 198 ms for the first conversion. The annotation panel reads only completed previews. This excludes other memory, live display contention and screen capture latency. The JPEG payload limit is 512 KiB per image and ten images per history.

## Synthetic load experiments

With [the microphone meter enabled](https://github.com/spilist/spkaloud/tree/5590654), one menu process recorded 100 clips of 0.4 s each at 640 × 360 with synthetic audio. All file sizes matched their manifests and the encoder reported zero video drops. Menu footprint 120 ms after returning to idle had a median of 11.88 MiB over the first ten cycles and 12.07 MiB over the last ten. This cannot rule out long-term leaks.

### Earlier load comparison

The experiments below [predate the microphone meter](https://github.com/spilist/spkaloud/tree/7395aca).

Apple M1 Max, macOS 27.0.1, arm64. These were one-off experiments beyond the standard checks and short benchmark above. The test menu drove the Rust CLI and a Swift helper feeding synthetic samples to the production encoder. Physical screen and microphone acquisition, permission prompts and global hotkeys were excluded.

**100 cycles** · The same menu process recorded 0.4 s of 640 × 360 video and audio each time. Memory was sampled 120 ms after the idle menu returned. All 100 manifests matched file sizes in each run before and after the wait change. With the new wait loop, median menu footprint went from 12.19 MiB in the first ten cycles to 12.38 MiB in the last ten. This small residual does not rule out a leak.

**15 minutes of media** · A 640 × 360 pattern at 10 fps with synthetic audio fed at 6× speed took 150 seconds of wall time. Combined footprint after the wait change, first and last ten samples by median, was 28.88 → 28.54 MiB. Both stress checks used the 8 fps icon.

**Two minutes in real time** · A moving 1440 × 930 pattern at 10 fps and a 48 kHz tone. All three runs reported zero encoder video drops.

| Configuration | CPU (one core) | Peak sampled footprint | Estimated process power |
|---|---:|---:|---:|
| 30 ms / 8 fps | 3.50% | 33.50 MiB | 54 mW |
| poll / 8 fps | 3.47% | 33.82 MiB | 50 mW |
| poll / 4 fps | 3.77% | 33.50 MiB | 29 mW |

We summed macOS `proc_pid_rusage` samples for the menu, CLI and helper once a second. After the first two samples we divided CPU time and `ri_energy_nj` deltas by elapsed time. Energy attribution excludes unaccounted hardware and system work. It cannot measure whole-device power. Each condition ran once and some workloads overlapped. CLI interrupt wakeups fell from about 32/s to 1/s. Combined CPU rose slightly. The frame rates in the table refer to the menu icon only.

## Short benchmark

Files inside the ad hoc signed bundle totaled 1.36 MB. Starting three seconds after launch into an empty directory, we took ten idle samples at 0.5 s intervals across three runs. Median of medians was 12.2 MiB physical footprint and 46.4 MiB RSS. The [runner](../tools/measure.rs) times 50 calls per command including process launch and exit. Events include data sync.

| Run | Status median / p95 (ms) | Event median / p95 (ms) |
|---|---:|---:|
| 1 | 2.603 / 3.669 | 7.009 / 8.109 |
| 2 | 3.349 / 10.080 | 7.021 / 9.075 |
| 3 | 2.769 / 3.303 | 6.978 / 7.860 |

During an earlier, overlapping build and synthetic recording, event p95 reached 68.4 ms. The table above was measured after the long recording ended.

## Verification boundaries

| Source | Executable rules or model |
|---|---|
| [Timeline.lean](../proofs/Timeline.lean) | Saturating elapsed time in Rust |
| [Crop.lean](../proofs/Crop.lean) | Integer bounds in Swift |
| [Route.lean](../proofs/Route.lean) | Swift target dispatch and area selection order |
| [Session.lean](../proofs/Session.lean) | Swift pointer bounds, setup and track conditions, Rust command scope, half-open event windows, bounded focus intervals and media validity |
| [Recording.tla](../proofs/Recording.tla) | Finite protocol model with review, cancellation, display change before start, two saved events, interruption, publication and matching export receipts |

Lean checks pure rules. The build compares emitted files during `make check`. TLC explores a separate model. Neither tool proves the compiler, the translation to source strings, macOS interfaces or the whole application. See [verification notes](Verification.md) for field checks.
