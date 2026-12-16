# spkaloud

[한국어](README.ko.md) · [Install](#install) · [CLI](#cli) · [Measurements](#measurements) · [MIT](LICENSE)

**Talk through a bug on your Mac. Press ⌃⌥M when it happens.** Later, pull out the exact frame and your note without scrubbing through a long recording.

A **1.27 MB** menu bar app and Rust CLI, measured together on Apple silicon. Video, microphone audio and timestamped events stay on your Mac. No account, server or subscription.

[![Illustrated workflow showing window selection, narration, a bookmark and replay](docs/media/guide-en.gif)](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-en.mp4)

[12-second illustrated guide · MP4](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-en.mp4) · Silent example with simplified menus. macOS permission dialogs vary.

## Install

Build locally on **macOS 15 or later**. Interaction logging requires 15.2 or later.

| Prerequisite | How to check |
|---|---|
| [Apple Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/) or Xcode, with a macOS 15.2+ SDK | `xcode-select -p` and `xcrun --sdk macosx --show-sdk-version` |
| [Rust](https://rustup.rs/) 1.89+ and Cargo | `rustc --version` and `cargo --version` |
| Git, Make and internet access for the first build | `git --version` and `make --version` |

If Apple’s tools are missing, run `xcode-select --install` and finish the installer. After installing Rust, open a fresh terminal. The build uses checked-in generated code. Lean, Java and FFmpeg are only for development.

```sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
make install
open "$HOME/Applications/spkaloud.app"
```

![Terminal installation and the speech bubble to look for in the menu bar](docs/media/install-en.png)

Look for the **speech bubble in the menu bar**. There is no Dock window. The app lives in `~/Applications` and the `~/.local/bin/spka` shortcut runs its bundled CLI. No sudo or Apple Developer account is needed. This is a local, ad hoc signed build.

<details>
<summary>Updates, signing and removal</summary>

Quit spkaloud before running `git pull --ff-only` and `make install` again. An ad hoc rebuild can trigger new permission prompts. If you already have a suitable identity in Keychain, use `make install SIGN_IDENTITY="Apple Development"` consistently. Use the same copy of the app each time. Do not move the app without updating the CLI link.

To remove it, quit the app, remove the shortcut and move the app to the Trash. Your recordings stay in `~/Movies/spkaloud`.

</details>

## Record your first minute

1. Open the menu. Leave **Microphone** on to narrate. Choose **Window…** for one window, or **Application…** to follow windows of the same app on the selected display. **Selected Portion…** lets you drag immediately on one display. Esc cancels.
2. Allow the access you want. If a start bar appears, finish the macOS prompts and click **Start Recording**. Speak when the red timer appears.
3. Press `⌃⌥M` to drop a bookmark, then `⌃⌥S` to stop. Use the menu if a shortcut is unavailable. Choose **Open Last Recording** to replay the movie. The CLI below reads the bookmarks.

During first-time area setup, the app briefly opens a microphone-free stream of the selected area and discards its samples. You may see the macOS capture indicator before recording starts. The bar also appears after new microphone approval in the interactive flow. Returning users normally go straight to recording. System audio is excluded.

**Privacy.** Other windows and notifications can appear in a display or area recording. An application recording can include other documents. Optional **Interactions** uses Input Monitoring. It stores pointer actions and, for apps and windows, selected commands and typing activity. The automatic event log excludes typed characters, raw key codes and clipboard contents. **The movie can still show secrets.** Check the movie, notes and any host-supplied events before sharing.

## Find the moment you meant

Press ⌃⌥M to say “right here” without interrupting your explanation. A bookmark adds a `mark` with elapsed milliseconds to `events.jsonl`. Recording continues. Ask your agent to review five seconds either side of the mark and distinguish what you said from what happened on screen.

With [OpenAI Video Understanding](https://help.openai.com/en/articles/20001708-analyze-uploaded-videos-with-video-understanding) in supported GPT‑6.3 Astra Work or Codex clients, attach a reviewed copy of `recording.mp4` you have permission to share. The video uses HEVC. If your client cannot decode it, export an H.264 copy. Audio delivery depends on the model and client. A timestamp in an answer alone does not establish that the model heard the speech.

## CLI

The menu works on its own. These commands let your agent or script control recording and find the moment you meant.

```sh
export PATH="$HOME/.local/bin:$PATH"
spka start --pick window
```

Leave that terminal open. In another terminal, set the same PATH or use `~/.local/bin/spka`. Copy the string ID from `spka status` into `ID`.

```sh
export PATH="$HOME/.local/bin:$PATH"
spka status
ID=REPLACE_WITH_RECORDING_ID
spka mark "$ID" "Closing preview lost my place"
spka stop "$ID"
spka inspect "$ID"
```

Use a bookmark’s `ms` value from the inspection output instead of the example below.

```sh
spka frame "$ID" 1200 moment.png
```

Folder names reflect local capture start time, e.g. `2026-12-17-09-30-05-123`. Each session has a local folder under `~/Movies/spkaloud/` with `recording.mp4`, `events.jsonl` and, after completion, `manifest.json`. Set `SPKA_HOME` consistently for all processes to change the root.

<details>
<summary>Capture targets, host apps and agents</summary>

`spka start` defaults to picking a window with the mic on. Add `--screen-only` to omit audio. Choose at most one target.

| Option | Scope |
|---|---|
| `--pick app`, `--pick window`, `--pick display`, `--pick region` | Interactive selection |
| `--app NAME` | One running app by exact name or bundle ID on the main display |
| `--window ID`, `--display ID`, `--display main` | A specific window or display |
| `--region 10,20,800,600` | x, y, width, height in points from the main display’s top left |

A host can attach an opaque event with `spka event "$ID" slide '{"id":"intro"}'`. Bind once to the current recording ID. Stop sending if it changes. An ID prevents stale writes but is not an access token. Processes under the same macOS account are trusted. Timestamps reflect receipt, and delivery retries are not deduplicated.

`spka list` includes incomplete sessions. `spka latest` selects the newest valid recording. `spka actions` reads settings. Use `spka actions on` or `off` to change them.

</details>

## Measurements

**97 seconds in 5.72 MB** in one 1440 × 930 full-display MOV recording of reading and scrolling with spoken feedback. That works out to **3.53 MB/min** for this workload. Motion changes the result.

Apple M1 Max, macOS 27.0.1, local arm64 build. [Method and limits](docs/Measurements.md)

| What was measured | Result |
|---|---:|
| Installed app, CLI, capture helper and icon | **1.27 MB** |
| Idle menu process, median resident memory | **45.1 MiB** |
| Status lookup including CLI launch | **3.68 ms** median |
| Bookmark write including CLI launch and data sync | **7.90 ms** median |
| 5 s synthetic HEVC + AAC sample at 640 × 360 | **164 kB**, 0 dropped frames |

Each command ran 50 times. Idle memory comes from the earlier reference build. Screen complexity, machine load and resolution affect results. The sample is not a storage forecast.

## What the implementation guarantees

Rust owns sessions, commands and archives. Swift uses AppKit, ScreenCaptureKit and AVFoundation. Lean 4 generates executable rules for both languages. TLA+ checks the ordering of concurrent steps in a finite model.

- **Selection** starts with the chosen action. Area selection requests a drag before screen lookup. The crop must fit the display.
- **Readiness** requires video and, when requested, microphone samples. The interactive setup gate requires confirmation before constructing the recorder.
- **Pointer bounds** for screens and areas are independent of window metadata. App and window recordings omit points if ownership cannot be verified.
- **Scope** limits automatic command events to app and window sessions.
- **Completion** requires a positive duration and a nonempty file whose byte count matches its manifest. The model checks that acknowledgements follow saves and publication follows media completion.

These claims cover the generated rules and the modeled protocol. OS permissions, physical capture, the code generators themselves and power-loss durability are outside those proofs.

[Development and measurements](docs/Measurements.md) · [Principles](docs/Principles.md) · [Architecture (한국어)](docs/Architecture.md) · [Verification (한국어)](docs/Verification.md)
