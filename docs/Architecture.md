# Architecture

A menu, a terminal and an optional host use the same local command interface. The app bundle contains the menu, the Rust CLI and a macOS media helper. No daemon runs between sessions.

    Menu ───┐
    Shell ──┼─ spka ─┬─ session ── capture helper ── ScreenCaptureKit / AVFoundation
    Host ───┘        ├─ archive ── local files
                     └─ review ─── media helper ──── AVFoundation / AppKit

| Owner | Responsibility |
|---|---|
| [main.rs](../src/main.rs) | Arguments, storage root, sibling executable discovery and command routing |
| [runtime.rs](../src/runtime.rs) | Resolve the CLI and its siblings, describe the recording home and fingerprint the CLI with the capture helper |
| [session.rs](../src/session.rs) | One writer per directory, session IDs, clock, events, local socket and completion |
| [archive.rs](../src/archive.rs) | Exclusive naming, publication, validity and lookup |
| [review.rs](../src/review.rs) | Diagnostics, time windows, event offsets, overview and publication of excerpts |
| [evidence.rs](../src/evidence.rs) | Candidate ranking, action alignment, media references and incident folders |
| [Visual.swift](../native/Visual.swift) | One change detector for capture buffers and local movies |
| [Annotation.swift](../native/Annotation.swift) | A frozen frame from the active recording |
| [RangePicker.swift](../native/RangePicker.swift) | Review window, jump menus and export choices |
| [Playback.swift](../native/Playback.swift) | AVPlayer, seek completion, playback progress and the last review position |
| [Track.swift](../native/Track.swift) | Visible timeline, playhead, zoom and the selected disclosure scope |
| [Menu.swift](../native/Menu.swift) | Localized UI, shortcut, accessibility preferences and clipboard |
| [Selection.swift](../native/Selection.swift) and [Start.swift](../native/Start.swift) | System picker, region geometry, permission prompts and confirmation |
| [Capture.swift](../native/Capture.swift) and [Media.swift](../native/Media.swift) | Apple capture, encoding, frame sampling and media export |

## From selection to a saved recording

A window tracks one window ID. Reopening it can create another ID. An application filter can include other windows of that application on the chosen display. A display or region can show other apps and notifications. The recorder never switches to following the foreground app.

Region selection starts with a drag on one display. Its bounds are checked again after permission prompts. A first interactive region or newly granted microphone can require confirmation. The preparation stream discards its samples. A writer needs a start permit. The ready message follows the first accepted video sample and any required microphone sample.

Capture scales the entire selection by the display pixel scale, capped at 2560 × 2160 and rounded down to even dimensions. HEVC targets 900 kb/s at up to 10 fps. Optional mono AAC targets 48 kb/s.

The CLI locks the recording root, starts the helper and waits for readiness. It derives the folder name from local start time. It then accepts local commands on `.control`. Elapsed time uses an uptime clock relative to the first video sample. Event timestamps include processing delay. The writer syncs host events before acknowledgement and automatic interactions at finish. It syncs the movie, renames it, then publishes the manifest last. An interruption can leave partial files. Never infer completion from a filename alone.

A new attempt clears the live binding. The immediate review shortcut requires an observed ID and validated completion. A separate explicit selection can pin an older session or a local movie after a restart. A refresh cannot substitute a different selection. Copying the original requires a fresh inspection matching the observed ID or an explicitly chosen recent recording. Copying an excerpt requires a matching export receipt and destination. See [command design](CommandDesign.md) for the workflow.

## Explicit feedback

