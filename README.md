# spkaloud

[Website & Docs](https://spkaloud.stdy.blog) · [한국어](README.ko.md) · [Install](#install) · [CLI](#cli) · [Measurements](#measurements) · [llms.txt](https://spkaloud.stdy.blog/llms.txt) · [MIT](LICENSE)

**Record your Mac screen and voice. Show your agent what happened before and after a problem.**

“I closed the preview on slide eighteen. Why am I back on slide one?”

[![Open the sample showing slide 18 at 1.8 s and slide 1 at 2.2 s](docs/media/review.png)](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/sample/2026-12-17-06-04-46-633/recording.mp4)

[5-second sample · 69 kB](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/sample/2026-12-17-06-04-46-633/recording.mp4) · [Review it with your agent](#cli)

The app keeps recordings and events local. It copies instructions and a path to the clipboard. Check where your agent processes files before pasting.

## Install

Requires macOS 15+ and [Apple command line tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/) with the macOS 15.2+ SDK. If needed, run `xcode-select --install` first. No Apple Developer account required.

**Homebrew** builds [the stable 0.5.0 release](https://github.com/spilist/spkaloud/releases/tag/v0.5.0) on your Mac. Review [the formula](Formula/spkaloud.rb) before trusting it. Skip the trust command on older Homebrew versions that lack it.

```sh
brew tap spilist/spkaloud https://github.com/spilist/spkaloud.git
brew trust --formula spilist/spkaloud/spkaloud
brew install spilist/spkaloud/spkaloud
spka --version
spka menu
```

Look for the speech bubble in the menu bar. Quit before running `brew upgrade spilist/spkaloud/spkaloud`. Rebuilding a locally signed app can trigger new permission prompts. Uninstall with `brew uninstall spilist/spkaloud/spkaloud`. Recordings stay in `~/Movies/spkaloud`.

**Development build 0.6.0-dev** adds sound cues, playback progress, resume and checks for changed files on export. To try these examples, quit the installed menu and run `make run` from the checkout. Use `target/local/spkaloud Dev.app/Contents/MacOS/spka` for its CLI.

<details>
<summary>Build without Homebrew</summary>

Install [Rust 1.89+](https://rustup.rs/), Git and Make. The first build needs internet access. Lean, Java and FFmpeg are unnecessary at runtime.

```sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
make install
"$HOME/.local/bin/spka" menu
```

The app installs in `~/Applications`. Add `~/.local/bin` to your PATH for the CLI. Quit before `git pull --ff-only` and `make install`. To uninstall, remove the app and CLI link.

For local development, quit any running copy and use `make run DEBUG=1`. Look for **Dev · Debug** under Quit. Both `make run` and `make install` use the sole valid Apple Development identity when available. With none, they default to ad hoc signing. With several, set `SIGN_IDENTITY` to a certificate fingerprint or `-` for ad hoc signing. Unlock the login keychain if prompted. Changing from ad hoc signing can require fresh permissions. An incompatible update of a certificate-signed copy stops before replacement. Run `make run` after quitting to disable diagnostics.

</details>

## Record your first minute

[![Choose a window, narrate, stop and copy a review request](docs/media/guide-en.png)](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-en.mp4)

[12-second silent walkthrough](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-en.mp4) · Choose **Window…** for one window or **Application…** for multiple windows on the same display. Drag to record a **Selected Portion…** or press Esc to cancel. Stop with **⌃⌥S** or the menu.

### Point to the problem

The menu bar shows the timer and **Note ⌃⌥A** when the shortcut is available. While recording, press **⌃⌥A** or choose **Annotate Frame…**. If the moment just passed, use **← / →** before drawing to choose a recent scene. Arrows appear when earlier previews are available, up to five seconds back. Drag a rectangle and press **Return**. Type a note first if useful, or just keep talking. **Esc** cancels. The microphone stays on if enabled. The underlying app can keep changing.

When the menu bar is hidden, a small indicator can show elapsed time and the available shortcut over a captured window or a verified separate app. Display and region recordings keep the status in the menu bar to avoid filming the indicator.

A checkmark briefly replaces the recording icon after the note reaches disk. Click an orange square in review or open **Notes** to jump to any mark, even when several overlap. Use the five-second rewind button to replay the lead-in within your selection. Vertical bars mark host events. Hover to see their names. Choose **Movie + Events** to include them in an excerpt. Explicit notes are saved separately from the movie even with Interactions off.

### First-run permissions

![Only screen access is required. Allow microphone for narration and Input Monitoring for clicks.](docs/media/permissions-en.png)

These illustrations simplify the macOS and app prompts. Check **System Settings → Privacy & Security** if blocked. The macOS capture indicator may appear during area setup. Wait for the **red timer** to speak.

- **Voice** · The menu icon responds to microphone level. During a menu recording, look for a warning after 30 seconds of very low input or when less than 256 MiB is free. System audio is excluded. With Reduce Motion or a CLI-initiated recording, the icon stays still.
- **Interactions** · Optional on macOS 15.2+. Logs pointer actions and, for apps and windows, selected commands and typing activity. Automatic events omit typed characters and clipboard contents. The movie may still show private documents or notifications.

The development and installed apps have separate Input Monitoring permissions. Choose **Interactions → Request Access for This App…**. If no prompt appears, use **Show This App in Finder**, allow that copy in System Settings and relaunch it. During recording, `input: off` in `spka status` means that session has no interaction log.

## Review the feedback

After stopping, choose **Copy Original Review Request** and paste into a local agent. The request points to the recording folder including its events.

For an excerpt, choose **Review Recording…**. Pick an earlier session in **Recent Recordings** or select **Open Movie or Folder…** for a recording folder, an excerpt folder or a local MOV or MP4. Selecting a folder includes its events. Selecting only the movie skips them.

Open Recent Recordings for thumbnails and audio levels. Hold ⌥ while choosing a recording to copy its original review request. Hover over the timeline to preview, pinch to zoom and scroll sideways to pan. **Select All** restores the full timeline and keeps your place.

![Synthetic timeline with a 0.9–3.6 second selection and a blue playback mark up to 2 seconds](docs/media/controls-en.png)

**Unplayed sound** plays from the first remaining sound in your selection. It keeps the pauses that follow. The line under the waveform shows measured sound played with audio enabled. The counter skips unavailable audio and the player flags it separately. **Recording gaps** takes you to missing input marked in red.

Reopen the same recording from the menu to return to your last position, zoom, selection and export choice. Only the last review stays in memory until you quit. The player stays paused when reopened.

1. Click a blue dot to seek to an action. Drag the blue handles to select a range. Space loops it, arrows step 0.1 s, and I and O set the bounds.
2. Choose video with sound, silent video, audio alone or a movie with its events. Choices depend on the tracks available.
3. Choose **Save & Copy Request…** and paste into your local agent. Events require a separate choice and may contain data supplied by other apps.

> Find where I described a problem. Compare the screen before and after. Separate what I said from what you saw and what you inferred. Tell me if you couldn't hear the audio.

Check the picture and sound before sharing externally. You can attach MP4 in clients with [OpenAI Video Understanding](https://help.openai.com/en/articles/20001708-analyze-uploaded-videos-with-video-understanding). Audio delivery depends on the model and client. Export an H.264 copy if HEVC is unsupported.

## CLI

**Try the sample without capture permissions.** Run this from a [checkout](https://github.com/spilist/spkaloud) with `spka` on your PATH. The production encoder recorded synthetic frames and an eSpeak voice. Host events place the preview closing at 1.958 s and the editor returning to slide 1 at 2.121 s.

```sh
(
  export SPKA_HOME="$PWD/docs/sample"
  spka inspect latest
  spka moments latest
  spka around latest 1958
  spka review latest --out pages
  spka overview latest overview.png
  spka events latest 1800 2200
  spka frame latest 1800 before.png
  spka frame latest 2200 after.png
  spka clip latest 1550 2000 cut
  spka compare latest ./cut
)
```

The last command matches `closePreview` at 1.958 s in the recording to 0.408 s in the cut. Both inputs use the same review commands. This checks alignment. To verify a fix, compare with a second recording and inspect the resulting screen.

[See the contact sheet produced by these commands](docs/media/overview.png)

**For agents** · Prefer the recording the user named. `spka inspect latest` returns one JSON line for the newest complete session with ID, paths, peak dBFS, event counts and notes. Pin that ID for subsequent calls. `events ID START END` includes the start and excludes the end in milliseconds. `frame` refuses to overwrite a file. Start a capture or upload content only when asked.

| Review one session | Command |
|---|---|
| Open the review window at an exact time | `spka open "$ID" 0:01.958` |
| Keep evidence inside a chosen interval | `spka around "$ID" 1958 1900 2100` |
| Find bursts of changes or interaction | `spka moments "$ID" 0:01 0:04` |
| Extract frames, audio and an action summary | `spka around "$ID" 1958 --out evidence` |
| Align the same action before and after a fix | `spka compare "$BEFORE" "$AFTER" 1958 2430 --out pair` |
| Match one shared host event | `spka compare "$BEFORE" "$AFTER" --event request.sent` |
| Omit sound and events | `spka silent "$ID" 1000 3000 cut.mp4` |
| Compare sampled changes, actions and mic levels in up to 12 windows | `spka overview "$ID" sheet.png` |
| Listen to the microphone alone | `spka audio "$ID" 0:01 0:04 voice.wav` |
| Save video and events relative to the start of the excerpt | `spka clip "$ID" 0:01 0:04 excerpt` |

Use `spka events ./excerpt` to read the rebased events. A movie path alone excludes adjacent files. See [command design](docs/CommandDesign.md).

**Save the input you reviewed.** The menu checks for changes before saving. On the CLI, keep the `inputRevision` from `spka inspect "$ID"` when you begin review. Append `--if-revision "$REV"` after the destination for `video`, `silent`, `audio` or `clip`, with `REV` set to that value. If the files change, reopen the recording and check your selection. The receipt’s `includesAudio` tells you whether the excerpt contains sound. A recording folder without a positive microphone declaration exports video without sound.

**Find sound on a still screen.** In the player, choose a time range under **Sound** to move the playhead without changing the export selection. In `spka moments "$ID"`, `soundMs` lists measured sound ranges in milliseconds. They can include noise and miss quiet words. A null value means no usable meter readings. Check `captureGapsMs` for missing input. A null gap list means locations are unavailable.

**Review a long recording.** Run `spka review "$ID" --out pages` for a timestamped sheet and matching audio when available. An orange square below a thumbnail counts notes in that interval. Follow the `annotations` argument arrays to inspect each marked time. Follow `next` until null. Each page covers one minute plus up to two seconds of context on each side. Pass START END before `--out` to restrict every page. Omit `--out` to preview the plan without writing files. `moments` keeps every explicit note in the interval, samples up to 24 other candidates and reports gaps in `outsideDefaultWindowsMs`.

**Resume after an interruption.** Read `rangeMs` and `nextAtMs` in the last `page.json`. Use the original input and bounds, for example `spka review "$ID" --at 60000 --out pages`. A null offset ends extraction. Report only what you actually saw and heard.

**Review in one pass.** `spka review "$ID" --all --out pages` prints one private JSON line per page. Read `userNotes` for the person's own words. The final line includes `hostReport` when the [connected app](docs/HostEvents.md) reported request activity. Compare its claims with the actual screen. Neither field is saved in the page manifest.

Match each column in `timeline` to the same time window. Check `audioWithoutIndexedChangeMs` for sound over a still screen. A × count groups identical samples. Review audio defaults to mono WAV at up to 16 kHz. If the reviewer accepts FLAC, use `spka review "$ID" --all --flac --out pages` to compress the same samples without losing speech or pauses. Pages under 4.608 seconds including context use WAV. Read the `audio` path in each result. Check `paddedMs` and `captureGapsMs` for gaps. Use `spka audio` for the original rate.

**Focus on one area after recording.** Run `spka review "$ID" --crop pick --all --out focused`. Drag across the recorded frame. Esc cancels. The rectangle stays fixed even when the window moves. The original, audio and event log stay unchanged. Check those separately before sharing.

**Near a note?** Run `spka around "$ID" 03:25`. Each nearby note in `annotations` offers `exact` for the marked frame and `context` for up to a minute before and after the note. Replace `NEW_DIR` with a fresh folder. If interactions are off, a note about a shortcut is the person's account of it.

Start with an empty output folder per recording. Use `source.id` from the receipt for library recordings. For other inputs, keep the original path privately. Repeat a command to verify and reuse a page (`reused: true`). Changed page plans get a separate folder. A different movie or damaged page requires a fresh destination.

The `next` array contains arguments for spka. `coverage` distinguishes missing, damaged and available logs. A null action count means there is no measurement. `open` opens the entire input and waits for the window to close. Use a cut for a restricted handoff.

Times accept milliseconds or `M:SS.mmm`. Sampling can miss brief changes. Signal levels do not detect speech. Review both the video and the host event data before sharing. [Review workflow](docs/Reviewing.md)

Media commands accept local MOV/MP4 paths in place of IDs. `around` normally uses up to 1.5 seconds on either side. At an annotation, it includes up to five seconds before the mark and continues through the note and 1.5 seconds beyond it. Omit `--out` for just the evidence references. Omit the two comparison times only when one shared event uniquely matches by kind and JSON data. Open the reported `comparison.html` locally to inspect both sides before deciding whether the fix worked.

To enable the optional workflow, copy the [spkaloud skill folder](skills/spkaloud) into a skill directory your agent reads. The app does not install it.

[Optional agent skill](skills/spkaloud/SKILL.md) · [Review example](docs/Reviewing.md) · [Sandbox experiment](docs/Isolation.md)

For an interrupted session, check `spka recent` and try `spka recover "$ID" recovered.mp4`. Recovery writes a new file and requires a readable fragment.

### Capture targets, host apps and agents

For host apps, [pin the installation](docs/HostEvents.md#pin-one-installation) with `spka --version --json`. After recording, `spka inspect "$ID"` gives you a `reviewCommand` array that works across shells.

Run `spka start --pick window` in a separate process. Keep it running and set the shell variable `ID` once from the first ready response’s `id`.

| Action | Command |
|---|---|
| Build a host adapter | `spka event --help` · [Host contract](docs/HostEvents.md) |
| Mark the current frame | `spka annotate "$ID"` · [Follow the result](docs/HostEvents.md#follow-a-note) |
| Check the active session | `spka status` |
| Attach a view change | `spka event "$ID" view '{"id":"settings"}'` |
| End that session | `spka stop "$ID"` |

`spka start` defaults to picking a window with the mic on. Add `--screen-only` to omit audio. Choose at most one target. Hosts can add `--stop-on-stdin-eof` to [stop recording when the host exits](docs/HostEvents.md#bind-a-recording-to-the-host-lifetime).

| Option | Scope |
|---|---|
| `--pick app`, `--pick window`, `--pick display`, `--pick region` | Interactive selection |
| `--app NAME` | One running app by exact name or bundle ID on the main display |
| `--window ID`, `--display ID`, `--display main` | A specific window or display |
| `--region 10,20,800,600` | x, y, width, height in points from the main display’s top left |

Stop sending events if the session changes. Retrying a lost reply can duplicate events. An ID does not authenticate the caller. To change storage, set the same `SPKA_HOME` for all processes.

`spka list` includes incomplete sessions. `spka latest` selects the newest valid recording. `spka actions` reads settings. Use `spka actions on` or `off` to change them.

`moments` prioritizes explicit annotations. The `rect` on an `annotation` event contains x, y, width and height as fractions measured from the top left. At the exact event time, e.g. `spka around "$ID" 1250 --out detail`, the output includes one crop per mark in log order (`region-1.png`, `region-2.png`, …) alongside the original frames.

## Measurements

**5.70 MB for a minute of scrolling text.** The recorder encoded a synthetic 2560 × 1440 desktop at 10 fps with a 48 kHz tone. No video drops were reported. Real size depends on motion, resolution and sound.

| Measured on an Apple M1 Max | Result |
|---|---:|
| App, CLI, helper and icon | 2.19 MB |
| Synthetic one-minute video with 200 ms popups | 20 of 20 sampled |
| Scan time with a blinking distractor | 1.49 s |
| CLI status median | 3.86 ms |
| Host event write median | 7.22 ms |

The 1280 × 720 fixture repeats one kind of popup at 10 fps. Detecting real product defects is a separate question. The bundle and CLI numbers are from 0.6.0-dev. Each command ran 50 times in each of five synthetic sessions. The table shows the median of the five session medians.

[100 cycles, recording CPU and estimated power, accelerated 15-minute workload](docs/Measurements.md)

## What the implementation guarantees

Rust owns sessions, commands and archives. Swift uses AppKit, ScreenCaptureKit and AVFoundation. Lean 4 generates executable rules for both languages. TLA+ checks the ordering of concurrent steps in a finite model.

- **Selection** starts with the chosen action. Area selection requests a drag before screen lookup. The crop must fit the display.
- **Readiness** requires video and, when requested, microphone samples. The interactive setup gate requires confirmation before constructing the recorder.
- **Pointer bounds** for screens and areas are independent of window metadata. App and window recordings omit points if ownership cannot be verified.
- **Scope** limits automatic command events to app and window sessions.
- **Completion** requires a positive duration and a nonempty file whose byte count matches its manifest. The model checks that acknowledgements follow saves and publication follows media completion.

These claims cover the generated rules and the modeled protocol. OS permissions, physical capture, the code generators themselves and power-loss durability are outside those proofs.

[Development and measurements](docs/Measurements.md) · [Principles](docs/Principles.md) · [Architecture](docs/Architecture.md) · [Verification](docs/Verification.md) · [Design references](docs/Research.md)
