# Architecture

A menu, a terminal and an optional host use the same local command interface. The app bundle contains the menu, the Rust CLI and a macOS media helper. No daemon runs between sessions.

    Menu ───┐
    Shell ──┼─ spka ─┬─ session ── capture helper ── ScreenCaptureKit / AVFoundation
    Host ───┘        ├─ archive ── local files
                     └─ review ─── media helper ──── AVFoundation / AppKit

| Owner | Responsibility |
|---|---|
| [main.rs](../src/main.rs) | Arguments, storage root, sibling executable discovery and command routing |
| [session.rs](../src/session.rs) | One writer per directory, session IDs, clock, events, local socket and completion |
| [archive.rs](../src/archive.rs) | Exclusive naming, publication, validity and lookup |
| [review.rs](../src/review.rs) | Diagnostics, time windows, event offsets, overview and publication of excerpts |
| [Menu.swift](../native/Menu.swift) | Localized UI, shortcut, accessibility preferences and clipboard |
| [Selection.swift](../native/Selection.swift) and [Start.swift](../native/Start.swift) | System picker, region geometry, permission prompts and confirmation |
| [Capture.swift](../native/Capture.swift) and [Media.swift](../native/Media.swift) | Apple capture, encoding, frame sampling and media export |

## From selection to a saved recording

A window tracks one window ID. Reopening it can create another ID. An application filter can include other windows of that application on the chosen display. A display or region can show other apps and notifications. The recorder never switches to following the foreground app.

Region selection starts with a drag on one display. Its bounds are checked again after permission prompts. A first interactive region or newly granted microphone can require confirmation. The preparation stream discards its samples. A writer needs a start permit. The ready message follows the first accepted video sample and any required microphone sample.

The CLI locks the recording root, starts the helper and waits for readiness. It derives the folder name from local start time. It then accepts local commands on `.control`. Elapsed time uses an uptime clock relative to the first video sample. Event timestamps include processing delay. The writer syncs host events before acknowledgement and automatic interactions at finish. It syncs the movie, renames it, then publishes the manifest last. An interruption can leave partial files. Never infer completion from a filename alone.

The menu observes a specific live ID. A new attempt clears the previous binding. A completed recording can be opened after a restart, but a review request or export requires an observed ID matching a validated completion. The menu rechecks the pinned ID before copying. The last valid archive entry is never a substitute for a failed attempt.

## Optional host contract

An adapter belongs to its host. Connect only with consent, bind to the ready ID once and pass arguments separately, for example `spka event "$ID" view '{"id":"settings"}'`. Stop sending on mismatch. Never silently follow another recording. A lost reply can mean an event already reached disk. Send opaque identifiers, avoid automatic retries and keep recording failures out of the host's critical path. The ID guards against stale commands. Processes under the same user account remain trusted.

Automatic activity has a separate boundary. [Activity.swift](../native/Activity.swift) checks consent, secure input, scope and ownership. Displays and regions use geometry. Windows and apps require verified ownership. [activity.rs](../src/activity.rs) reconstructs only permitted shapes. The event log can contain normalized coordinates, commands and typing activity. Host events carry caller-supplied JSON and the video can show sensitive content.

## Review and export

The manifest stores one-second microphone peaks and summaries of missing samples and sustained high peaks. The menu meter updates at most four times per second. No speech recognition runs. The overview samples at most 48 frames across twelve windows and pairs visual differences with interaction counts and microphone levels. It can miss short changes.

A single time parser accepts integer milliseconds or minutes and seconds. Events within the half-open range are rebased for export. The helper decodes the selected audio to PCM for both WAV and video export. Video is re-encoded. The CLI prepares a private sibling directory and renames the result exclusively after success. Inspect both movie and log before sharing. Trimming cannot redact what is visible or audible inside the chosen range.

See [verification](Verification.md) for the executable rules and their limits.