The recording indicator combines elapsed time with the note shortcut when registered. The Rust owner permits one outstanding annotation and assigns a session-local request number. Swift returns a note or a dismissal to that owner. Only a validated note reaches the log. Only a synced note yields savedAnnotationMs. See [outcomes](HostEvents.md#follow-a-note). The menu registers both shortcuts only while recording and releases them on stop. A recording accepts `annotate ID` through the same session check as stop. The reply acknowledges dispatch. The helper holds the last accepted picture and records the time it froze. Audio continues. The panel suppresses automatic activity and closes on cancellation, display change or stop. Screen samples through 100 ms after dismissal are skipped to avoid capturing the panel. The recorded picture holds still during that interval, so underlying changes can be missed.

The menu process supplies its PID at start. A window filter or a verified different app allows a nonactivating, click-through indicator while the menu bar is hidden. The helper reports eligibility on readiness. Display, region and unknown app scopes never opt in. The menu still checks session ownership, recording phase and shortcut availability.

On a detected change the previous accepted picture may enter a volatile preview buffer. Only one compression job runs, with a minimum 500 ms between attempts. At most ten previews of up to 512 KiB each are retained. Only previews from the preceding five seconds are selectable. The capture queue skips work under load. The note view reads the completed snapshots without waiting for JPEG encoding. A static screen may have no earlier preview.

Return sends a single explicit note. Rust checks both axes in ten-thousandths before publishing normalized coordinates, the selected frame time (ms), freeze time (markedMs), submission time (untilMs) and up to 4096 UTF-8 bytes of text. Host events can arrive during composition. The log is in commit order, so interval readers scan past later timestamps. Review sorts by event time.

## Optional host contract

An adapter belongs to its host. Connect only with consent, bind to the ready ID once and pass arguments separately, for example `spka event "$ID" view '{"id":"settings"}'`. Stop sending on mismatch. Never silently follow another recording. A lost reply can mean an event already reached disk. Send opaque identifiers, avoid automatic retries and keep recording failures out of the host's critical path. The ID guards against stale commands. The [host guide](HostEvents.md) is compiled directly into `spka event --help`. Processes under the same user account remain trusted.

Automatic activity has a separate boundary. [Activity.swift](../native/Activity.swift) checks consent, secure input, scope and ownership. Displays and regions use geometry. Windows and apps require verified ownership. [activity.rs](../src/activity.rs) reconstructs only permitted shapes. The event log can contain normalized coordinates, commands and typing activity. The presence of the data field identifies host events even for JSON null or an event named move. Excerpts remove the transport session ID and rebase the time. Host events carry caller-supplied JSON and the video can show sensitive content.

## Review and export

The manifest stores one-second microphone peaks and summaries of missing samples and sustained high peaks. The menu meter updates at most four times per second. No speech recognition runs. The overview samples at most 48 frames across twelve windows and pairs visual differences with interaction counts and microphone levels. It can miss short changes.

The writer records a byte offset and minimum and maximum event time for each roughly 64 KiB of JSON lines. A note can arrive after host events with later timestamps. Range reads span every potentially matching block and check each timestamp. Older logs and clips without an index use a linear scan.

Each indexed sheet window uses the last explicit note in the log for that window, otherwise the first indexed transition near the highest score plus 1 ms within bounds, otherwise the midpoint. A movie without an index uses up to four image probes per window. A sheet is a sample. Each tile counts notes within its window. A page offers one bounded around command per distinct marked time inside the primary interval, excluding the overlap. At a shared time all crops follow log order. The Notes menu and CLI expose each individual note.

A review folder binds to one local movie revision in `source.json`. The revision hashes filesystem identity, size and change times. This avoids reading the whole movie on each page. A copy or metadata change may require a fresh folder. The revision assumes a stable local filesystem and does not establish content authenticity.

The page directory suffix indexes the request and computed windows. On retry Rust recomputes those windows, takes only the frame observations from the saved page, then verifies the complete receipt and media against SHA-256. A changed plan gets a new directory. The suffix alone never authorizes reuse. A damaged result stays available for inspection.

The review crop is fixed in the displayed frame after rotation. The native picker reuses annotation dragging on one decoded image without starting a capture. Rust validates the normalized rectangle and binds it to the output directory and follow-up commands. Swift rounds pixel edges inward before thumbnail scaling. A focused incident omits additional annotation crops so no frame can widen the chosen region. Audio and events retain their original scope.

An incident owns its requested time. Nearby notes retain their own timing within authorized bounds. The CLI offers exact and wider commands separately. Generated commands with input paths appear only on stdout. Overview windows count host events separately from recorded actions and explicit annotations.

Sequential review reuses the overview renderer at absolute times. Pages own disjoint half-open minute intervals and overlap by up to two seconds per side for context. A request for a narrower interval also bounds context. The next command pins the original ID. Batch review scans the selected log once. It accumulates window counters only for pages with events. Each tick can enter two adjacent contexts. An explicit note has one owner, and the host projection follows log order across page boundaries. Only batch stdout receives note text and the final host report. Memory grows with populated pages, notes and recognized host facts. Raw pointer samples are discarded after counting. Each page publishes a page.json with relative output names, windows, bounds and the next offset alongside its media. Absolute source paths, event payloads, note text and executable instructions stay out of this file. It cannot establish that a reviewer actually covered a page. Default candidate gaps measure the complement of ±1.5 s windows, independent of manual annotation extensions. An audio flag means at least one one-second peak reached −50 dBFS without an indexed change in the bin. It cannot establish speech.

The visual index samples a 128 × 72 luminance grid from accepted frames, at most once per 80 ms. It retains a timestamp and score for significant tile or whole-screen changes, never an extra screenshot. Movies without an index use the same grid on decoded frames. A seek into an interval can decode up to 250 ms of context to estimate the first change. Only in-range samples are returned.

`moments` groups signals over 650 ms, or 160 ms inside a requested interval. A burst ranks by the sum of each signal's peak score. Its representative time is the earliest sample of the strongest signal within 80% to 100% of that peak. Explicit notes bypass grouping and ranking. Merge every note with up to 24 automatic candidates in time order. When there are more, keep the strongest burst from each of twelve equal time windows with candidates, then fill by score and spread ties across windows. The scores are heuristic, not probabilities. `around` asks for a preceding frame, the focus, a nearby transition and a later check. `compare` can narrow matches by event kind and aligns one unambiguous pair of host kind and JSON payload or two user-supplied times. With `--out`, it stages both evidence folders and writes a local `comparison.html` beside `comparison.json` using relative links to the extracted frames, optional audio, marked regions and `evidence.json`, without embedding raw note text or absolute source paths. No component infers speech or judges a fix.

A single time parser accepts integer milliseconds or minutes and seconds. Events within the half-open range are rebased for export. The helper decodes the selected audio to mono PCM at its source rate for both WAV and video export. Both endpoints round up to the next sample boundary so adjacent intervals join. For sequential review, Rust owns the cursor and opens a single Swift helper on the first cache miss. The helper reads one JSON plan per line, renders frames and mono audio capped at 16 kHz concurrently, then returns frame observations and missing intervals. Rust selects the review file name before computing the page key. Swift sends the same PCM buffers to the native WAV or FLAC writer. Both formats can share a review directory and the page seal covers the selected file. At the minimum supported 1 kHz, a 4,608 ms context yields a full 4,608-frame FLAC block. Rust selects WAV below that duration. Swift reopens FLAC and checks the stored sample count and rate before publication. EOF ends the helper. Each adjacent byte-identical preview can share the preceding cell if its window has no recorded actions or notes. Every sampled time stays in the receipt. The around command retains source-rate audio. The staging folder is published only after both finish. Video renders a regular cadence based on the nominal source rate, bounded to 10–120 fps. This holds a static final picture through the cut. A re-encoded clip can still resample fine timing. Use the source for exact frame evidence. The CLI prepares a private sibling directory and renames the result exclusively after success. Inspect both movie and log before sharing. A folder input includes its event log when available. A movie input never discovers adjacent logs. A silent export excludes sound. A recovery takes the same directory lock as a recording and exports a readable prefix to a new file without promoting the source. See [isolation](Isolation.md) for process boundaries and [design references](Research.md) for alternatives.

Rust joins adjacent meter bins at or above −50 dBFS in `soundMs`. Only whole bins inside the request qualify, including a shortened last bin at the recording end. `moments` uses stored one-second peaks. A first peak at or above −45 dBFS after a lower or missing reading contributes an onset candidate. The first eligible reading in a request can start a run. Missing readings and observed microphone gaps break both runs. Rust sorts and merges the reported gaps, clips them to the request and subtracts them from qualifying bins. A peak in a partly missing second can flag the samples on both sides. Batch review locates overlapping gaps by binary search. The player uses the displayed meter resolution, which can be finer on short recordings. Decoded mono PCM is split at meter boundaries even for a one-second interval. Live capture still attributes each buffer to its start. Jumping moves the cursor and pauses playback. It leaves both export handles alone.

The menu keeps one review position in memory, scoped to the resolved ID, input revision and duration. The player restores cursor, viewport, selection, available output kind and the intersection of previously played and currently measured sound. An explicit time takes precedence. Reopening always starts paused. No playback history is written to the recording.

A seek pauses the player and cancels its preceding task. A play request made while seeking waits for the latest completion. The AVPlayer observer samples the current time on the main queue. Playback credits forward steps of at most 250 ms within both selection handles with an enabled audio track, positive player volume and no app mute. Muting and seeking clear the time anchor. When there are sound cues, the player loads the enabled audio track’s edit segments asynchronously. Only whole milliseconds inside nonempty target ranges are eligible. It keeps played, pending and unavailable measured intervals separately. The unplayed button counts pending time. A timing lookup failure disables credit. An edit segment does not establish successful decoding or audible output. Drawing checks each visible column and merges adjacent columns with equal status. Missing input has its own menu and red marks.

The CLI checks `inputRevision` before and after timeline construction. It covers the selected movie, its manifest for an archived recording and any attached event log. Selecting a movie alone includes just that file. This uses the same filesystem metadata as the review folder binding. Page reuse still binds to the movie and checks page-specific inputs separately.

The menu supplies the observed revision to all four excerpt commands. Rust compares it before encoding and checks the file metadata again after writing and syncing the staged result. A changed input prevents publication. The menu checks the resolved ID and revision in the receipt plus the output path before copying a review request. The event writer uses the selected block offsets and flushes buffered JSON lines before sync.

The CLI resolves the requested input and prepares the timeline before launching the review window with `spka open`. It sends the selected time and timeline via a pipe. No additional status item or global shortcut is registered. The recent menu defers thumbnail decoding until opened. The menu scans each new pipe chunk for the next line terminator. It builds note and sound menus by timestamp group on demand. Rust sends ticks ordered by event time. The track binary searches the visible slices of ticks and changes, indexes audio by interval and groups these samples into screen columns on viewport changes. All visible notes survive grouping. A new hover cancels its predecessor.

See [verification](Verification.md) for the executable rules and their limits.

## Local bundle updates

Both build and local installation stage the signed app beside its destination. The publisher verifies the staged copy and skips a byte-identical tree. Darwin publishes a new directory with RENAME_EXCL or swaps a replacement with RENAME_SWAP. The temporary directory then owns the previous bundle. The switch covers the app and its embedded CLI. Creating the initial shell link is a separate operation. Homebrew manages its own installation.
