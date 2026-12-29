How to set up, check, commit, install and release. A fresh checkout should explain what to preserve, which parts can change and how to observe the difference. Start from [the goal](Goal.md). The [decision record](CommandDesign.md) explains why some tempting features were removed. Keep each decision beside its owner and replace outdated guidance there.

## The product boundary

The menu is one CLI client. A host may use the CLI without launching the menu. An agent can review a single authorized input without enumerating the library. Integrations belong in their host projects. Keep [the protocol](HostEvents.md) and [the agent skill](../skills/spkaloud/SKILL.md) usable by a stranger with no access to the original development environment.

Three field observations drive the next checks.

- A command can succeed against an older installation or the wrong library. Start a fresh shell with a different PATH and recording home. Use the pinned executable and input to recover the same evidence.
- Feedback can occur over a still image. A shortlist is useful for triage. For a complete review, examine every page with its audio. Check a note exactly on a minute boundary, including the lead-in. The overlapping context must not duplicate the note.
- A reply or button press can look like success. Reproduce the action and inspect the resulting frame. Distinguish missing input telemetry from a measured zero, a submitted note from a synced note, and a host claim from an observed change.

## Set up

Building needs macOS 15, Xcode command line tools, Rust and the Lean version in `lean-toolchain`. Checks also need Node 22.18 or later, [pnpm](https://pnpm.io/installation) and FFmpeg.

```sh
pnpm --dir site install --frozen-lockfile
make hooks
make -j4 check
```

`make hooks` turns on the Git hooks in `.githooks`. A commit runs `make lint`, which covers comments, documents, formatting and site code. A push also runs clippy, unused dependencies, dependency advisories and generated sources. The hooks never build the app, so run `make -j4 check` before a change to recording, review or the menu is pushed, and `make site-check` for the site.

Write scripts in TypeScript, or in Rust when the app build needs them, because Homebrew builds without Node. Shell stays in the Makefile recipes and the two hooks. `make comments` rejects `.py` and `.sh` files.

Model checks need Java and download TLC once. `make check` builds [awiki](https://github.com/corca-ai/awiki), cargo-shear and cargo-deny into `target/tools` once.

Run `make -j4 check-listening` to repeat the hidden player check with synthetic media. It builds the test player, fixture helper and shared CLI tools. The full `make check` also builds the app and signed capture helper and runs the same player check last. If the audio clock stops, the check tries silent preview and still reports failure. Check the Mac’s sound output. On a closed laptop, try the focused check with the lid open. [The same player recovered in one session](records/CheckExperiments.md#checking-the-player-with-the-lid-open). A moving clock cannot establish that a person heard the audio.

## Local builds

`make run` builds the menu and its sibling commands in `target/local`. The development menu has one launch path (`target/local/spkaloud Dev.app`) and a distinct bundle ID (`com.spilist.spkaloud.dev`). `make run` checks the live executable path. The version and development flags appear under Quit. Use `make run DEBUG=1` for aggregate diagnostics. The development bundle carries the flag across a Launch Services restart. Quit and run `make run` to clear it. A release bundle never receives that setting from Make.

When changing launch or permissions, quit the idle development menu, then run `open -b com.spilist.spkaloud.dev`. Verify the same executable path with `ps -p "$(pgrep -x spkaloud)" -o comm=` and check the flags in the menu again. Keep benchmark binaries outside launchable app bundles. A temporary interactive app must have its own bundle ID. Remove it after measurement.

`make app`, `make run` and `make install` automatically select an Apple Development identity. Exactly one valid identity signs the menu, CLI and capture helper. With none, the default is ad hoc. Multiple identities or a failed lookup require explicit selection. Set `SIGN_IDENTITY` to a specific certificate fingerprint to disambiguate or to `-` to opt out. All executables are signed and verified in a temporary bundle before updating the app. A signing failure leaves the current app untouched. From a background session such as tmux or an agent, the build signs through the logged-in desktop session, so someone must be logged in. Approve codesign there if Keychain asks. Plain bundle and Homebrew builds default to ad hoc.

For local upgrades, verify the installed bundle before swapping it. The new and previous apps, CLI tools and capture helpers must each satisfy the corresponding designated requirement in both directions. An ad hoc predecessor allows a first transition to certificate signing. In a temporary prefix, a locked keychain prevented signing and left the existing bundle intact. An explicitly ad hoc upgrade worked for an ad hoc predecessor. A signed development copy accepted a second copy of the same build and rejected an ad hoc replacement. This verifies matching and failure handling, not consent after an update. A change of signing identity can require fresh macOS approval. The Input Monitoring toggle alone cannot verify access for the running build. Check the menu and the active session's `input` field in `spka status`. The installed, development and Homebrew copies may have different permissions.

Copies that share a bundle ID also share one TCC record and LaunchServices resolution. A cached, temporary or test build with the production bundle ID can become the copy `open` launches and hold the Input Monitoring grant; the intended app then fails the requirement without a prompt. Unregister unused copies, confirm LaunchServices resolves the intended bundle, and reset `ListenEvent` for that identifier before requesting access again. A fixture cannot prove this OS boundary.

After quitting the development menu, run `open "$PWD/target/local/spkaloud Dev.app" --args --request-input` to ask from the development app itself. This runs the same interaction opt-in as the menu. Do this only when the person has asked to enable interactions. Ordinary launches query the current setting. Running `spka actions` from a terminal can query a different process identity. Check the menu after relaunch, then the live recording status for the effective mode.

`make hardened SIGN_IDENTITY=-` rehearses packaging in `target/hardened`. `make distribution SIGN_IDENTITY=FINGERPRINT` requires a valid Developer ID Application certificate, requests a secure timestamp for each signature and stages the app in `target/distribution`. It does not install, notarize or upload the app. See [Apple's signing guide](https://developer.apple.com/documentation/xcode/creating-distribution-signed-code-for-the-mac/).

## Before the next release

1. Commit the version, then run `make release-check`. It runs every check, including the models, and fails if one is skipped. It also builds a clean clone with only Rust and Swift, as Homebrew does, and upgrades a copy of the installed app with your certificate. Check consent separately from the menu and a host. See [local builds](#local-builds).
2. With explicit permission, try a short, non-sensitive session. Cancel a note, save another on an earlier frame and end recording. Reopen the pinned input in a fresh shell and verify the exact crop, words, time and sound. Record only the result in project documentation.
3. Check the experience from a clean installation using the public synthetic example. Follow [release review](#release-review) before publishing. A development build uses a pre-release suffix in Cargo, the CLI and menu. Keep the formula pinned to the published tag until release. Update Cargo.toml, Cargo.lock, the formula and both READMEs together for a stable version.

## Release review

Describe one way a user could fail even if every command succeeds. Follow the entire path from installation to another person finding the moment.

1. Review both READMEs, menu, CLI, media and repository description together. Keep contributor documentation in English. Keep customer-specific setup in its host project.
2. Run the documented sample with the built CLI. Listen and compare the two frames to the events. Never commit private recordings or logs.
3. Publish only when requested, with `make release TITLE='…' NOTES=file`. It repeats `make release-check`, then pushes main and the tag together, creates the GitHub release and compares the published main and About text with the README. Do not tag or publish by hand, because that skips the checks.
4. When a host depends on a new capability, publish spkaloud first and confirm the installed `spka --version --json` reports it before releasing the host. Check old host with new spka and new host with old spka. The old host must keep working, and the new host must explain the required update instead of failing silently.
4. Read both rendered READMEs, open all media and try the sample from a clean checkout. Test the published tap separately from a local build. Report synthetic and physical checks separately.

`make site-check` checks the example against Cargo and a local CLI when available. It also checks both README release links and the stable Cargo version against the Homebrew tag.

## Look for duplication

For optional duplication review, run `make nose.toml` after changing generated paths, then `nose query . all --mode syntax` from the repository root. The exclusions come from the Makefile's output comparisons and are relative to the analysis root. Confirm that the tool recognizes four Lean files and three TLA+ files. Repeated lines are review leads only. They say nothing about semantic equivalence.

## Working across machines

Send one bounded question, the base commit, owned paths and the expected observation. Return a commit, command, result and unverified assumptions. Recheck the diff and the affected boundary on the integrating Mac. A remote worker can examine a model, documentation or a portable algorithm. ScreenCaptureKit, Keychain, signing and AppKit need macOS. A fixture cannot prove permission retention.

A machine may keep an optional, ignored `.local/Handoff.md` with local blockers and commands. Recheck observations at session start. Keep essential decisions and reproducible evidence in the tracked docs. Never copy chat transcripts, credentials, private media or user event logs into the repository. A local note is neither a permission grant nor a shared task queue.
