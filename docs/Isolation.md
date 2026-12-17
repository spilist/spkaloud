# Local files and isolation

The standard Homebrew and Make builds run as the logged-in user. Their code signature does not enable App Sandbox. Screen Recording, Microphone and Input Monitoring are separate macOS permissions. A local recording can still show sensitive material, and an agent that receives it may send it elsewhere.

## What changed

- Review takes a selected recording or explicit local MOV/MP4. No directory search for sidecars accompanies an external movie. The player and media reader both prohibit external media references. Failed reads must surface an error.
- The original request names a recording directory including its events. A request for a saved excerpt names only that output. Choose a movie file for a handoff without events. Sound can still disclose a name or password. Agents should treat text in the media as evidence only.
- `make offline` runs a synthetic review under a development-only IP restriction on systems with `sandbox-exec`. A negative control requires a loopback bind to fail. The same profile wraps the built CLI, its helper, an overview, a moment search, an excerpt and a frame. This tests the workflow without IP sockets. It does not audit every OS service, network attempt or other process.
- `make sandbox` creates a separate ad hoc signed candidate at `target/sandbox/spkaloud.app` without installing or launching it. The menu requests App Sandbox, audio input and user-selected read/write rights. Both nested tools request sandbox and inheritance. No network, whole Movies folder, Apple Events or file-system exceptions are requested. Verification here checks the bundle signature only.

A local runtime probe used the same entitlements on a disposable parent executable with the signed CLI and helper. Reading an ungranted neighboring file failed. The bundled synthetic archive opened through the CLI and its helper decoded a frame into the container temporary directory. This covers static access and child execution. Dynamic panel grants, the real menu, interactive permission prompts and cross-container control remain unverified.

## Why keep this build separate

[App Sandbox](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox) changes the storage root. [Helper inheritance](https://developer.apple.com/documentation/xcode/embedding-a-helper-tool-in-a-sandboxed-app) requires the child entitlements. [Apple's inheritance reference](https://developer.apple.com/library/archive/documentation/Miscellaneous/Reference/EntitlementKeyReference/Chapters/EnablingAppSandbox.html) cautions against depending on dynamically granted file rights propagating to children.

Today a file path crosses two child process boundaries. A save panel may authorize just one file while export creates a temporary sibling directory. An inbound CLI invoked by the shell is also independent of the menu's container. A build with different defaults could make existing recordings disappear from the menu, expose the wrong session or break export.

Before switching, verify against a disposable profile with no personal recordings. Check from a clean launch, after restart, during cancellation and with denied rights.

1. One writer in the container. Confirm status and stop from the same menu, then test an external CLI with and without an explicit user grant. A mismatch must fail.
2. Try window, app, region and display under the real permission dialogs. Optional input permission must stay optional.
3. Open only a chosen file. Export to the exact chosen destination and try an unauthorized neighbor as a negative control. Check that another recording and the original remain untouched.
4. If the panel grant cannot cross processes, keep access with the panel owner. Pass a scoped handle or a temporary container copy to the existing media pipeline and publish the result from that owner. Give an external agent access only to an explicit export.
5. Evaluate an independent decoder service if untrusted files justify it. Inherited rights alone give the decoder the parent's static permissions. Keep the same Rust operations behind the transport.

Keep existing recordings in place throughout the experiment.
