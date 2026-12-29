Experiments and incidents behind the claims in [verification](../Verification.md). An entry describes the build of its time and can disagree with the current one. An entry without a date or build carries the date of its commit.

## Reading a note on the movie

On 2026-12-28 at c2c5f4d, a 600-point review window clipped a Korean and an English note halfway through their last words. Each needed 32 points of text height. The fixed 24-point caption clipped a single line. The new label uses 36 points for those two lines and 20 for a single line at 800 points. Longer notes show an ellipsis and keep the full tooltip. We drew the AppKit text fields into bitmaps over a synthetic background.

The label and outline can stay in place while the same note is visible, the earlier-frame indicator agrees and the video rectangle stays fixed. Across five batches of 160 updates in a 600-point hidden panel, median time fell from 3.55 to 0.24 ms for the English sentence and from 239.58 to 0.25 ms for 4,096 ASCII characters. These are caption updates in a test build. They exclude decoding and display. Replacing note identity with the timestamp lost the explicit selection between two notes. Ignoring the earlier-frame indicator left the outline on the wrong picture.

## Grabbing a trim handle

On 2026-12-28 at a885002, a click within the hit area moved the export bound to the pointer. In a hidden AppKit panel we chose 500–1,500 ms in a two-second synthetic movie, clicked three points outside each handle's center without dragging, then ran the audio command from the picker. The WAV included 492–1,508 ms, or 16,256 samples at 16 kHz. Applying only the movement from the point of contact kept the chosen interval and all 16,000 intended samples.

For a 760-point timeline we tried both handles at seven offsets on four durations from five seconds to eight hours. The old control changed the range on 48 of 56 presses, widened it on 24 and missed 240 of 280 drag targets. The largest shift was 227,368 ms. Each count and the maximum shift fell to zero. The long timelines used synthetic durations. Only the two-second case exported audio.

## Pending sound and unavailable audio

On 8ddc686 a sound cue with no playable milliseconds still said “Unplayed”. Two partly missing cues with 100 ms and 0 ms left shared the same “Partly played” label. In a seven-cue AppKit menu in both languages these cases now show unavailable, partly played and all available audio played respectively. Treating two empty sets as unplayed broke the Lean proof. The AVPlayer fixture has 500 ms of silent samples in a one-second movie. Playing all 500 ms updates the same menu item and keeps the missing-audio warning.

## A narrow review window

In 56 offscreen AppKit layouts, 5fba30b compressed 69 controls by more than one point below their intrinsic widths. An English window at 600 points lost the position readout and the five-second jump target. Its export menu showed only the start of the selected format. The sample combined Korean and English, seven widths from 600 to 800 points and four synthetic sessions from three minutes to twelve hours.

Giving cue menus and export actions room on separate rows brought the count to zero. A second pass over 128 combinations including absent menus caught a truncated selection with gaps but no sound cues. Moving those gaps to the transport row kept every control within bounds. The test measures layout before showing a window. It does not certify every system font, language or display size.

## Played sound on a short track

At 776 points wide, Track has 760 columns. On 08b6b68, rounding both edges left 260 blank columns in a fully played 500 ms clip. Computing positive overlap filled all 760 in each of ten fixtures from 50 to 180,000 ms. In a bitmap of the half-played clip, excluding the handles, 246 of 374 expected columns were filled before and all 374 after. Neither version marked the second half. Counting a millisecond that only touches the right edge failed both Lean proofs.

On an eight-hour synthetic track with alternating one-second marks and 1,344 columns, median drawing time across 100 runs was 0.49 ms before and 0.47 ms after. The bitmap and timing probes draw supplied playback history offscreen. They cannot verify the audio output.

## A picture with no audio samples

On 2026-12-28, `around --out` and `compare --out` on c978364 failed for a moment after the last audio sample. With audio on only part of a 16-second synthetic movie, the new command kept three frames each at 100 ms and 11,800 ms, marked the full gaps and omitted the WAV files. A partial three-second interval kept the 44.1 kHz WAV. The comparison displayed missing times in both languages. WebKit and Chromium loaded reports with zero, one and two players at widths of 320, 390, 641 and 1,280 pixels.

Using rounded gaps to discard a file lost ten samples in the last millisecond of a 44.1 kHz tone. With a 48 kHz silent PCM track ending at 500.25 ms, the request for 500–501 ms now keeps twelve original samples even though the rounded gap covers the whole millisecond. The next millisecond has no samples. Using the end of each gap to count preceding samples broke the Lean proof.

In a synthetic six-minute movie with audio only in the first second, an annotation selected 5,000–356,500 ms including context. Skipping the write of padding after an empty read reduced the temporary WAV from 31,006,396 to 4,096 bytes. The median of three complete incident commands changed from 611 to 603 ms. Both versions returned three frames and no WAV. This change primarily saves writes.

## Looking back from inside a note

On 2026-12-28, `around` on d79873e at 11,999 ms missed a note spanning 4,000–16,800 ms. The incident contained no actions. The new command offered the 4,000 ms link, still with zero actions. At 8,250 ms it preferred the 8,100–9,150 ms note. At 9,150 ms it returned to the earlier one. A lower bound of 7,000 ms excluded that earlier link. The incident export at 11,999 ms contained no earlier text, timestamp or command.

