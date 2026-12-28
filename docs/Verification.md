What is proved, what is only tested and what still needs a person. Run `make check` after the [setup](Development.md#set-up). It includes the three TLA+ models and stops if Java is missing. The first run downloads TLC 1.7.4 into `target/` and checks its digest. Set `TLA_JAR` to use another copy. `make check-model` runs the models alone.

Each promise in a `.cfg` file has one deliberate fault in [ModelFaults.ts](../tools/ModelFaults.ts). The check breaks that guard in a temporary copy and fails unless TLC reports the named promise. A promise without a fault also fails, so a model that no longer tests anything cannot pass quietly.

Run `make check-generated` with Lean alone to compare generated sources and the [concept map](Concepts.md). Regenerate the map with `lean --run proofs/Route.lean map > docs/Concepts.md`. The `first` and `region` theorems cover selection order in the model. The correspondence check catches stale output. `listedConcepts` and `noDependencyCycle` refuse an arrow to an unlisted concept and a circular need. `smallestStandsAlone` checks that the smallest useful set needs nothing outside itself. The arrow verbs, rules, confusable names, reasons for each need and choice of useful set are human judgments. The descriptions were last read against the 0.6.0 sources. These checks cannot prove their wording or the behavior of a system picker.

[Review.ts](../tests/Review.ts) changes a note without changing its size or the movie. Commands from the old review must refuse the new input. [Export.ts](../tests/Export.ts) replaces each side of a comparison between preview and save. It also holds the second side until the first has finished staging, then changes the first log. Either side can finish first in [Export.tla](../proofs/Export.tla). Checking only one side at `Begin` breaks `StartedInput`, and checking only one at `Publish` breaks `UnchangedExcerpt`. The model treats the final checks and publication as one step. File metadata cannot lock either input.

A review page records the same CLI and native helper build as `spka --version --json`. The build enters the page directory key before reuse. [Review.ts](../tests/Review.ts) opens one synthetic session both by ID and by absolute path with a different recording home, checks reuse in both directions and rejects an altered folder ID. On the synthetic sample, switching only the helper to a differently signed build created a separate page. Switching back reused the original. The extra read of both executables cost about 8 ms per command on this Mac. A batch reads them once. File metadata checks detect ordinary replacement during rendering or reuse. They do not lock an installation or account for changes to system codecs.

The comparison page uses native popovers so the selected time and audio stay in the report when someone inspects a frame. The heading follows `alignmentMode` even when an event is named `explicit times`. Older reports without this field cannot distinguish that name from two selected positions. When input revisions match, the report flags two positions in one recording or the exact same position on both sides. The details show both full input revisions from comparison.json. The public demo uses fixed example identifiers. Selected frames load immediately; offscreen detail thumbnails use browser lazy loading so a long report does not decode every frame before inspection. The [render tests](../src/comparison.rs) check that explicit times open on the selected pair, a missing later frame keeps both selections visible, detail thumbnails remain lazy, and both site examples match the renderer for the stored evidence. The displayed offsets use `elapsed` from [Timeline.lean](../proofs/Timeline.lean). The `aligned` theorem recovers a later time from its anchor and offset. It assumes the ordering and says nothing about decoding or the cause of a visible change. For each playable clip the displayed frame must lie in its own half-open source interval. The report uses `in_interval` and `offset` from [Session.lean](../proofs/Session.lean). Given a valid window, `rebased` proves that the offset is inside the clip and adding the start recovers the selected frame time. The label marks a position even in padded audio. It cannot establish that the microphone captured sound there. [Review.ts](../tests/Review.ts) checks that a side without source samples has no cue.

The [site check](../site/scripts/browser-check.ts) opens each side with enlarged text and checks that the close button fits and that switching times keeps the images in place. It also checks that focus stays on the enlarged frame when the covered thumbnail requests it and returns to that thumbnail after closing. Verify Tab, scrolling and Escape in the host browser with scripts disabled.

[Session.ts](../tests/Session.ts) checks that the recording process, the client
asking it to stop, the recent list and a fresh inspection agree on the local input revision.
The receipt uses the open files after the final renames. The manifest stores no
revision of itself. File identity, size and timestamps are change indicators.
They do not authenticate a recording.

[Review.ts](../tests/Review.ts) substitutes a receiver for the review window.
It checks the requested time and input revision, changes the event log and verifies
that `open INPUT --if-revision VALUE` refuses the changed input before launching the receiver.
The check covers preparation of the timeline. It cannot lock the files during playback.

## Promises for a person to judge

A proof shows that a rule holds. It cannot show that the rule is what people need. Read the left column and ask whether each sentence should be true. A name in the right column is a Lean theorem or an invariant of a TLA+ model.

A note follows one path from the shortcut to review.

| Promise about a note | Checked by |
|---|---|
| Looking back reaches at most five seconds and never before the recording starts. | `rewindWithin` in Session.lean |
| While a note is open, the picture holds still and the microphone keeps recording. | `heldFrame` in Session.lean, `HeldPicture` in Recording.tla |
| “Saved” appears only after the note is on disk. | `SavedNoteOnDisk` in Recording.tla |
| A cancelled note is never reported as saved. | `CancelledNoteDiscarded` in Recording.tla |
| A recording is not finished while a submitted note is still waiting. | `NoteBeforePublication` in Recording.tla |
| The list of moments keeps every note, however many other events there are. | `retainNotes` in Session.lean |
| Opening a note goes to the chosen moment and shows its text. | [MenuFlow.swift](../tests/MenuFlow.swift), without a proof |
| A shorter note can end while an earlier note is still active. A point note appears on its exact frame. | `noteInterval` and `skipEndedNotes` in Session.lean assume ordered starts and an upper bound on earlier ends. MenuFlow.swift checks the displayed caption, ties, explicit selection and the return of the earlier note. |
| `around` can link to an active note from an earlier block. | `scanCoversNote` in Session.lean assumes the selected start is in scope and the block bounds the note end. Rust checks delayed notes, old indexes and host rows. [Session.ts](../tests/Session.ts) checks the writer and [Review.ts](../tests/Review.ts) checks links, crops and the interval. An incorrect bound can hide the link. |
| A note keeps its place when an excerpt is cut again. | `projectTwice` and `nestedCut` in Session.lean |

Together these cover the note's principle in the [concept map](Concepts.md): save a note and later open that moment in review. The step from a saved row to the menu is checked with one synthetic recording, not proved.

| Promise about recording and sharing | Checked by |
|---|---|
| Choosing a region starts with a drag, not a system picker. | `first` and `region` in Route.lean, `DraggedRegion` in Recording.tla |
| When confirmation is required, nothing is recorded before it. | `ApprovedStart` and `NothingBeforeStart` in Recording.tla |
| An incomplete recording never appears as the finished original. | `CompleteOriginal` in Recording.tla, `validMedia` in Session.lean |
| A host hears “saved” only after its event is saved. | `SavedBeforeReply` in Recording.tla |
| A timeline thumbnail belongs to the current pointer target. Repeated motion over one note keeps its image. | `CurrentPreview` in [Recording.tla](../proofs/Recording.tla) checks delivery against the target. [MenuFlow.swift](../tests/MenuFlow.swift) checks the decoded picture, reuse and dismissal after the track recenters. The [delayed completion experiment](records/CheckExperiments.md#timeline-thumbnails) tests the cancellation boundary. |
| The copied request names the recording or excerpt the person chose. | `ChosenCopy` in Recording.tla |
| Excerpts and comparisons with `--if-revision` use the inputs selected for review. | `ReviewedInput`, `StartedInput` and `UnchangedExcerpt` in Export.tla |
| A silent choice or a recording without a microphone never yields sound. | `audioScope` in Session.lean |
| Sound counts as played only if it was measured, available and played unmuted. | `HeardSound` in Playback.tla |

## Claims and limits

| Claim | Evidence | Boundary |
|---|---|---|
| Both later frames use the same delay. It is the largest delay within both windows up to the later of the two requested outcomes. | [Timeline.lean](../proofs/Timeline.lean) proves `commonDelayFits` and emits the Rust rule used by [compare](../src/evidence.rs). | Each selected time must lie within its window. [Review.ts](../tests/Review.ts) checks the planned and saved times against a clip. The decoder determines which image is visible at that position. |
| Elapsed time is monotone and saturates before the start | [Timeline.lean](../proofs/Timeline.lean) emits Rust | Platform clocks and processing delays |
| A comparison candidate has one time on a side exactly when that side recorded the action once. A repeated time remains ambiguous. | `onceIff` and `repeatedStays` in [Timeline.lean](../proofs/Timeline.lean) generate the Rust state transitions | Assumes all events for the same kind and payload reach that state. Rust exercises both scan orders and [Review.ts](../tests/Review.ts) checks the recording boundary. Exact payloads alone cannot establish intent. |
| A region starts with a drag and must fit the display | [Route.lean](../proofs/Route.lean) and [Crop.lean](../proofs/Crop.lean) emit Swift | AppKit events, display changes and scaling |
| Requested tracks must be present, pointer scope is checked, and only a live menu can stop | [Session.lean](../proofs/Session.lean) emits Swift | Device delivery, permissions and identity observations |
| Immediate handoff requires the completed observed session. A prior original requires an explicit choice. Both keep the observed revision. An excerpt requires a matching export receipt. | `pinned` in Session.lean emits the menu predicate. `Probe` and `Choose` in [Export.tla](../proofs/Export.tla) model observation and rechecking. [MenuFlow.swift](../tests/MenuFlow.swift) replaces a selected log with identical bytes and checks refusal to open or copy it with a private pasteboard. | The recipient must run the copied command with its revision check. File metadata does not lock the files. |
| A menu excerpt requires the observed input revision before encoding, before publication and on the receipt | [Export.tla](../proofs/Export.tla) and [Export.ts](../tests/Export.ts) cover replacement, staged output and a fresh selection. The menu fixture checks that rejection leaves the private clipboard untouched. | Metadata checks assume that changed files have distinct observed revisions. They do not authenticate contents or lock the input. |
| Command scope, media validity, interval membership, nested cuts, event offsets and a bounded interval containing the requested instant | Session.lean emits Rust. Adjacent intervals are disjoint and rebased events fit the selected range. | Native media codecs have their own timing precision. |
| Every meter slice contains exactly the frames in its current bin, starting with the first unprocessed frame. | `meterSliceExact` in Session.lean emits the Swift calculation used during capture and playback analysis. Omitting the ceiling adjustment broke the proof. [Review.ts](../tests/Review.ts) checks a PCM impulse exactly at 150 ms and another one sample before 350 ms in the player timeline. | Assumes integer sample rates, valid presentation timestamps and packed PCM. The proof starts after converting the timestamp to ticks at 1,000 per frame. A peak identifies a bin and cannot establish speech or audibility. |
| A reading fits only when every recorded millisecond of its bin is in scope. An event in the page has the same owner under direct lookup and interval membership. | `wholeMeterBin` and `slotMembership` in Session.lean. Clipping to the request instead of the recording or reversing the elapsed time breaks the respective proof. Rust checks a sound spanning a window edge, missing readings, the last partial second and both ends of each rendered interval. | The proofs assume a positive width and ordered intervals. The tests check the CLI layout and the meter index supplied to the generated rules. |
| Joining touching or overlapping sound bins and gaps preserves their union within the request | Lean proves `joinedWindows` for a pair. Using the second endpoint in place of the maximum in a temporary copy broke the proof for nested ranges. Rust tests partial edges, threshold, missing readings, final bins, overlapping gaps and unlocated gaps. The menu fixture jumps with a narrower export selection. | The proof assumes ordered valid bins. It does not establish microphone delivery or speech. |
| Playback or export with sound requires declared audio and a choice that allows it | Session.lean emits the same `includeAudio` rule for Swift and Rust. [Export.ts](../tests/Export.ts) checks the rendered tracks and the conditional frame export. [Listening.swift](../tests/Listening.swift) checks player mute and the private review request. | A standalone movie uses its own track list. A request for the original keeps the original intact. |
| A gap spares the source samples before it. A review with zero source samples keeps the images. | `samplesAcrossGap` in Session.lean proves the count and existence of an uncovered sample for one step. It generates the Swift transition. [Review.ts](../tests/Review.ts) keeps twelve silent samples in one partially padded millisecond, checks reuse and rejects an altered count. | Assumes sorted gaps, source timestamps and empty edit lists supplied by AVFoundation. A decoder failure still stops publication. |
| Review controls and the export format fit the available width | [Listening.swift](../tests/Listening.swift) measures AppKit alignment rectangles in 600, 720 and 800 point windows with missing audio, notes and events. [Layout experiment](records/CheckExperiments.md#a-narrow-review-window) | Covers the local system metrics and synthetic labels. Narrower windows and alternate font settings remain unverified. |
| A timeline column includes exactly the milliseconds with positive overlap | [Session.lean](../proofs/Session.lean) proves `playedCellBounds` and `playedCellExact` and generates Swift. [Listening.swift](../tests/Listening.swift) draws the first half of a 500 ms track and checks both sides of the boundary. | Assumes positive whole milliseconds and a positive number of columns in a valid viewport. AppKit rasterization and color settings are outside the proof. |
| A credited playback step moves forward at most 250 ms in the selection with audio enabled | Session.lean proves `playbackWithinSelection` and emits Swift. Reversing the subtraction failed the proof. | AVPlayer supplies time and track availability. System output and attention are unknown. |
| A superseded seek cannot start playback or mark skipped sound. Switching back from silent preview requires a new play request before sound can start. | `SoundRequiresPlay` and `NoEarlyResume` in [Playback.tla](../proofs/Playback.tla) cover unmuting during playback or a pending seek. [Listening.swift](../tests/Listening.swift) changes the output while the picture moves and checks the player rate. | The model uses fixed sets for measured and available audio. The fixture has silent tracks and supplied meter readings. |
| Waiting for media preserves the play request. An unexpected pause or a stationary playhead offers Retry at the cursor. | `retryOnInterruption` in [Session.lean](../proofs/Session.lean) generates Swift's retry predicate. A running player must report two equal, known positions. [Listening.swift](../tests/Listening.swift) restores a waiting item and pauses a separate player. [Controlled clock inputs](records/CheckExperiments.md#waiting-for-the-movie) exercise a missing and a stationary position. | The three-second poll observes AVPlayer. The proof assumes consistent status and position readings in one uninterrupted play request. It cannot identify the cause of a stall or establish that anyone heard sound. |
| Silent preview can advance with the audio clock stopped | [Playback.swift](../native/Playback.swift) detects a stationary playing clock after three seconds and offers Retry. With audio ready it suggests checking the output. Choosing silent preview then seeks a separate video composition at the original time. The last picture stays visible until the seek succeeds. | The [fixture experiment](records/CheckExperiments.md#silent-preview-after-an-audio-stall) covers one local AVPlayer failure. If composition fails, the original player with disabled audio tracks can still wait on its clock. A seek delay alone cannot identify an audio problem. The check cannot verify physical sound output. |
| A held frame excludes new video while admitting microphone samples. Each axis has positive length and ends within 10,000 units | [Session.lean](../proofs/Session.lean) emits the sample predicate and Rust interval check. A synthetic panel exercises reverse drag, note submission and cancellation. A clip checks the rebased rectangle and crop size | Check live shortcut delivery, Korean IME composition, cursor alignment, actual compositor timing and audio continuity manually. The model assumes the capture and action guards take effect before the panel appears. |
| Save precedes acknowledgement, publication follows media completion, a stale result cannot be copied | [Recording.tla](../proofs/Recording.tla) with two host events, previous/current/file candidates and a possibly mismatched export receipt | TLC explores a finite model, separate from runtime code. Power loss and all filesystem schedules remain outside it. |
| The excerpt contains the intended picture and sound in a boundary example | [Session.ts](../tests/Session.ts) decodes a black, silent interval surrounded by bright frames and a tone, and checks the event boundary separately | A synthetic example cannot establish privacy for arbitrary media. |
| Owned source has no ordinary comments; tool-read TypeScript/JavaScript annotations are allowed | [ast-grep rules](../lint/no-comments.yml) and [Comments.ts](../tools/Comments.ts) fail `make comments` | A comment inside Python passed to a shell command as a string is not read |

Many of these guards were also broken in a temporary copy to see the check fail. The [experiments](records/CheckExperiments.md) list what was broken, what failed and what was measured. Compilers, source emitters and the match between a model and runtime calls need independent review.

`make offline` and `make sandbox` are separate experiments described in [isolation](Isolation.md). A valid signature does not demonstrate end-to-end App Sandbox behavior. The [incident experiment](Measurements.md#short-incidents) reports misses and extraneous timestamps without adding a release gate.

The [site check](../site/README.md#preview-and-test) compares files and video ranges from the built Worker. WebKit must reach the midpoint and have frame data there. Duration alone can pass even when seeking goes back to the start. A deployment checks the version on public responses. This cannot show which version an already open tab has cached.

## Checks beside someone using the Mac

- **Tests never take the keyboard.** A fixture build never shows a window, activates the app or accepts keys. [Focus.swift](../native/Focus.swift) is the only file that activates the app, and `make check-focus` refuses activation anywhere else. The real activation path has no automated check, so open a review window by hand before a release.
- **Tests never outlive their runner.** The capture fixture, site probe and Worker preview exit when their parent disconnects. [Cleanup.ts](../tests/Cleanup.ts) holds the check open, then interrupts it with SIGHUP and SIGKILL in separate runs. Any surviving child fails the check.
- **Tests wait for conditions, not for time.** A slow Mac must not change a result. Wait until the expected state appears and use a time limit only to stop a hung test. When one event has to come before another, hold the later one back.
- **Tests stay quiet.** Fixture builds hide the menu bar item and play about 80 dB below normal volume. They still open the audio device, because playback progress depends on it.

## Where generated rules meet input

A generated rule is only as good as the values passed to it. This lists every caller by input source.

| Input | Rules used | Boundary and malformed cases |
|---|---|---|
| Times, ranges and crops typed in the CLI | `valid_window`, `in_interval`, `neighborhood`, `page`, `contexts` | Unit tests in review.rs and evidence.rs cover empty, reversed and overlong ranges, malformed times, overflow and crops one unit outside. [Session.ts](../tests/Session.ts) covers minute pages |
| Lines from the capture helper | `rewind_note`, `valid_window`, `allows_commands` | Unit tests in activity.rs cover a frame one millisecond too old, times out of order, boxes outside the image and text over 4096 bytes. Session.ts confirms that a display recording drops a claim of command access |
| Event log rows | `note_visible`, `note_scan`, `explicit_note`, `project_time`, `offset`, `keep_event_field`, `advance`, `slot_index` | Unit tests cover a host row named annotation, notes cut short and requests with missing, malformed or different revisions. `confirmationOrigin` and `uniqueStart` in Session.lean cover the request transition orders; the remaining unit cases keep parsing, status mapping and unlinked counts. |
| Manifest and movie size | `nonempty`, `complete`, `include_audio`, `near_peak` | Unit tests in archive.rs cover zero duration and a size off by one byte. [Export.ts](../tests/Export.ts) covers missing or false microphone fields |
| Region text and display size | `fits` | [Fixture.swift](../tests/Fixture.swift) covers one point outside each edge, fractions, overflow and missing fields |
| Pointer location and window owner | `pointerArea` | Fixture.swift covers another app in front, another owner on top and a display without an owner lookup |
| Menu and player state | `menuPhase`, `canReview`, `needsReview`, `playbackStep`, `includeAudio`, `rewindNote`, `noteVisible` | MenuFlow.swift and [Listening.swift](../tests/Listening.swift) use synthetic sessions |
| Live capture | `elapsed`, `tracksReady`, `admitSample`, `foldSample`, `badgeSafe`, `rewindNote` | The fixture feeds synthetic samples. No check makes a microphone fail to arrive, supplies a wrong menu PID to `badgeSafe` or takes a real frame just outside the five-second history |

## Physical checks

Use disposable documents and synthetic text. Only record a real person with explicit permission.

- Start, cancel, deny and retry for each scope. Reopen a window, move across displays, change scale and check first and last frames for unintended content.
- Check the shortcut in another foreground app. Verify real pointer delivery, secure-input suppression, a quiet microphone and a revoked permission. Repeat after updating the same installation.
- In a long session, compare a spoken cue near each end against the picture and event timestamps. Record time to find both cues, missing evidence and resource usage.
- Exercise an interruption and a full disk. A previous valid recording should remain accessible without being handed off as the new result.

Actual Developer ID signing, notarization and permissions after an upgrade remain unverified. So does consent for a live screen or microphone after changing the installed version.
