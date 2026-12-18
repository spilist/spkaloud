# Continue development

A fresh checkout should explain what to preserve, which parts can change and how to observe the difference. Start from [the goal](Goal.md). The [decision record](CommandDesign.md) explains why some tempting features were removed. Keep each decision beside its owner and replace outdated guidance there.

## The product boundary

The menu is one CLI client. A host may use the CLI without launching the menu. An agent can review a single authorized input without enumerating the library. Integrations belong in their host projects. Keep [the protocol](HostEvents.md) and [the agent skill](../skills/spkaloud/SKILL.md) usable by a stranger with no access to the original development environment.

Three field observations drive the next checks.

- A command can succeed against an older installation or the wrong library. Start a fresh shell with a different PATH and recording home. Use the pinned executable and input to recover the same evidence.
- Feedback can occur over a still image. A shortlist is useful for triage. For a complete review, examine every page with its audio. Check a note exactly on a minute boundary, including the lead-in. The overlapping context must not duplicate the note.
- A reply or button press can look like success. Reproduce the action and inspect the resulting frame. Distinguish missing input telemetry from a measured zero, a submitted note from a synced note, and a host claim from an observed change.

## Before the next release

1. Verify a certificate-signed upgrade on a Mac. Keep old and new identifiers stable. Check consent separately from the menu and a host. See [local builds](Verification.md#local-builds).
2. With explicit permission, try a short, non-sensitive session. Cancel a note, save another on an earlier frame and end recording. Reopen the pinned input in a fresh shell and verify the exact crop, words, time and sound. Record only the result in project documentation.
3. Check the experience from a clean installation using the public synthetic example. Follow [release review](Verification.md#release-review) before publishing. A development build uses a pre-release suffix in Cargo, the CLI and menu. Keep the formula pinned to the published tag until release. Update Cargo.toml, Cargo.lock, the formula and both READMEs together for a stable version.

## Working across machines

Send one bounded question, the base commit, owned paths and the expected observation. Return a commit, command, result and unverified assumptions. Recheck the diff and the affected boundary on the integrating Mac. A remote worker can examine a model, documentation or a portable algorithm. ScreenCaptureKit, Keychain, signing and AppKit need macOS. A fixture cannot prove permission retention.

A machine may keep an optional, ignored `.local/Handoff.md` with local blockers and commands. Recheck observations at session start. Keep essential decisions and reproducible evidence in the tracked docs. Never copy chat transcripts, credentials, private media or user event logs into the repository. A local note is neither a permission grant nor a shared task queue.