A synthetic log had 160,000 events 40 ms apart, 7,492,316 bytes and 115 blocks. Only the event timeline was simulated at that length. The movie was unused. With a cursor at 6,399,000 ms, the note beginning at 6,376,400 ms in the preceding block appeared in a median 3.9 ms over five launches. The original 3.1 ms lookup missed it. Clearing the new block end reproduced the miss. Three-field blocks took 57.2 ms with the correct link. A linear log took 108.8 ms. Adding block ends cost 240 bytes in this manifest.

Moving the note back to 58,040 ms forced a continuous read across unrelated blocks. Selecting blocks independently reduced that median from 61.0 to 4.1 ms with the same link. These timings exclude media decoding. One initial process launch just after rebuilding took 272 ms with an expired note.

## Waiting for the movie

On 2026-12-28 at `d60ddec`, a temporary fixture held the position seen by the panel at 0 ms while the underlying AVPlayer ran a synthetic silent video at rate 1. A second player on the same file reported 3,120 ms. At 3.2 seconds both still offered Pause. The watchdog now offers Retry on the stationary player. Removing the hold and retrying reached 540 ms after 550 ms. Neither video credited any audio. A nonzero rate alone does not show that the position advanced.

With the position unavailable, the panel kept the request, showed Preparing playback and reached 3,660 ms without a second click once the position returned. Removing the test for a known position made `retryOnInterruption` fail on two absent readings. The fixture changed the position returned to the panel. It did not reproduce an output device failure.

On 2026-12-28 an in-memory AVAsset resource loader held the first request for a synthetic MP4. The hidden panel on 52ab46f showed Pause at 0 ms with no message after 6.6 seconds. With the player change the first three-second check showed Preparing playback. After the loader supplied the bytes, the message cleared and the cursor reached 660 ms. Pressing Pause before delivery kept the cursor and the played count at zero.

Pausing AVPlayer directly while the panel still expected playback left Pause on screen indefinitely in the old control flow. The new panel offered Retry at 436 ms. Choosing it advanced the cursor to 1,200 ms. Neither delay alone triggered the audio output warning. The automated listening check runs the two interruptions on separate silent players alongside the original check.

## A note that outlasts the next one

On 2026-12-28 a hidden review panel on 5a36148 displayed a note at 2,000 ms and no text at 2,100 ms. A note saved from the frame at 1,000 ms continued until 4,600 ms. The panel now brings that caption back at 2,100 ms and hides it at 4,600 ms. At a zoom of 3,100–4,100 ms, the track draws the interval across the viewport without adding a marker at the left edge.

For each of 5, 100 and 5,000 synthetic notes, pairs shared a start time every 12 ms. Durations alternated between the index modulo 300 and the index modulo 40. Comparing the effective selection with a reverse scan at 7,293 positions found 1,051 disagreements on the old build and zero on the new one. The largest case sampled every fifth millisecond. The other two sampled every millisecond. The index adds one integer per note. An unusually long overlap can still require a linear scan.

## Checking the player with the lid open

On 2026-12-28 the default AVPlayer on this Mac held at 540 ms during a 3.1 second probe with a silent AAC track. The laptop was closed. After the lid opened, the same probe on the same file reached 3,568 ms. The hidden listening check passed with both the released app sources at 338692a and the local sources at 5a36148. Each used its own playback assertions and the same isolated fixture runner. The check covered a gap in the audio, resume and a partial PCM track.

The lid changed between observations. Other changes to the session or output were uncontrolled. These results cannot identify a cause or establish audibility.

## Comparing one recording with an excerpt

On 2026-12-28, the five-second sample and its 1,550–2,000 ms clip aligned on `closePreview`. The previous parallel build showed the editor at +342 ms and the preview at +41 ms. Both images came from the same recording. The new report showed the preview twice at +41 ms and kept the later editor frame in the details. Swapping the inputs kept the delay. Selecting the last millisecond on either side leaves only the selected pair. Chromium and WebKit switched and enlarged both language editions with scripts off.

The two contexts now agree on a delay before rendering. Replacing the outer minimum in the Lean rule with a maximum broke the bound proof. Five alternating warm saves of the original and excerpt took a median 515 ms before and 535 ms after. The new report grew by 39,552 bytes for the additional image and labels. All original PNGs and WAVs were byte-identical. Comparing the full sample to itself required no extra image and took 479 and 473 ms. Equal requested times cannot guarantee that two encoders sampled the same video frame.

## Timeline thumbnails

Measured on 2026-12-28 against 1faca5c. A hidden review panel used the five-second synthetic sample. Moving within two points of the same note 35 times at roughly 10 ms intervals used to restart the 80 ms wait each time. In five alternating runs per version the median first visible image moved from 554 ms to 117 ms. The old thumbnail disappeared on the next movement over the same time. The new one moves with the pointer and reuses the same decoded image. Moving across different times still waits for a pause.

The track showed 0–2.5 seconds. Selecting 3.9 seconds moved the axis to 2.5–5 seconds but left a thumbnail at 1.25 seconds. A request still in flight could also show a thumbnail from the old axis. The track now clears its tooltip and hover target whenever it rebuilds its coordinate mapping. In Recording.tla a cleared target is zero. An unchanged target retains the thumbnail. Delivery requires a matching target.

In two temporary builds the probe changed the axis immediately after the frame decoded and before the result reached the view. The cancelled task left the thumbnail hidden. Removing the cancellation check after decoding made the old 1.25 second frame visible again. This checks AppKit state and synthetic pixels. It does not measure display latency on an external monitor.

