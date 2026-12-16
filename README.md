# spkaloud

[한국어](README.ko.md) · [Install](#install) · [CLI](#cli) · [Measurements](#measurements) · [MIT](LICENSE)

**Record your Mac screen and voice. Show your agent what happened before and after a problem.**

“I closed the preview on slide eighteen. Why am I back on slide one?”

[![Open the sample showing slide 18 at 1.8 s and slide 1 at 2.2 s](docs/media/review.png)](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/sample/2026-12-17-06-04-46-633/recording.mp4)

[5-second sample · 69 kB](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/sample/2026-12-17-06-04-46-633/recording.mp4) · [Review it with your agent](#cli)

Recordings and interactions stay on your Mac. **Copy Review Request** copies instructions and local paths. The app never uploads your recording.

## Install

Build from source on macOS 15+ with [Apple developer tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/) (macOS 15.2+ SDK), [Rust 1.89+](https://rustup.rs/), Git, Make and internet for the first build. Run `xcode-select --install` first if Apple’s tools are missing.

```sh
git clone https://github.com/spilist/spkaloud.git
cd spkaloud
make install
open "$HOME/Applications/spkaloud.app"
```

Look for the speech bubble in the menu bar. The app installs in `~/Applications` with a CLI link at `~/.local/bin/spka`. Local builds need no sudo, Apple Developer account, Lean, Java or FFmpeg.

<details>
<summary>Updates, signing and removal</summary>

Quit spkaloud before running `git pull --ff-only` and `make install` again. An ad hoc rebuild can trigger new permission prompts. If you already have a suitable identity in Keychain, use `make install SIGN_IDENTITY="Apple Development"` consistently. Use the same copy of the app each time. Do not move the app without updating the CLI link.

To remove it, quit the app, remove the shortcut and move the app to the Trash. Your recordings stay in `~/Movies/spkaloud`.

</details>

## Record your first minute

[![Choose a window, narrate, stop and copy a review request](docs/media/guide-en.png)](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-en.mp4)

[12-second silent walkthrough](https://github.com/spilist/spkaloud/raw/refs/heads/main/docs/media/guide-en.mp4) · Choose **Window…** for one window or **Application…** for multiple windows on the same display. Drag to record a **Selected Portion…** or press Esc to cancel. Stop with **⌃⌥S** or the menu.

### First-run permissions

![Only screen access is required. Allow microphone for narration and Input Monitoring for clicks.](docs/media/permissions-en.png)

These illustrations simplify the macOS and app prompts. Check **System Settings → Privacy & Security** if blocked. The macOS capture indicator may appear during area setup. Wait for the **red timer** to speak.

- **Voice** · The menu icon responds to microphone level. System audio is excluded. With Reduce Motion or a CLI-initiated recording, the icon stays still.
- **Interactions** · Optional on macOS 15.2+. Logs pointer actions and, for apps and windows, selected commands and typing activity. Typed characters and clipboard contents stay out of the log. The movie may still show private documents or notifications.

## Review the feedback

After stopping, choose **Copy Review Request** and paste into an agent on this Mac. Check **Open Last Recording** for notes about a quiet microphone or missing events. An empty pointer log can also mean you did not move the pointer.

> Find where I described a problem. Compare the screen before and after. Separate what I said from what you saw and what you inferred. Tell me if you couldn't hear the audio.

Check the picture and sound before sharing externally. You can attach MP4 in clients with [OpenAI Video Understanding](https://help.openai.com/en/articles/20001708-analyze-uploaded-videos-with-video-understanding). Audio delivery depends on the model and client. Export an H.264 copy if HEVC is unsupported.

## CLI

**Try the sample without capture permissions.** After installation, run this in the repository root. The production encoder recorded synthetic frames and an eSpeak voice. Host events place the preview closing at 1.958 s and the editor returning to slide 1 at 2.121 s.

```sh
export PATH="$HOME/.local/bin:$PATH"
(
  export SPKA_HOME="$PWD/docs/sample"
  spka inspect latest
  spka events latest 1800 2200
  spka frame latest 1800 before.png
  spka frame latest 2200 after.png
)
```

**For agents** · Prefer the recording the user named. `spka inspect latest` returns one JSON line for the newest complete session with ID, paths, peak dBFS, event counts and notes. Pin that ID for subsequent calls. `events ID START END` includes the start and excludes the end in milliseconds. `frame` refuses to overwrite a file. Start a capture or upload content only when asked.

### Capture targets, host apps and agents

Run `spka start --pick window` in a separate process. Keep it running and set the shell variable `ID` once from the first ready response’s `id`.

| Action | Command |
|---|---|
| Check the active session | `spka status` |
| Attach a slide change | `spka event "$ID" slide '{"id":"intro"}'` |
| End that session | `spka stop "$ID"` |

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
| Menu app, CLI, helper and icon | 1.26 MB |
| Idle menu physical footprint | 12.0 MiB |
| Short synthetic recordings saved with matching file sizes | 100/100 |
| CLI status median | 2.93–3.30 ms |
| Host event write median | 7.01–7.39 ms |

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
