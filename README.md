# spkaloud

[한국어](README.ko.md) · [Install](#install) · [CLI](#cli) · [Measurements](#measurements) · [MIT](LICENSE)

**Show your agent what went wrong on your Mac.** Work as usual and talk through the problem. The menu bar app saves your screen, voice and optional interactions locally. Nothing uploads automatically.

## Record your first minute

[![Illustrated workflow showing window selection, narration, stopping and replay](docs/media/guide-en.gif)](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-en.mp4)

[12-second illustrated guide · MP4](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-en.mp4) · Silent example with simplified menus. macOS permission dialogs vary.

Choose **Window…** for one window or **Application…** for multiple windows on the same display. Drag to record a **Selected Portion…** or press Esc to cancel. Press **⌃⌥S** or choose **Stop Recording** when done.

### First-run permissions

![Choose a screen, allow the mic for narration, optionally enable Input Monitoring, then use the start bar if shown.](docs/media/permissions-en.png)

These illustrations simplify the macOS and app prompts. Some may be skipped. If blocked, check **System Settings → Privacy & Security** for Screen Recording, Microphone or Input Monitoring. The macOS capture indicator can appear during area setup. Wait for the **red timer** before speaking.

System audio is excluded. The interaction log excludes typed characters and clipboard contents. The movie can still reveal notifications and other documents. Review the video, audio and events before sharing.

## Find the moment you meant

![An example showing a preview on slide 18 at 11.8 seconds and the editor back on slide 1 at 12.2 seconds.](docs/media/review-en.png)

> Find where I said “back on slide one.” Compare the screen before and after. Separate what I said from what you saw. Tell me if you couldn't hear the audio.

In GPT‑6.3 Astra Work or Codex clients with [OpenAI Video Understanding](https://help.openai.com/en/articles/20001708-analyze-uploaded-videos-with-video-understanding), attach a reviewed copy of `recording.mp4`. Audio delivery depends on the model and client. Use an H.264 copy if the client cannot decode HEVC.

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

## CLI

For agents, start with the existing recording. Start a new capture only when asked. Use the exact string returned in `latest` or the live `id` from `status`.

```sh
export PATH="$HOME/.local/bin:$PATH"
spka latest
ID=REPLACE_WITH_RECORDING_ID
spka inspect "$ID"
spka frame "$ID" 11800 before.png
spka frame "$ID" 12200 after.png
```

`inspect` prints a JSON summary followed by one JSON event per line. Times are elapsed milliseconds. Files live in `~/Movies/spkaloud/<ID>/` as `recording.mp4`, `events.jsonl` and `manifest.json`.

### Capture targets, host apps and agents

Run `spka start --pick window` in a separate process. Keep it running and bind to the first ready response’s `id`.

```sh
spka status
ID=REPLACE_WITH_LIVE_ID
spka event "$ID" slide '{"id":"intro"}'
spka stop "$ID"
```

`spka start` defaults to picking a window with the mic on. Add `--screen-only` to omit audio. Choose at most one target.

| Option | Scope |
|---|---|
| `--pick app`, `--pick window`, `--pick display`, `--pick region` | Interactive selection |
| `--app NAME` | One running app by exact name or bundle ID on the main display |
| `--window ID`, `--display ID`, `--display main` | A specific window or display |
| `--region 10,20,800,600` | x, y, width, height in points from the main display’s top left |

Stop sending events if the session changes. Retrying a lost reply can duplicate events. An ID does not authenticate the caller. To change storage, set the same `SPKA_HOME` for all processes.

`spka list` includes incomplete sessions. `spka latest` selects the newest valid recording. `spka actions` reads settings. Use `spka actions on` or `off` to change them.

## Measurements

**39 seconds in 3.30 MB** for one full-screen MP4 with narration. Motion and resolution affect size.

| Measured on an Apple M1 Max | Result |
|---|---:|
| Menu app, CLI, helper and icon | 1.23 MB |
| Idle menu physical footprint | 12.0 MiB |
| Peak sampled footprint across three processes in a two-minute synthetic recording | 33.5 MiB |
| CLI status median | 2.84–3.10 ms |
| Host event write median | 7.01–7.94 ms |

[100 cycles, recording CPU and estimated power, accelerated 15-minute workload](docs/Measurements.md)

## What the implementation guarantees

Rust owns sessions, commands and archives. Swift uses AppKit, ScreenCaptureKit and AVFoundation. Lean 4 generates executable rules for both languages. TLA+ checks the ordering of concurrent steps in a finite model.

- **Selection** starts with the chosen action. Area selection requests a drag before screen lookup. The crop must fit the display.
- **Readiness** requires video and, when requested, microphone samples. The interactive setup gate requires confirmation before constructing the recorder.
- **Pointer bounds** for screens and areas are independent of window metadata. App and window recordings omit points if ownership cannot be verified.
- **Scope** limits automatic command events to app and window sessions.
- **Completion** requires a positive duration and a nonempty file whose byte count matches its manifest. The model checks that acknowledgements follow saves and publication follows media completion.

These claims cover the generated rules and the modeled protocol. OS permissions, physical capture, the code generators themselves and power-loss durability are outside those proofs.

[Development and measurements](docs/Measurements.md) · [Principles](docs/Principles.md) · [Architecture (한국어)](docs/Architecture.md) · [Verification (한국어)](docs/Verification.md)