## Preparing both sides of a comparison

Measured on 2026-12-28 against 875ec18. Two branches of `compare` now prepare their evidence concurrently under separate temporary names. Each helper extracts frames and audio together. A trial with separate audio helpers reached four child processes and 165 MiB of summed resident memory on two synthetic 1080p movies. The combined helpers reached two children and 118 MiB. The baseline reached two and 79 MiB. These are process samples including shared pages. They can miss short peaks.

Five alternating warm runs per version used the same inputs and checked all 14 saved files byte for byte. Median times in milliseconds follow.

| Inputs | Preview before | Preview after | Save before | Save after |
| --- | ---: | ---: | ---: | ---: |
| Five-second sample at closePreview on both sides | 300 | 172 | 812 | 454 |
| Two eight-second 1080p movies at 2,950 and 4,420 ms | 538 | 364 | 1,830 | 1,104 |

The original replacement test could now change the first log before its own check had run. Holding the second helper until the first evidence folder existed forced the late change. Removing only the pair check before publication made the test fail. A change after the final check still lies outside this guarantee.

## Silent preview after an audio stall

Observed 2026-12-28 against 338692a and its working tree. In a hidden AppKit fixture a five-second movie with silent AAC stopped at 540 ms in a 250–3,400 ms selection. After Retry appeared, choosing Silent Video and playing to at least 630 ms took 12,272 ms. Changing back to Video + Sound during playback left the control on Pause. A sample requested after 200 ms arrived 15 seconds later with the cursor back at the selection start.

Disabling tracks earlier, omitting the seek, forcing a host clock while muted and making a second player on the same movie all left waits of about twelve seconds. A separate player on the video track alone reached 660 ms in 157 ms. Four rapid switches and a loop kept the selection and credited no sound. Returning to sound paused at 376 ms. The picture layer reported ready at all 246 samples taken 50 ms apart during recovery. Readiness cannot establish the displayed pixels.

At 100 ms intervals, decoded RGB matched on all 145 available frames of three synthetic movies, including a rotated picture delayed by 400 ms. The composition rendered black at four leading and five trailing instants where the source had no frame. The preview uses the same composition operation as silent export for the full original timeline. Source media and export choices stay separate from playback.

The closed Mac laptop had built-in speakers selected. The audio clock remained stopped and the listening check still failed. This does not establish a cause or what a listener would hear.

## A playing status with a stationary clock

Observed 2026-12-26 on a731846. A hidden fixture sought to 3,400 ms and never reached 3,650 ms. Its window had no keyboard focus. A separate AVPlayer on a synthetic gray movie with a silent AAC track reported ready and playing at rate 1, yet the item clock stayed at rate 0. Muting the player had the same result. A video without audio advanced, as did the original when its audio track was disabled. The cause of the stopped output clock remains unknown.

Silent preview now disables the active audio tracks and restores those tracks when sound is selected. In this condition seven consecutive muted seeks had failed. All twelve repeats with the tracks disabled passed without crediting sound.

Reenabling sound restored one track. The cursor held at 500 ms and the window offered Retry after three seconds. Switching straight to silent video took about twelve more seconds to complete a seek. The window showed Preparing playback during the wait. Pausing there kept the cursor at 2,000 ms after the seek finished. With no pause it advanced to 2,280 ms and credited no sound.

On 29e4ccb, selecting Retry blocked the main thread for 12.07 seconds. Manually pausing after a second and resuming blocked for 14.08 seconds. Instrumentation isolated the delay to reading the paused player's current time. Replacing the item, creating another player and cancelling pending seeks each left a wait of about twelve seconds in a separate probe.

The player now waits asynchronously at the displayed position if paused with a stopped clock. The same two AppKit actions took 102 and 101 ms to return, including the simulated button press. Pause during preparation kept the cursor at 500 ms and credited zero sound after another 14 seconds. Sixteen normal pause and resume cycles in silent preview added no seeks beyond initial positioning and the loop boundary. In temporary fixtures, a rejected seek offered Retry and interrupting a delayed seek let a fresh request supersede it. Both continued from the chosen time without crediting sound.

The listening check still requires progress with an enabled audio track. A stopped clock fails it with a diagnostic. This experiment cannot establish what a person heard.

On 2026-12-27 the listening check stopped again on d314f19. Outside the app, a gray MP4 with a silent AAC track stayed at zero while the same video without the track reached 3,113 ms. The default output device reported advancing sample times. Two additional players stayed at zero. One explicitly selected the same output. The other used PCM audio. The cause remains open.

In a hidden panel the stalled player kept all 5,000 ms of synthetic sound unplayed. It now suggests checking audio output and offers Retry. The English and Korean prompts fit the status row. An interrupted seek and a stationary muted preview in separate fixtures still showed the general stall message. A moving silent preview advanced past three seconds without crediting sound.

## A test window that took the keyboard

Observed 2026-12-23. `make check` stopped once in `menu-flow` with `Trace/BPT trap: 5`. It passed when rerun.

**What happened.** The crash address was the timeout of a playback wait for 3,650 ms. The system log showed the seek to 3,400 ms succeeding and no request to play after it. The test had become the front app 0.2 s earlier. `performKeyEquivalent:` then ran `performClick:`, which the test never calls through a key. Another app was front again 1.1 s later. No save panel opened, which rules out Return. Space, the shortcut for pause, is the remaining key with this effect. The key itself was not logged.

