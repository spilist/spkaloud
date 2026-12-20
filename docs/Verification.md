# Verification

See [build prerequisites and commands](Measurements.md#reproduce). Run `make check` and, for protocol changes, `make model TLA_JAR=/absolute/path/to/tla2tools.jar`.

| Claim | Evidence | Boundary |
|---|---|---|
| Elapsed time is monotone and saturates before the start | [Timeline.lean](../proofs/Timeline.lean) emits Rust | Platform clocks and processing delays |
| A region starts with a drag and must fit the display | [Route.lean](../proofs/Route.lean) and [Crop.lean](../proofs/Crop.lean) emit Swift | AppKit events, display changes and scaling |
| Requested tracks must be present, pointer scope is checked, and only a live menu can stop | [Session.lean](../proofs/Session.lean) emits Swift | Device delivery, permissions and identity observations |
| Immediate handoff requires the completed observed session. A prior original requires an explicit choice. An excerpt requires a pinned selection matching the export receipt | Lean emits the menu predicate. [MenuFlow.swift](../tests/MenuFlow.swift) checks success, refusal and restart with a private pasteboard. | An original request names a path. Its contents can change after copying. |
| A menu excerpt requires the observed input revision before encoding, before publication and on the receipt | [Export.tla](../proofs/Export.tla) and [Export.py](../tests/Export.py) cover replacement, staged output and a fresh selection. The menu fixture checks that rejection leaves the private clipboard untouched. | Metadata checks assume that changed files have distinct observed revisions. They do not authenticate contents or lock the input. |
| Command scope, media validity, interval membership, nested cuts, event offsets and a bounded interval containing the requested instant | Session.lean emits Rust. Adjacent intervals are disjoint and rebased events fit the selected range. | Native media codecs have their own timing precision. |
| Joining touching or overlapping sound bins and gaps preserves their union within the request | Lean proves `joinedWindows` for a pair. Using the second endpoint in place of the maximum in a temporary copy broke the proof for nested ranges. Rust tests partial edges, threshold, missing readings, final bins, overlapping gaps and unlocated gaps. The menu fixture jumps with a narrower export selection. | The proof assumes ordered valid bins. It does not establish microphone delivery or speech. |
| Playback or export with sound requires declared audio and a choice that allows it | Session.lean emits the same `includeAudio` rule for Swift and Rust. [Export.py](../tests/Export.py) checks the rendered tracks. [Listening.swift](../tests/Listening.swift) checks player mute and the private review request. | A standalone movie uses its own track list. A request for the original keeps the original intact. |
| A credited playback step moves forward at most 250 ms in the selection with audio enabled | Session.lean proves `playbackWithinSelection` and emits Swift. Reversing the subtraction failed the proof. | AVPlayer supplies time and track availability. System output and attention are unknown. |
| A superseded seek cannot start playback or mark skipped sound | [Playback.tla](../proofs/Playback.tla) and [Listening.swift](../tests/Listening.swift) exercise seek, mute, pause, failure and reopening. | The model uses fixed sets for measured and available audio. The fixture has silent tracks and supplied meter readings. |
| A held frame excludes new video while admitting microphone samples. Each axis has positive length and ends within 10,000 units | [Session.lean](../proofs/Session.lean) emits the sample predicate and Rust interval check. A synthetic panel exercises reverse drag, note submission and cancellation. A clip checks the rebased rectangle and crop size | Check live shortcut delivery, Korean IME composition, cursor alignment, actual compositor timing and audio continuity manually. The model assumes the capture and action guards take effect before the panel appears. |
| Save precedes acknowledgement, publication follows media completion, a stale result cannot be copied | [Recording.tla](../proofs/Recording.tla) with two host events, previous/current/file candidates and a possibly mismatched export receipt | TLC explores a finite model, separate from runtime code. Power loss and all filesystem schedules remain outside it. |
| The excerpt contains the intended picture and sound in a boundary example | [check.sh](../tests/check.sh) decodes a black, silent interval surrounded by bright frames and a tone, and checks the event boundary separately | A synthetic example cannot establish privacy for arbitrary media. |

A separate comparison used 260 generated timelines with variable boundaries, missing and quiet readings and overlapping microphone gaps. The union of `moments` sound ranges matched an independent set of qualifying milliseconds. Every eighth example also checked the gaps in each `review --all` context. These synthetic metadata checks exercise clipping and ranking inputs. They cannot locate a peak within a second.

Lean proves that keeping all explicit notes separately and limiting the other events preserves the note subsequence. The generated predicate excludes host events even when their kind is annotation. The theorem covers list selection. JSON parsing, event persistence and the later chronological merge remain implementation boundaries. Both Swift and Rust use the generated rewind rule. A synthetic run with 32 notes inside 310 ms and one same-named host event returned 32 notes and 24 automatic candidates. The menu fixture jumps to a note through its AppKit menu item. [Review.swift](../tools/Review.swift) checks the final note and sound through bounded submenus in `make measure-review`. Directly invoking the menu delegate does not test physical input. A separate synthetic AppKit popup exercised the root menu. Before adding playback progress, a 5,745,187-byte synthetic timeline response matched the previous CLI byte for byte. A temporary sibling capturing stdin also received identical JSON from `open`.

The menu reads a stream only for `start`. [MenuFlow.swift](../tests/MenuFlow.swift) feeds four messages through a pipe and rejects the same bytes as a single reply. A temporary reader accepting only the last line failed that check. Another run wrote 50,000 synthetic level messages with Korean IDs in 173-byte chunks and recovered all of them and the final receipt.

Only explicit notes allocate annotation details in the menu. A synthetic timeline with a drag, a host event named `annotation`, a note at the same time and a click keeps four markers and one note. The menu fixture reads the note text and jumps to the marked frame.

Export.tla visited 61 distinct states with three revisions at one path. `Probe` observes the input before reading the manifest or probing a movie. `Choose` requires that revision when returning the input details. `Begin` models the conditional export check. `Read` samples a source while staging. `Publish` checks for changes after staging. `Copy` requires the selected revision even if another receipt arrives. Dropping each equality check individually violated Safe. The model assumes changes advance the observed revision. It excludes a replacement restored between checks, an adversarial filesystem and changes to the output after publication.

An archive with audio in the movie and a missing or false microphone declaration previously produced a soundtrack in both video and folder exports. Both now contain only a video stream in these cases. A declared but absent track fails an export requesting sound without leaving an output. An explicit silent export succeeds. Removing either the declaration or the silent choice from the Lean rule failed `audioScope`.

Recovery probes a playable partial file once and passes that observation to the excerpt writer. In three runs each with a synthetic movie with and without audio, a wrapper counted one probe instead of two. Total elapsed times overlapped. The recovery check also verifies the original bytes, absence of a manifest and unchanged latest selection.

A probe wrapper replaced a silent standalone movie with the public example after reading the track list. The old inspection and timeline reported no sound with the replacement’s revision. A conditional video export then contained audio. Both commands now reject the change without returning a receipt.

A control replaced a 2,140-byte black movie with a same-sized white one at the same path. The earlier CLI exported white pixels with a matching ID. A conditional export rejected the stale choice. The fixture also changes an event without changing its byte count and checks that an explicit movie path remains independent. A temporary media helper runs the real encoder and changes the synthetic manifest timestamp before returning. The CLI rejects this result without a destination or leftover staging directory. A fresh selection succeeds.

Playback.tla visited 4,236 distinct states. It uses five times, three sound samples, three available samples and one pending obsolete completion. `Seek` clears intent and the time anchor. `Finish` starts only on current intent. `Stale` models the cancellation check. `Fail` cancels a pending seek. `Sample` credits at most two model steps, restricted to sound. `Reopen` takes input equality as a parameter. Credited sound must be measured, available and traversed unmuted on that input. Letting an old completion start playback, carrying marks to another input, keeping the anchor on mute, leaving playback active on failure, ignoring the measurement or ignoring availability each violated Safe in separate temporary models.

The sample’s `recent` and `inspect` results both reported the 69,136 bytes in `recording.mp4`. The synthetic menu check compares the latest entry, the recent submenu and the player subtitle. With default AVFoundation tolerances, the sample preview at `00:02.200` decoded the opening frame. Requesting zero tolerance on both sides returned the frame at `00:02.200`. The menu check compares the hover image with a separate exact decode, checks its position label and checks a 2.7-second selection while the cursor is outside it. A separate check switches to a silent export with no event log, checks that the preview is muted and verifies the export command. With events available, the preview also indicates that they will be omitted.

The synthetic player check uses a silent AAC track, a declared 380 ms gap and a separate movie without an audio track. It invokes AppKit controls, observes AVPlayer time, checks that a jump leaves the handles unchanged, pauses and resumes from the exact next millisecond. A loop exhausts the selected sound. Reopening the same movie restores zoom and the silent export setting. An explicit focus or a changed file timestamp clears that state. A missing file disables playback. Separate synthetic panel checks opened the Notes, Sound and Recording gaps pull-downs in English and Korean with 480 minutes of metadata. The README images render only the controls using the public synthetic input and simulated progress. Waiting for the audio track to be ready reproduced both localized images byte for byte. No screen or microphone capture is involved.

A one-second movie with a 250–750 ms PCM segment and a meter covering the full second starts at 250 ms and credits exactly 500 ms. The warning changes with the selection. In a separate five-second AAC probe with a declared 5,200 ms duration, AVPlayer advanced beyond the media end. The 4,400–5,200 ms selection credited 600 ms and flagged 200 ms as unavailable. A reference set of individual milliseconds matched 100,000 synthetic progress updates and 10,000 restores. A second run changed the available audio at each step, including loss of the full track and its return, with the same counts and no mismatches. The checks do not detect missing samples inside a nonempty edit segment.

A missing movie and a movie without an audio track both used to leave a full second of measured sound on the unplayed counter. The fixture checks that all 1,000 ms now appear as unavailable, with zero remaining and zero played. The movie without audio can still play its picture. Choosing Silent Video explicitly mutes both preview and export.

In a separate 24-cycle AppKit probe, each close released the review controller, track and AVPlayer observed through weak references. The process reported four or five open file descriptors after each close. This checks object lifetime under rapid selection, play and hover. It does not bound resident memory.

The English and Korean guide videos are silent. The synthetic example supplies the actual 1,958 and 2,000 ms frames. The site generator verifies the 458–3,458 ms incident, the five-second page and the two rebased events in the 900–3,600 ms excerpt. All four exports with the inspected revision returned audio flags matching their streams. Separate probes found 2.7 seconds per track, with video and audio in the movie and folder, only video in the silent file and only audio in the WAV. The three-second incident omits the end of the recorded question. The full five-second example includes it. Regenerating the 34 site assets from the ad hoc bundle in an empty directory produced identical files.

Recording.tla distinguishes editing, submission and durable storage of one note. Stop can race submission. Finish waits for the submitted note, matching the session writer draining capture output and syncing before publishing. TLC visited 48,826 distinct states. The model covers one note and rules out a saved receipt before durable storage or after discard. Swapping the saved and cancelled outcomes violated Safe. Removing the pending-note guard also violated Safe in the earlier model. Pipe delivery, request correlation and process failure remain implementation boundaries. An unsubmitted note may be cancelled. The model does not establish device durability.

The generated badge predicate rules out display, region and unknown app ownership under the scope mapping in Capture.swift. The OS supplies the filter identity and menu visibility. Check those separately on a Mac. The fixture steps back from 2000 ms to 1250 ms in AppKit, draws a rectangle, enters text and checks both timestamps. Cutting from 1000 ms preserves frame and freeze times at 250 and 1000 ms. Test input is synthetic.

Lean proves that bounding and rebasing timestamps preserves their order and that nested cuts agree with one direct cut. The event reader, context summary and clip writer share the generated projection. A mark attaches its text and rectangle to the selected frame. Later timing fields stop at the interval boundary and report truncation. The synthetic clip check extracts two different rectangles from one timestamp.

The indexed sheet and moment selector share the Lean-generated near_peak predicate. nearPeakRatio proves that comparing a score with the peak minus its integer fifth implements the 80% threshold without multiplication overflow. This proof does not establish that the index includes every change or that a chosen frame conveys the issue. The incident experiment checks sampled times separately from the media decoder.

The Lean pageProgress theorem proves that a valid cursor advances to the next minute or the end and that its padded context stays inside the selected range. Rust uses the generated page function with saturating addition. A synthetic 133-second movie restricted to 1.5–130 seconds produced three consecutive pages with 62, 64 and 10.5 seconds of audio. The offline check exercises the guide and a bounded page with IP sockets denied.

Lean also bounds the context interval by the caller's interval and distinguishes before and after output prefixes for arbitrary suffixes. The model distinguishes an explicit recent selection from the automatic shortcut. Substituting the refreshed candidate for the selected ID in Recent violated Safe. A temporary AppKit harness opened the synthetic example at 1958 ms and checked the cursor. The menu fixture opens the real review window and checks the second hover wins before closing it. The finite model permits two hover targets and cancellation. Allowing stale delivery violated Safe. It checks ordering only. Physical trackpad gestures remain a manual check.

The Lean event projection retains kind and data, removes the session key and is idempotent. A synthetic export aligns a host event named move with a null payload. A movie path alone cannot inherit that event from the folder.

The build compares generated Swift and Rust against the checked-in outputs. Compilers, source emitters and correspondence between a model and runtime calls need independent review. Change a guard in a temporary copy and confirm the property can fail. An earlier version of the model explored 10,286 distinct states. Allowing screen or action samples during annotation violated Safe in a temporary model. Replacing the current-session condition in Original with any nonempty candidate violated Safe in a temporary model. In a temporary copy, replacing the equality check in Copy with a check for any nonempty receipt violated Safe. The silent export check inspects the track list. An audio and video boundary example decodes without honoring edit lists. It checks the silent interval, mean luma within 0.05 of code 16 and every peak at or below 20. These bounds allow encoder rounding. An independent silent clip with a single 4 × 4 white spot is a negative control. Another example selects an interval ending while the picture is still, verifies both track durations and reads the last 20 ms.

`make offline` and `make sandbox` are separate experiments described in [isolation](Isolation.md). A valid signature does not demonstrate end-to-end App Sandbox behavior. The [incident experiment](Measurements.md#short-incidents) reports misses and extraneous timestamps without adding a release gate.

For optional duplication review, run `make nose.toml` after changing generated paths, then `nose query . all --mode syntax` from the repository root. The exclusions come from the Makefile's output comparisons and are relative to the analysis root. Confirm that the tool recognizes four Lean files and one TLA+ file. Repeated lines are review leads only. They say nothing about semantic equivalence.

## Physical checks

Use disposable documents and synthetic text. Only record a real person with explicit permission.

- Start, cancel, deny and retry for each scope. Reopen a window, move across displays, change scale and check first and last frames for unintended content.
- Check the shortcut in another foreground app. Verify real pointer delivery, secure-input suppression, a quiet microphone and a revoked permission. Repeat after updating the same installation.
- In a long session, compare a spoken cue near each end against the picture and event timestamps. Record time to find both cues, missing evidence and resource usage.
- Exercise an interruption and a full disk. A previous valid recording should remain accessible without being handed off as the new result.

Review audio uses the same PCM buffers for WAV and optional FLAC. The helper reopens a completed FLAC and checks its rate and frame count. The integration fixture compares the decoded samples with WAV and checks missing intervals. The offline fixture checks WAV reuse for a short context. On this Mac, direct 8 and 16 kHz encoder probes yielded unreadable 42-byte files below 4,608 frames. Review therefore uses WAV below 4,608 ms at the minimum supported rate of 1 kHz. Separate CLI runs at 1, 287, 288, 289, 4,607, 4,608, 4,609 and 5,000 ms produced the expected frame counts. Altering a cached FLAC invalidated its seal. Decoder and client compatibility are runtime assumptions.

The Lean theorem `pageMembership` characterizes every context containing an event after an arbitrary resume point. The generated Rust `contexts` function yields the first and last candidate cursors, which coincide outside overlap. Removing the backward padding from that calculation failed the proof. The single owner is determined separately by the half-open page bounds. The executable fixture checks a note at exactly 60 seconds, a host event named annotation, a cross-page confirmation and exclusion of note text from stored manifests. Fifty temporary synthetic logs with shuffled rows, restricted intervals and resume points matched the previous window planner and separate request reader. These checks assume a readable log and accurate block metadata.

The Lean theorem `resumePartition` partitions the remaining half-open interval into one owned page and the rest. It says nothing about the local filesystem, recorded media or what a person has reviewed.

A 133-second loop of the public synthetic sample was restricted to 1.5–130 seconds. A newer session became latest after page one. The original folder rejected that input and resumed twice using the saved library ID, bounds and next offset. Changing event timing in the first page produced a new first page, preserved the old one and reused the second. Seven paired runs on this Mac for the middle 60 seconds gave median wall times of 1,384 ms for a fresh folder and 42 ms for a verified retry. The comparison includes CLI startup and covers one synthetic movie with a warm filesystem cache. The offline check rejects damaged audio and cross-input reuse. The AppKit fixture verifies that copying an audio-only request never suggests opening the WAV as a video.

In a temporary local install, corrupting the staged CLI failed strict signature verification and left the old tree intact. A valid swap removed an obsolete file. A second identical install retained the same directory inode and the shell link resolved to the embedded CLI. These checks exercise the local Mac filesystem. They do not model power loss, competing installers or Homebrew upgrades.

Lean generates the Swift rule for grouping identical samples and the Rust transition table for host outcomes. For every finite sequence, uniqueStart proves that only one start reaches a non-ambiguous state. confirmationOrigin proves that entering confirmation requires an application followed by a match. A mutation allowing confirmation from Pending fails this proof. Rust maps a malformed application to Clear and checks revision equality in log order. Parsing, the event mapping, code emission, image equality and host truthfulness remain runtime assumptions. The synthetic log uses both examples from the host guide. A synthetic clip checks repeat extraction of a delayed 44.1 kHz tone, a fully missing page, collapsed identical frames, and a confirmation for the wrong revision followed by a matching one. The recording model covers host acknowledgement and publication ordering. It does not prove media decoding or application outcomes.

A comparison publishes one directory after both evidence folders and `comparison.html` are complete. The offline report opens on the later pair when both recordings have a later frame. One choice switches both images back to the event or the selected positions. Without a later pair, both selected frames stay visible. Nearby frames and marked regions remain in the details. Displayed positions round-trip through the CLI time parser. The report follows the first nonempty locale in `LC_ALL`, `LC_MESSAGES` and `LANG`, with Korean for `ko` and English as the fallback. JSON times remain milliseconds. The fixture exercises ambiguous alignment, a failing second extraction, a shared host event, distinct explicit times, the subsequent pair, a silent movie without audio, marked annotation regions, and exclusion of raw note text and source paths from `comparison.html`. The offline check also verifies `compare --out` with IP sockets denied. In a separate synthetic comparison, a save at 950 ms and one at 1,400 ms aligned across different movies. Only the latter turned white at 1,500 ms. The exported frames showed the difference. The host supplies the identity of the action. Alignment does not establish that a fix succeeded.

The Lean theorem `noteContext` bounds the wider interval from a note's selected frame through completion by the caller's limits. The fixture queries 207 ms late and verifies the exact and wider commands, a restricted interval, and rejection of an out-of-bounds crop. Synthetic reverse dragging checks the rectangle returned by the picker. Pixel conversion, window movement and permission to view the selected recording remain outside the proof.

## Host lifetime

An observed stdin EOF with `--stop-on-stdin-eof` uses the existing Abort
transition during startup and Stop after readiness. The model covers the
ordering after observation. It cannot prove pipe delivery or process lifetime.
The synthetic CLI check closes both output readers, syncs a host event and
drops the only stdin writer. It requires a successful exit, a readable
recording for that exact ID and removal of the control socket. A closed
input at launch must leave no session. Independent starts retain their
normal stop behavior with stdin redirected from the null device.

A Swift Process host killed after readiness closed its Pipe. The fixture
published the same ID and FFmpeg decoded the complete five-second synthetic
movie. A delayed helper killed through host loss before readiness published
nothing. Disabling the live stdin poll in an isolated build left the session
active after EOF. These checks used no device streams.

## Host discovery and distribution

The synthetic handoff opens the bundled CLI through a symlink, removes the
link, changes PATH, the working directory and SPKA_HOME, then runs the
returned review command. The test checks the selected recording, sheet
and audio, and verifies that selecting a movie keeps its scope. Replacing
the ad hoc helper with a differently signed build in a disposable bundle
made discovery fail. Loose development binaries have no outer signature.

`make hardened SIGN_IDENTITY=-` rehearses packaging in `target/hardened`.
On this Mac the menu, CLI and helper all carried the runtime flag and
audio-input entitlement. This check cannot establish microphone consent.
`make distribution SIGN_IDENTITY=FINGERPRINT` requires a valid Developer ID
Application certificate and requests a secure timestamp for each signature.
It stages a local app in `target/distribution`. It does not install, notarize
or upload the app. A missing identity failed before staging. Actual Developer
ID signing, notarization and permissions after upgrading remain unverified.
See [Apple's signing guide](https://developer.apple.com/documentation/xcode/creating-distribution-signed-code-for-the-mac/).

## Release review

Describe one way a user could fail even if every command succeeds. Follow the entire path from installation to another person finding the moment.

1. Review both READMEs, menu, CLI, media and repository description together. Keep contributor documentation in English. Keep customer-specific setup in its host project.
2. Run the documented sample with the built CLI. Listen and compare the two frames to the events. Never commit private recordings or logs.
3. Publish only when requested. After pushing, run `make public-check` with authenticated GitHub CLI to compare main and the About text to the first bold line of the English README.
4. Read both rendered READMEs, open all media and try the sample from a clean checkout. Test the published tap separately from a local build. Report synthetic and physical checks separately.

## Local builds

The 0.6.0-dev ad hoc bundle reported the same version through the CLI and SpkaVersion. The numeric CFBundleShortVersionString was 0.6.0. `make site-check` checks the CLI example against Cargo and a local binary if available. The English and Korean installation guides and release links follow the Homebrew formula, still at 0.5.0. Replacing the release link with a development tag in the generated site caused the check to fail.

`make run` builds the menu and its sibling commands in `target/local`. The development menu has one launch path (`target/local/spkaloud Dev.app`) and a distinct bundle ID (`com.spilist.spkaloud.dev`). `make run` checks the live executable path. The version and development flags appear under Quit. Use `make run DEBUG=1` for aggregate diagnostics. The development bundle carries the flag across a Launch Services restart. Quit and run `make run` to clear it. A release bundle never receives that setting from Make.

When changing launch or permissions, quit the idle development menu, then run `open -b com.spilist.spkaloud.dev`. Verify the same executable path with `ps -p "$(pgrep -x spkaloud)" -o comm=` and check the flags in the menu again. Keep benchmark binaries outside launchable app bundles. A temporary interactive app must have its own bundle ID. Remove it after measurement.

`make app`, `make run` and `make install` automatically select an Apple Development identity. Exactly one valid identity signs the menu, CLI and capture helper. With none, the default is ad hoc. Multiple identities or a failed lookup require explicit selection. Set `SIGN_IDENTITY` to a specific certificate fingerprint to disambiguate or to `-` to opt out. All executables are signed and verified in a temporary bundle before updating the app. A signing failure leaves the current app untouched. If Keychain requires approval, run the build in a local interactive terminal. Plain bundle and Homebrew builds default to ad hoc.

For local upgrades, verify the installed bundle before swapping it. The new and previous apps, CLI tools and capture helpers must each satisfy the corresponding designated requirement in both directions. An ad hoc predecessor allows a first transition to certificate signing. In a temporary prefix, a locked keychain prevented signing and left the existing bundle intact. An explicitly ad hoc upgrade worked for an ad hoc predecessor. A signed development copy accepted a second copy of the same build and rejected an ad hoc replacement. This verifies matching and failure handling, not consent after an update. A change of signing identity can require fresh macOS approval. The Input Monitoring toggle alone cannot verify access for the running build. Check the menu and the active session's `input` field in `spka status`. The installed, development and Homebrew copies may have different permissions.

After quitting the development menu, run `open "$PWD/target/local/spkaloud Dev.app" --args --request-input` to ask from the development app itself. This runs the same interaction opt-in as the menu. Do this only when the person has asked to enable interactions. Ordinary launches query the current setting. Running `spka actions` from a terminal can query a different process identity. Check the menu after relaunch, then the live recording status for the effective mode.

The local tap check used a private Homebrew prefix, a local Git snapshot in place of the release tag and the available Rust toolchain in place of downloading a second one. It exercised the tagged formula build, CLI symlink, version, help, code signature and overview command. A fresh installation from the public remote with automatic Rust dependency resolution is a separate release check.
