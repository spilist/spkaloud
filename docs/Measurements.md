# Measuring spkaloud

[한국어](Measurements.ko.md) · [README](../README.md)

[App and recording sizes](../README.md#app-and-recording-sizes) covers the stable release. This page records how the samples were made and how to repeat the development checks.

## Development build

On an Apple M1 Max the ad hoc 0.6.0-dev bundle grew from 2,192,810 bytes at 50426d2 to 2,204,938 at 928ed61. HEVC targets 900 kb/s and mono AAC targets 48 kb/s.

| Build | Status median | Status p95 range | Synced event median | Event p95 range |
|---|---:|---:|---:|---:|
| 50426d2 | 3.488 ms | 3.312–39.476 ms | 7.991 ms | 7.941–91.135 ms |
| 928ed61 | 4.033 ms | 3.641–53.664 ms | 8.211 ms | 9.158–109.189 ms |

Twenty pairs ran the same `target/measure` harness with the same five-second synthetic input. Build order alternated. Each session timed 50 calls per command, including process startup. The table gives the median of the 20 medians and the range of per-run p95s. System load varied. The MP4 median was 294,603 bytes for both builds, with no reported video drops in 40 sessions.

A separate check started eight fixture sessions, alternating the owning build. Each session used both clients against the same recording, with 50 pairs each of `status` and `event` and alternating order within pairs. The median difference across 400 pairs per command was −0.012 ms for status and −0.045 ms for events (928ed61 minus 50426d2). The two workloads do not show a consistent latency change.

`make measure-review` at 928ed61 measured median window layout times of 36.721 and 42.039 ms for 30 and 480 minutes of synthetic metadata. Drawing with all sound marked played took 0.904 and 0.993 ms. See [the workload](#opening-a-long-timeline) below.

The three executables from `make binaries` grew from 1,890,056 bytes at 2cf9d17 to 2,017,224 bytes at 733213f on the same Mac. The menu accounted for 110,400 of the additional 127,168 bytes. These totals exclude the icon, bundle metadata and final signing.

In one synthetic run of the 0.2.0 development build the bundle totaled 1,663,478 bytes. Across 50 calls each, status median and p95 were 2.454 and 3.203 ms. Event write median and p95 were 7.031 and 7.996 ms. The five-second fixture produced a 294,603-byte MP4 with zero reported video drops. This fixture does not estimate real desktop sizes.

## Review time and coverage

With the five-second sample as SPKA_HOME input, run `spka around latest 1958 --out NEW_DIR` five times with a fresh destination each time. Median wall time for four frames and sound was 1.07 s on 0.1.0 and 0.59 s on the final local build (0.61 s in the first trial). The helper now shares one image generator. Cache and machine load were uncontrolled.

An hour of synthetic index entries at one equal-score candidate per second previously returned 24 timestamps between 0 and 23 seconds. The new selection reached all twelve five-minute windows. This measures index selection only.

### Opening a long timeline

Run `make measure-review`. The input copies the five-second synthetic movie and varies only the timeline metadata. It uses five events per second including one note per minute, one indexed change every 400 ms and alternating loud and quiet seconds. A temporary folder supplies the menu's input. This measures the CLI pipe, AppKit construction, viewport calculations and timeline drawing into a bitmap. It excludes video playback, physical display updates and human reaction time.

Medians in milliseconds on one Mac, from 2cf9d17 to 733213f with the single-response reader, grouped menus and playback marks. Five opens, 25 full-width zoom changes and 125 zoom changes near one minute per length. The baseline used the same harness with the old menu reader exposed and no menu depth assertion. Runs were separate and system load varied.

| Minutes | CLI through decoding | Window and layout | Full zoom | Minute zoom |
|---:|---:|---:|---:|---:|
| 30 | 69.57 → 26.75 | 54.40 → 42.34 | 1.370 → 0.267 | 0.088 → 0.019 |
| 480 | 4506.68 → 356.80 | 309.91 → 41.60 | 21.931 → 2.989 | 0.558 → 0.019 |

Three paired runs of the same opening and zoom workload at 2cf9d17 and 733213f used `/usr/bin/time -l` with the order reversed in the middle pair. Each run created both synthetic inputs and opened each five times. This excludes bitmap drawing, restoring marks and checking submenus. Median elapsed time fell from 26.43 to 2.72 s, and median CPU time (user plus system) from 26.26 to 2.43 s. Median maximum resident size fell from 158.8 to 127.3 MB. The three peaks ranged from 149.6 to 159.1 MB before and 125.8 to 127.3 MB after. Median peak memory footprint was 129.8 and 81.5 MB respectively.

A separate repeated-open check at f30acf3 showed growth in empty large allocations in `vmmap`. Only live recording updates now use line-by-line parsing. Single replies are read in full and only notes allocate annotation details. Across three alternating pairs of 20 opens and zoom sequences per run with the 480-minute input, median maximum resident size fell from 218.9 MB at f30acf3 to 127.3 MB at 733213f. Median CPU time per run fell from 10.40 to 8.29 s.

First window setup can take longer. The largest 30-minute window construction time was 124.70 ms before and 125.99 ms after. The synthetic 480-minute run reached the last of 480 notes and 14,400 sound ranges. Each open menu holds up to 32 choices plus a pull-down title.

The harness draws the full timeline into a bitmap 50 times each with no playback marks and with every sound marked. Median times were 0.788 and 0.913 ms for 30 minutes, 0.856 and 1.004 ms for 480 minutes. An initial implementation drawing all 14,400 played ranges individually took 3.585 ms in a separate 51-draw median. The current renderer groups neighboring display columns with equal playback status.

Restoring all playback marks took 0.358 ms for 30 minutes and 6.208 ms for 480 minutes (five-run medians, excluding the initial set of sound ranges). A separate 480-minute probe took 10,166 ms at d52a674 and 6.27 ms after switching to a single set intersection and subtraction. Looking up a Swift IndexSet range view separately for each mark repeatedly scanned the set. During playback the player binary searches the playable ranges. Updating the first 60 ms of each of 14,400 sound ranges took 3.182 ms in total, with the first 30 ms unavailable.

Eight alternating pairs of `spka events INPUT` runs on the 480-minute synthetic index returned byte-identical output for 144,000 rows (4,314,843 bytes). Buffering the output reduced median wall time from 217.38 to 93.61 ms, with child system CPU time falling from 77.51 to 9.20 ms. Each output was read through a pipe into memory. A separate one-second clip from an hour of synthetic video at 1 fps and 60,000 drag events preserved the event bytes in time order, with late notes and with 4,000 notes at one time. End-to-end timings varied with encoder load. The measured pipe speedup does not predict encoding time.

In 12 alternating pairs, `spka inspect latest` fell from 25.84 to 15.72 ms at the median after reusing the manifest that identified the latest valid recording. The 480-minute synthetic manifest was 1,153,335 bytes and the library contained one newer incomplete folder. Direct inspection by ID measured 16.79 and 17.15 ms. Outputs agreed after removing the executable path. The comparison starts at 36a12eb and includes checking the file revision before and after reading.

### Sound beyond the shortlist

Run `make binaries` and `python3 tools/Listening.py`. A 30-minute synthetic movie repeats the same five-second sample ten times on a still picture. It also includes a tone, five 200 ms flashes and five delayed notes. The default ±1.5 s windows covered 61.5 s, all five flash timestamps and all five marked times, with zero complete audio samples. Adding `soundMs` covered 97.5 s and all ten complete samples. The extra 36 s fell inside the samples. The tone also triggered a sound range. This counts the union of intervals, excluding note extensions. It measures neither understanding nor time spent listening.

Two one-second peak scans of the same movie agreed after splitting decoded buffers at bin boundaries. Before the change, different runs included only seven or eight complete samples with the extra ranges. With precomputed indexes, seven `moments` calls produced a median of 4.49 ms and 2,026 bytes of JSON in one run. Machine load was uncontrolled.

### Lossless review audio

Run `spka review INPUT --all --out pages`, then repeat with `--all --flac --out pages`. Use the returned paths. The same local 65-second test movie was reviewed in both formats for each row. The video was black at 2 fps. Each audio track looped the synthetic sample, encoded as mono AAC. Figures sum both output pages including overlap.

| Input | WAV bytes | FLAC bytes | Reduction |
|---|---:|---:|---:|
| Speech, 44.1 kHz | 2,216,192 | 1,155,153 | 48% |
| Speech at 0.002 gain, 48 kHz | 2,216,192 | 317,793 | 86% |
| Muted from 12 to 46 seconds, 16 kHz | 2,216,192 | 607,588 | 73% |

Decoding to 16-bit PCM yielded identical samples per pair. This comparison starts after conversion to the review rate. The original MP4 remained unchanged. Compression depends on the signal. Smaller files do not establish lower model costs. In one local client, FLAC audio was omitted while WAV was audible. Check the receiving tool before selecting FLAC.

### One pass through the event log

On the 65-second fixture in `tests/check.sh`, two notes straddle a minute boundary and a host confirms an earlier change on page two. Three alternating pairs compared the local build immediately before batching with the one-pass reader. Request history, statuses and the selected note fields matched. Load and caches varied.

| Same review task | Separate lookups | One pass |
|---|---:|---:|
| Commands | 4 | 1 |
| JSON bytes | 5,193 | 3,000 |
| Combined image and WAV bytes | 2,003,685 | 2,003,685 |
| Median elapsed time | 4.96 s | 3.47 s |

The separate path ran batch review, one request query and two incident queries. The single command returned the notes and outcomes directly. Use `around` for additional frames and original-rate audio. Byte counts depend on path length.

For a separate planning experiment, run `review INPUT --all` without media export. The synthetic hour had 60,000 drag samples at 60 ms intervals, one note per minute and 59 request sequences crossing minute boundaries. All 60 pages matched the previous window counts and times. Median seconds over three alternating pairs follow.

| Log layout | Previous | One pass |
|---|---:|---:|
| Time order, indexed | 0.170 | 0.133 |
| Time order, no index | 4.65 | 0.49 |
| Notes appended late, indexed | 1.08 | 0.054 |
| Notes appended late, no index | 2.07 | 0.148 |

Late notes spanning an hour in the last block deliberately stress the index. These times include process startup. They exclude image extraction, audio conversion and human or model review.

In a separate run of the time-ordered indexed case, maximum resident size reported by `/usr/bin/time -l` grew from 2,736,128 to 3,457,024 bytes. The batch holds window counts for populated pages until output, plus notes and recognized request history.

### Reviewing a reported issue

A local 68-second synthetic 10 fps recording combined a 200 ms error, two spoken requests over a still screen, a note about Return with interaction tracking off, a reply without an application and a second request confirmed across a page boundary. The change index came from the media scanner. The audio meter came from one-second PCM peaks. The reviewer saw the scenario template but checked the randomized details against an answer file only after reading the sheet, hearing the voice and checking the events.

Three CLI calls covered the batch review, marked moment and host outcomes. Across three fresh exports per version, stdout totaled 7,715–7,728 bytes on v0.3.0 and 4,119 on the revised build. Sheets grew from 60,072 to 62,840 bytes. WAV files totaled 2,312,192 bytes on both. Median elapsed times were 1.36 and 1.42 seconds under uncontrolled load. These are transport measurements, not model cost or independent agent scores.

The old sheet sampled 12,280 ms, after the error disappeared. The new one showed the code at 12,001 ms. Including adjacent windows with a single second of signal kept both requests in the listening hint. This is a cue, with no guarantee of sentence boundaries. In `bash tools/Incidents.sh`, each flash scene had 12 planned sheet samples inside 12 of 20 flashes. The blinking distractor had previously left all 12 samples outside the flashes. Use `moments` for more candidates.

### Batch review and audio repeatability

On one Mac, five alternating pairs of `spka review INPUT --all --out NEW_DIR` compared v0.3.0 with the revised review path. Each run used a fresh, equal-length path. The synthetic input was 65 seconds of black H.264 at 320 × 180 and 2 fps, a 440 Hz tone encoded as 44.1 kHz AAC, an empty event log, input off, an empty change index and a synthetic meter of −18 dBFS each second.

Two lines of JSON totaled 6,137 bytes on the installed release and 2,563 bytes on the new build. This measures stdout only. Image and audio sizes and model token usage are separate. Median elapsed times were 1.13 s and 1.00 s with other work running. The decoded sheet pixels matched in the first pair. The five pairs of WAV files had five distinct hash pairs on v0.3.0 and one on the new build.

Review now places samples on the native clock before converting to at most 16 kHz. In a separate spot check, two extractions each at 8, 16, 44.1 and 48 kHz input rates produced matching PCM and expected frame counts for 0–12,000, 361–12,347 and 999–1,000 ms. This checks repeatability on one decoder and workload. It does not measure speech intelligibility or verify live capture.

### Parallel extraction

On a synthetic 60-second 640 × 360 H.264 testsrc2 movie at 8 fps with a 48 kHz AAC tone and a synthetic change every 500 ms, six alternating pairs produced identical file hashes. Median wall time for a sheet and WAV went from 0.876 s to 0.679 s. A three-second incident at 33.333 s with frames, JSON and WAV went from 0.660 s to 0.474 s. Both runs included CLI startup. Other local jobs and caches were uncontrolled.

With separate 44.1 and 48 kHz fixtures, twelve extractions per input of 31.833–34.833 s yielded one PCM hash per rate. Joining the two parts split at 33.008 s yielded the same samples as the full interval. These are examples at two sample rates, not a guarantee about arbitrary codecs.

### Indexed review

On one Mac, a 60-second 640 × 360 H.264 testsrc2 movie at 8 fps took a median of 1.68 s for a 12-frame sheet without an index and 0.56 s with a synthetic change every 500 ms. Five alternating pairs included CLI startup and PNG writing. Both paths stayed within each window. The frames differ, so this only measures cost.

Thirty one-minute planning requests over a synthetic 60,000-row log took a median of 1.24 s without an offset index and 0.86 s with 48 blocks. Three sweeps per condition returned the same windows including late-arriving notes. The timer includes process startup and excludes media export. Load and cache were uncontrolled.

## Reproduce

Run in a graphical Mac login. In addition to the [build prerequisites](../README.md#install), install [Lean via elan](https://lean-lang.org/install/) for the version pinned in `lean-toolchain`, the Rust components `rustfmt` and `clippy`, and FFmpeg with ffprobe and libx264. The model check needs Java and [tla2tools.jar](https://github.com/tlaplus/tlaplus/releases). Put the jar in `target/` and `make check` runs the models too. Without it, `make check` ends by saying that it skipped them. To use a jar elsewhere, pass its absolute path.

```sh
make measure
make model TLA_JAR=/absolute/path/to/tla2tools.jar
```

`make measure` runs `make check` first. It verifies generated Swift and Rust against their Lean sources, builds the menu and the test helper, feeds synthetic media to the recorder and runs one timed session. After that, `target/measure` repeats just the timed session. No real microphone, screen or keyboard input is needed. The fixture uses a separate recording directory and test preferences.

## Scrolling text

All sizes are in bytes. App sizes sum the files inside each bundle. MP4 sizes exclude sidecar files.

| Release | Ad hoc app | Certificate-signed app | 1 min MP4 | 10 min MP4 |
|---|---:|---:|---:|---:|
| 0.5.0 | 2,049,062 | 2,103,922 | 5,701,870 | 55,180,364 |
| 0.6.0 | 2,204,934 | 2,259,794 | 5,701,882 | 55,180,568 |

All four runs reported zero dropped video frames. The README uses the ad hoc build produced by the Homebrew formula and decimal MB. The 30-minute and one-hour estimates multiply the ten-minute byte count by three and six before rounding.

Use the tag's `make check` fixture binaries with `bash tools/Profile.sh` and FFmpeg with drawtext. Repeat with `-t 600` in place of `-t 60`. The encoder gets synthetic scrolling 20 px text at 2560 × 1440 and 10 fps plus a 440 Hz tone at 48 kHz. The final two seconds hold the picture. In both runs Tesseract matched 38 repetitions of the test phrase at `00:30.500`. The input comes from a file. Live screen capture and microphone delivery remain unmeasured here.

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
| [Session.lean](../proofs/Session.lean) | Swift pointer bounds, setup and track conditions, Rust command scope, half-open event windows, bounded focus intervals media validity, audio disclosure and playback steps |
| [Recording.tla](../proofs/Recording.tla) | Finite protocol model with review, cancellation, display change before start, two saved events, interruption, publication and matching export receipts |
| [Playback.tla](../proofs/Playback.tla) | Play, pause, seek cancellation, audio availability and restoring a review |
| [Export.tla](../proofs/Export.tla) | File changes during a probe, review, staging and receipt verification |

Lean checks pure rules. The build compares emitted files during `make check`. TLC explores a separate model. Neither tool proves the compiler, the translation to source strings, macOS interfaces or the whole application. See [verification notes](Verification.md) for field checks.