**What it was not.** The first explanation was a two-second wait under heavy load. Reading the crash report disproved it. The traced playback test also passed 5 of 5 runs under CPU load and 18 of 18 runs in parallel. An injected Space reproduced the timeout in 3 of 3 runs.

**Why it was possible.** Each run had its own recording folder, clipboard and preferences. It still shared one keyboard focus with the person using the Mac, and nothing said so. The product code that brings a window forward ran unchanged in the test.

**What changed.** A fixture build never shows a window, activates the app or accepts the keyboard. [Focus.swift](../../native/Focus.swift) is the only file that activates the app. In fixture builds it leaves windows transparent and behind others. `make check-focus` refuses activation anywhere else, and the playback test stops if its window gains focus. With the change, 3 of 3 runs passed with the same injected Space. A deliberate pause still timed out.

**Why it was hard to see.** The optimized test dropped its failure message. `menu-flow` is now built without optimization and reports the file and line of the failed check. The capture fixture stays optimized because [Profile.ts](../../tools/Profile.ts) measures it, so its checks print their own file and line. An unexpected alert ends the test with its text instead of waiting on screen.

**Related places.** The note panel, region picker, interaction prompt, alert and site image renderer now use the same function. The site probe never activates its window. Fixture builds also hide the menu bar item and play about 80 dB below normal volume. They still open the audio device, because playback progress depends on it. The real activation path has no automated check, so open a review window by hand before a release.

## Broken guards

In temporary copies, breaking 15 guards in these Rust callers one at a time failed the unit tests. Accepting a command claim for a display changed the status that Session.ts now requires. Letting `fits` run one point past the edge stopped the fixture. Eight changes to the TLA+ actions each violated Safe, including publishing with a pending note, swapping saved and cancelled, replying before a save and skipping approval.

A separate comparison used 260 generated timelines with variable boundaries, missing and quiet readings and overlapping microphone gaps. The union of `moments` sound ranges matched an independent set of qualifying milliseconds. Every eighth example also checked the gaps in each `review --all` context. These synthetic metadata checks exercise clipping and ranking inputs. They cannot locate a peak within a second.

Lean also bounds the context interval by the caller's interval and distinguishes before and after output prefixes for arbitrary suffixes. The model distinguishes an explicit recent selection from the automatic shortcut. Substituting the refreshed candidate for the selected ID in Recent violated Safe. A temporary AppKit harness opened the synthetic example at 1958 ms and checked the cursor. The menu fixture opens the real review window and checks the second hover wins before closing it. The finite model permits two hover targets and cancellation. Allowing stale delivery violated Safe. It checks ordering only. Physical trackpad gestures remain a manual check.

The build compares generated Swift and Rust against the checked-in outputs. Compilers, source emitters and correspondence between a model and runtime calls need independent review. Change a guard in a temporary copy and confirm the property can fail. An earlier version of the model explored 10,286 distinct states. Allowing screen or action samples during annotation violated Safe in a temporary model. Replacing the current-session condition in Original with any nonempty candidate violated Safe in a temporary model. In a temporary copy, replacing the equality check in Copy with a check for any nonempty receipt violated Safe. The silent export check inspects the track list. An audio and video boundary example decodes without honoring edit lists. It checks the silent interval, mean luma within 0.05 of code 16 and every peak at or below 20. These bounds allow encoder rounding. An independent silent clip with a single 4 × 4 white spot is a negative control. Another example selects an interval ending while the picture is still, verifies both track durations and reads the last 20 ms.

## Notes and timelines

Lean proves that keeping all explicit notes separately and limiting the other events preserves the note subsequence. The generated predicate excludes host events even when their kind is annotation. The theorem covers list selection. JSON parsing, event persistence and the later chronological merge remain implementation boundaries. Both Swift and Rust use the generated rewind rule. A synthetic run with 32 notes inside 310 ms and one same-named host event returned 32 notes and 24 automatic candidates. The menu fixture jumps to a note through its AppKit menu item. [Review.swift](../../tools/Review.swift) checks the final note and sound through bounded submenus in `make measure-review`. Directly invoking the menu delegate does not test physical input. See [the focus investigation](#a-test-window-that-took-the-keyboard). A separate synthetic AppKit popup exercised the root menu. Before adding playback progress, a 5,745,187-byte synthetic timeline response matched the previous CLI byte for byte. A temporary sibling capturing stdin also received identical JSON from `open`.

The menu reads a stream only for `start`. [MenuFlow.swift](../../tests/MenuFlow.swift) feeds four messages through a pipe and rejects the same bytes as a single reply. A temporary reader accepting only the last line failed that check. Another run wrote 50,000 synthetic level messages with Korean IDs in 173-byte chunks and recovered all of them and the final receipt.

Only explicit notes allocate annotation details in the menu. A synthetic timeline with a drag, a host event named `annotation`, a note at the same time and a click keeps four markers and one note. The menu fixture reads the note text and jumps to the marked frame.

Recording.tla distinguishes editing, submission and durable storage of one note. Stop can race submission. Finish waits for the submitted note, matching the session writer draining capture output and syncing before publishing. TLC visited 48,826 distinct states. The model covers one note and rules out a saved receipt before durable storage or after discard. Swapping the saved and cancelled outcomes violated Safe. Removing the pending-note guard also violated Safe in the earlier model. Pipe delivery, request correlation and process failure remain implementation boundaries. An unsubmitted note may be cancelled. The model does not establish device durability.

The generated badge predicate rules out display, region and unknown app ownership under the scope mapping in Capture.swift. The OS supplies the filter identity and menu visibility. Check those separately on a Mac. The fixture steps back from 2000 ms to 1250 ms in AppKit, draws a rectangle, enters text and checks both timestamps. Cutting from 1000 ms preserves frame and freeze times at 250 and 1000 ms. Test input is synthetic.

Lean proves that bounding and rebasing timestamps preserves their order and that nested cuts agree with one direct cut. The event reader, context summary and clip writer share the generated projection. A mark attaches its text and rectangle to the selected frame. Later timing fields stop at the interval boundary and report truncation. The synthetic clip check extracts two different rectangles from one timestamp.

The indexed sheet and moment selector share the Lean-generated near_peak predicate. nearPeakRatio proves that comparing a score with the peak minus its integer fifth implements the 80% threshold without multiplication overflow. This proof does not establish that the index includes every change or that a chosen frame conveys the issue. The incident experiment checks sampled times separately from the media decoder.

The Lean event projection retains kind and data, removes the session key and is idempotent. A synthetic export aligns a host event named move with a null payload. A movie path alone cannot inherit that event from the folder.

The Lean theorem `noteContext` bounds the wider interval from a note's selected frame through completion by the caller's limits. The fixture queries 207 ms late and verifies the exact and wider commands, a restricted interval, and rejection of an out-of-bounds crop. Synthetic reverse dragging checks the rectangle returned by the picker. Pixel conversion, window movement and permission to view the selected recording remain outside the proof.

## Exports and input revisions

Export.tla visited 61 distinct states with three revisions at one path. `Probe` observes the input before reading the manifest or probing a movie. `Choose` requires that revision when returning the input details. `Begin` models the conditional export check. `Read` samples a source while staging. `Publish` checks for changes after staging. `Copy` requires the selected revision even if another receipt arrives. Dropping each equality check individually violated Safe. The model assumes changes advance the observed revision. It excludes a replacement restored between checks, an adversarial filesystem and changes to the output after publication.

An archive with audio in the movie and a missing or false microphone declaration previously produced a soundtrack in both video and folder exports. Both now contain only a video stream in these cases. A declared but absent track fails an export requesting sound without leaving an output. An explicit silent export succeeds. Removing either the declaration or the silent choice from the Lean rule failed `audioScope`.

Recovery probes a playable partial file once and passes that observation to the excerpt writer. In three runs each with a synthetic movie with and without audio, a wrapper counted one probe instead of two. Total elapsed times overlapped. The recovery check also verifies the original bytes, absence of a manifest and unchanged latest selection.

A probe wrapper replaced a silent standalone movie with the public example after reading the track list. The old inspection and timeline reported no sound with the replacement’s revision. A conditional video export then contained audio. Both commands now reject the change without returning a receipt.

A control replaced a 2,140-byte black movie with a same-sized white one at the same path. The earlier CLI exported white pixels with a matching ID. A conditional export rejected the stale choice. The fixture also changes an event without changing its byte count and checks that an explicit movie path remains independent. A temporary media helper runs the real encoder and changes the synthetic manifest timestamp before returning. The CLI rejects this result without a destination or leftover staging directory. A fresh selection succeeds.

All four exports with the inspected revision returned audio flags matching their streams. Separate probes found 2.7 seconds per track, with video and audio in the movie and folder, only video in the silent file and only audio in the WAV. The three-second incident omits the end of the recorded question. The full five-second example includes it.

## Playback and the review window

Playback.tla visited 6,396 distinct states. A pause while seeking or with a stopped clock, and an interrupted seek, require a new position before resuming. Removing the guard in `Play` broke `NoEarlyResume`. It uses five times, three sound samples, three available samples and one pending obsolete completion. `Seek` clears intent and the time anchor. `Finish` starts only on current intent. `Stale` models the cancellation check. `Fail` cancels a pending seek. `Sample` credits at most two model steps, restricted to sound. `Reopen` takes input equality as a parameter. Credited sound must be measured, available and traversed unmuted on that input. Letting an old completion start playback, carrying marks to another input, keeping the anchor on mute, leaving playback active on failure, ignoring the measurement or ignoring availability each violated Safe in separate temporary models.

The sample’s `recent` and `inspect` results both reported the 69,136 bytes in `recording.mp4`. The synthetic menu check compares the latest entry, the recent submenu and the player subtitle. With default AVFoundation tolerances, the sample preview at `00:02.200` decoded the opening frame. Requesting zero tolerance on both sides returned the frame at `00:02.200`. The menu check compares the hover image with a separate exact decode, checks its position label and checks a 2.7-second selection while the cursor is outside it. A separate check switches to a silent export with no event log, checks that the preview is muted and verifies the export command. With events available, the preview also indicates that they will be omitted.

The fixture steps back from `00:02.000` to `00:01.250` and checks the relative label. An export with audio and events names both tracks in the menu. A synthetic UI check compared the widths of controls and their contents in English and Korean at 30 and 480 minutes, including 480 notes, 14,400 sound intervals and 960 gaps at the longer duration. Both the silent and full export rows fit the 800-point panel. The movie is five seconds long. These checks exercise the timeline metadata and layout.

The synthetic player check uses a silent AAC track, a declared 380 ms gap and a separate movie without an audio track. It invokes AppKit controls, observes AVPlayer time, checks that a jump leaves the handles unchanged, pauses and resumes from the exact next millisecond. A loop exhausts the selected sound. Reopening the same movie restores zoom and the silent export setting. An explicit focus or a changed file timestamp clears that state. A missing file disables playback. Separate synthetic panel checks opened the Notes, Sound and Recording gaps pull-downs in English and Korean with 480 minutes of metadata. The README images render only the controls using the public synthetic input and simulated progress. Waiting for the audio track to be ready reproduced both localized images byte for byte. No screen or microphone capture is involved.

A one-second movie with a 250–750 ms PCM segment and a meter covering the full second starts at 250 ms and credits exactly 500 ms. The warning changes with the selection. In a separate five-second AAC probe with a declared 5,200 ms duration, AVPlayer advanced beyond the media end. The 4,400–5,200 ms selection credited 600 ms and flagged 200 ms as unavailable. A reference set of individual milliseconds matched 100,000 synthetic progress updates and 10,000 restores. A second run changed the available audio at each step, including loss of the full track and its return, with the same counts and no mismatches. The checks do not detect missing samples inside a nonempty edit segment.

A missing movie and a movie without an audio track both used to leave a full second of measured sound on the unplayed counter. The fixture checks that all 1,000 ms now appear as unavailable, with zero remaining and zero played. The movie without audio can still play its picture. Choosing Silent Video explicitly mutes both preview and export.

In a separate 24-cycle AppKit probe, each close released the review controller, track and AVPlayer observed through weak references. The process reported four or five open file descriptors after each close. This checks object lifetime under rapid selection, play and hover. It does not bound resident memory.

## Pages, audio and comparisons

The Lean pageProgress theorem proves that a valid cursor advances to the next minute or the end and that its padded context stays inside the selected range. Rust uses the generated page function with saturating addition. A synthetic 133-second movie restricted to 1.5–130 seconds produced three consecutive pages with 62, 64 and 10.5 seconds of audio. The offline check exercises the guide and a bounded page with IP sockets denied.

Review audio uses the same PCM buffers for WAV and optional FLAC. The helper reopens a completed FLAC and checks its rate and frame count. The integration fixture compares the decoded samples with WAV and checks missing intervals. The offline fixture checks WAV reuse for a short context. On this Mac, direct 8 and 16 kHz encoder probes yielded unreadable 42-byte files below 4,608 frames. Review therefore uses WAV below 4,608 ms at the minimum supported rate of 1 kHz. Separate CLI runs at 1, 287, 288, 289, 4,607, 4,608, 4,609 and 5,000 ms produced the expected frame counts. Altering a cached FLAC invalidated its seal. Decoder and client compatibility are runtime assumptions.

The Lean theorem `pageMembership` characterizes every context containing an event after an arbitrary resume point. The generated Rust `contexts` function yields the first and last candidate cursors, which coincide outside overlap. Removing the backward padding from that calculation failed the proof. The single owner is determined separately by the half-open page bounds. The executable fixture checks a note at exactly 60 seconds, a host event named annotation, a cross-page confirmation and exclusion of note text from stored manifests. Fifty temporary synthetic logs with shuffled rows, restricted intervals and resume points matched the previous window planner and separate request reader. These checks assume a readable log and accurate block metadata.

The Lean theorem `resumePartition` partitions the remaining half-open interval into one owned page and the rest. It says nothing about the local filesystem, recorded media or what a person has reviewed.

A 133-second loop of the public synthetic sample was restricted to 1.5–130 seconds. A newer session became latest after page one. The original folder rejected that input and resumed twice using the saved library ID, bounds and next offset. Changing event timing in the first page produced a new first page, preserved the old one and reused the second. Seven paired runs on this Mac for the middle 60 seconds gave median wall times of 1,384 ms for a fresh folder and 42 ms for a verified retry. The comparison includes CLI startup and covers one synthetic movie with a warm filesystem cache. The offline check rejects damaged audio and cross-input reuse. The AppKit fixture verifies that copying an audio-only request never suggests opening the WAV as a video.

Lean generates the Swift rule for grouping identical samples and the Rust transition table for host outcomes. For every finite sequence, uniqueStart proves that only one start reaches a non-ambiguous state. confirmationOrigin proves that entering confirmation requires an application followed by a match. A mutation allowing confirmation from Pending fails this proof. Rust maps a malformed application to Clear and checks revision equality in log order. Parsing, the event mapping, code emission, image equality and host truthfulness remain runtime assumptions. The synthetic log uses both examples from the host guide. A synthetic clip checks repeat extraction of a delayed 44.1 kHz tone, a fully missing page, collapsed identical frames, and a confirmation for the wrong revision followed by a matching one. The recording model covers host acknowledgement and publication ordering. It does not prove media decoding or application outcomes.

A comparison publishes one directory after both evidence folders and `comparison.html` are complete. Explicit comparison times open on the selected positions. When a shared event aligns the recordings, both outcome frames appear first if available. Each later frame reports its own elapsed time. One choice switches both images together. Without a later pair, both selected frames stay visible. Nearby frames and marked regions remain in the details. Displayed positions round-trip through the CLI time parser. The report follows the first nonempty locale in `LC_ALL`, `LC_MESSAGES` and `LANG`, with Korean for `ko` and English as the fallback. JSON times remain milliseconds. The fixture exercises ambiguous alignment, a failing second extraction, a shared host event, distinct explicit times, the subsequent pair, a silent movie without audio, marked annotation regions, and exclusion of raw note text and source paths from `comparison.html`. The offline check also verifies `compare --out` with IP sockets denied. In a separate synthetic comparison, a save at 950 ms and one at 1,400 ms aligned across different movies. Only the latter turned white at 1,500 ms. The exported frames showed the difference. The host supplies the identity of the action. Alignment does not establish that a fix succeeded.

A synthetic host chose the second shared slide at 1.000 and 2.500 seconds. The first view originally showed 1.400 and 2.900. With scripts disabled, Chromium and WebKit now show the selected pair first and both later frames carry +0.400s. The English and Korean examples show different offsets of 0.342 and 0.380 seconds. At five widths from 320 to 1,280 pixels, enlarging and closing either frame kept both selected positions. The old site examples contained links that navigated away. Substituting each previous HTML file separately in a copy broke the renderer check. The site check opens each enlarged image in WebKit and compares it to the visible frame.

## Host lifetime and discovery

An observed stdin EOF with `--stop-on-stdin-eof` uses the existing Abort transition during startup and Stop after readiness. The model covers the ordering after observation. It cannot prove pipe delivery or process lifetime. The synthetic CLI check closes both output readers, syncs a host event and drops the only stdin writer. It requires a successful exit, a readable recording for that exact ID and removal of the control socket. A closed input at launch must leave no session. Independent starts retain their normal stop behavior with stdin redirected from the null device.

A Swift Process host killed after readiness closed its Pipe. The fixture published the same ID and FFmpeg decoded the complete five-second synthetic movie. A delayed helper killed through host loss before readiness published nothing. Disabling the live stdin poll in an isolated build left the session active after EOF. These checks used no device streams.

The synthetic handoff opens the bundled CLI through a symlink, removes the link, changes PATH, the working directory and SPKA_HOME, then runs the returned review command. The test checks the selected recording, sheet and audio, and verifies that selecting a movie keeps its scope. Replacing the ad hoc helper with a differently signed build in a disposable bundle made discovery fail. Loose development binaries have no outer signature.

`make hardened SIGN_IDENTITY=-` rehearses packaging in `target/hardened`. On this Mac the menu, CLI and helper all carried the runtime flag and audio-input entitlement. This check cannot establish microphone consent. `make distribution SIGN_IDENTITY=FINGERPRINT` requires a valid Developer ID Application certificate and requests a secure timestamp for each signature. It stages a local app in `target/distribution`. It does not install, notarize or upload the app. A missing identity failed before staging. Actual Developer ID signing, notarization and permissions after upgrading remain unverified. See [Apple's signing guide](https://developer.apple.com/documentation/xcode/creating-distribution-signed-code-for-the-mac/).

## Samples and the site

The 0.6.0 scrolling sample produced 5,701,882 bytes for `01:00` and 55,180,568 bytes for `10:00`. Both reported zero dropped video frames. The README and site label the two longer sizes as estimates. [Reproduction and byte counts](../Measurements.md#scrolling-text) distinguish the signed installation from the ad hoc build.

The English and Korean walkthroughs are silent. `make site-assets` draws the review controls offscreen from the same AppKit view as the menu, using the synthetic movie and timeline. The player and sample images show `00:01.958` and `00:02.058`. The generator checks the incident from `00:00.458` to `00:03.458`, the five-second page and the two rebased events in the selection from `00:00.900` to `00:03.600`. The 25 responses for the host example come from `spka events --requests` with synthetic events. Two runs on this Mac produced identical hashes for the 35 site assets and ten documentation media files.

The README sample ran in both locales with 0.6.0. Trimming from `00:01.550` changes the position of `closePreview` from `00:01.958` to `00:00.408`. Opening each local report in Chrome at 320 px loaded all eight images and both audio excerpts without an HTTP request. Switching to the result showed `00:02.300` and `00:00.800`. The separate before/after example aligns `00:01.958` with `00:01.420`. `make site-check` switches both frames, decodes the guide videos in WebKit, checks copy actions with a test clipboard, filters the guides and replays the host example. The routes include narrow and wide viewports and pages with JavaScript disabled. `make offline` reviewed and exported the sample with IP sockets denied.

On 2026-12-25, `make site-deploy` uploaded version `cd378f4d-e8e3-4885-ad80-f94819ee51d5` at `a0d1c1f` and its immediate public check saw an older version header on `/demo/after-2200.png`. Seconds later the same response carried the new version, and repeating `check-site.ts --deployed` with the same build passed without another upload. The deployed check now retries observed older-version responses under one shared one-minute deadline, including the home probe, so asset propagation does not report a false failure while a missing header, unexpected status, lasting split or another check failure still stops verification.

On 2026-12-25, `make site-deploy` uploaded version `6a270f2c-3a14-4d5b-bc12-3e8b1afdfe77` at `d19af4b` after publishing the frame export revision clarification. The local site check passed before upload and the immediate deployed check matched the build. Only the English architecture page and the llms bundle changed.

Later on 2026-12-25, `make site-deploy` uploaded version `5ce51228-1e61-431a-9cc3-6f224a533e20` at `19353ca` after the staged frame sync clarification. The local check and immediate deployed check matched the build again, with the same three architecture and llms files updated.

On 2026-12-26, the fingerprinted-asset deployment was followed by retiring the mutable aliases: `make site-deploy` published version `7283affe-a931-40e2-b130-dea772520c90` at `276e88b`. Generated HTML uses content-hashed `/assets/...` CSS/JS with immutable caching; `/styles` and `/client` are no longer emitted and live requests for the old aliases return 404. The site check compares delivered bytes and cache headers. Axe WCAG A/AA and best-practice scans passed across the sitemap after fixing the landing measurements link underline, focusable code blocks, and wrapped DevTabs code. No real screen or microphone content was involved.

The 0.6.0-dev app bundle at 928ed61 totaled 2,204,938 bytes with ad hoc signing. [Alternating trials](../Measurements.md#development-build) cover 20 pairs of complete synthetic sessions and eight sessions shared between the two builds' CLIs. The initial browser script shrank from 118,949 bytes at 50426d2 to 2,815 bytes in the guide build, both minified before transport compression. CLI and host pages load a further 1,725 bytes. The home example and the offline report both switch without JavaScript.

## Installations and releases

In a temporary local install, corrupting the staged CLI failed strict signature verification and left the old tree intact. A valid swap removed an obsolete file. A second identical install retained the same directory inode and the shell link resolved to the embedded CLI. These checks exercise the local Mac filesystem. They do not model power loss, competing installers or Homebrew upgrades.

The 0.6.0 CLI, SpkaVersion and CFBundleShortVersionString agreed in both the ad hoc build and the signed installation. The Mac upgraded from 0.5.0 through 0.6.0-dev to 0.6.0. The menu, CLI and capture helper retained their bundle identifiers and Apple Development certificate. Both directions of the designated requirement check passed. The shell link resolved to the new CLI. No live screen or microphone was recorded, so consent after the upgrade remains unverified.

A cached 0.5.0 ad-hoc app and the installed certificate-signed 0.7.0-dev app shared `com.spilist.spkaloud`. LaunchServices resolved the cached copy, and TCC recorded the Input Monitoring grant with its ad-hoc CDHash. The certificate-signed app then failed the requirement with `authValue=0, authReason=5` without prompting. Unregistering the stale copies and resetting `ListenEvent` for that bundle ID made the installed app produce a prompt and record the certificate designated requirement; later certificate-signed installs retained access. [MenuFlow.swift](../../tests/MenuFlow.swift) checks the menu notice and hidden retry after a failed explicit request, but cannot show macOS identity resolution or whether a prompt appeared.

The public 0.5.0 tap built from its Git tag in a private Homebrew prefix. The formula test, CLI symlink, version, help, signature, overview command and README example passed. This run used an existing Rust toolchain. Automatic installation of Rust and its dependencies is a separate check.

## Command design on 0.1.0

The synthetic menu test stops a session, copies the original path to a private pasteboard, clears it, saves an excerpt and verifies that only the excerpt path was copied. The fixture exercises a separate restart and a denied start. With the example above, cutting the result again at [500,1500) yielded the same event file byte for byte as cutting [1500,2500) directly. The two events moved from 1958 and 2121 ms to 458 and 621 ms. No equality of encoded pictures or waveforms is implied.

[Session.lean](../../proofs/Session.lean) proves the nested event law. [Recording.tla](../../proofs/Recording.tla) admits both immediate original handoff and an explicit export. Allowing any nonempty candidate for the original produced a counterexample. The model abstracts identity and completion. The [menu fixture](../../tests/MenuFlow.swift) exercises the actual CLI and pasteboard binding. Neither measures the reviewer's comprehension. A live usability trial should ask whether an independent reviewer finds the right action, hears the whole question and confirms the changed outcome in a second recording.

## Sharing the local transcription boundary

On 2026-12-29 the optional adapter command became `transcribe-adapter-v2`. `spka transcribe` now accepts audio files, converts every source to 16 kHz mono PCM16, passes answer boundaries and cached digests, validates ordering, overlap, boundaries and cache references, and streams each validated segment before a final result. It reports an adapter cache identity, rejects changed inputs and isolates the adapter environment. Explicit `status` and `prepare` keep model downloads separate from transcription. Signal cleanup removes the private WAV and stops the adapter.

`make check` and the focused `tests/Transcribe.ts` passed, including synthetic WAV, M4A, 8 kHz input, stale revisions, `INPUT START END --if-revision VALUE`, a failing adapter after one streamed segment, a cached `text:null`, a noisy `prepare`, an environment sentinel and SIGINT cleanup. Direct WebM/Opus remains outside AVFoundation probing; Jangpyo decodes its WebM recordings to WAV before handing them to spka. We also ran synthetic English and Korean speech from macOS voices through the real Qwen adapter and checked the returned words, times and digests. This does not establish recognition for every speaker, room or device.

The Jangpyo integration then passed the same transcription suite against both its protocol fixture and the built `spka` binary. It covers missing models, background preparation, resume, cancellation, deletion during a run, answer-boundary changes and a stuck adapter status. The remaining hands-on checks are physical microphone speech, real model downloads and an installed-app upgrade.
