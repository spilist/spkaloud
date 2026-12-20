# Design a command around the work someone can finish

Decision record · The design below defines the target contract. [Usage](../README.md) and [verification](Verification.md) cover the shipped surface and measured evidence.

A developer says “I expected the editor to open on this slide.” They need to keep working. A reviewer needs to see the action, hear the expectation, identify the outcome and try it again after a change. The recording is already a durable answer to “what happened?” Saving a second copy, transcribing, annotating and uploading it can each lose evidence or add a decision before anyone has looked.

## Start by deleting a step

| Decision point | Default | What justifies extra work |
|---|---|---|
| What may enter the recording? | Choose the narrowest useful capture target once | A workflow that opens new windows may need the application scope. Never widen a cancelled window selection. |
| When should I mark a mistake? | Keep talking and working | Use an existing click, host event or visible transition to find it later. No separate bookmark gesture. |
| How do I get a local reviewer started? | Stop, then copy a request for the completed original | Select a range when the recipient should see less or needs a smaller file. |
| How much should the agent read? | Start with metadata, then inspect the relevant moment | Listen longer if a sentence crosses the boundary. Stay inside the authorized input. |
| How do I know the fix worked? | Replay the same intent and inspect the resulting state | When actions cannot be aligned, identify them manually or report uncertainty. |

The common path after Stop has one deliberate action, no destination picker, no second encode and no network dependency. Copy places text on the local clipboard. Pasting it into a particular client is the user's decision. A remote reviewer may need an actual file. A local path conveys neither file access nor permission to search sibling folders.

## Derive the interface from the next decision

The menu owns native selection and presentation. The shell and agents use the same Rust operations. A host may add context through an event. None needs a second archive reader, clock, ranking policy or media exporter.

| Question | Operation | What the caller can rely on |
|---|---|---|
| Which work is active? | start, status, event, stop | Bind a specific ready ID. A later attempt cannot inherit a stale stop. |
| Is this usable? | inspect | Duration, available evidence and warnings. Distinguish absent, empty and damaged inputs. |
| Where should I look? | overview, moments | A cheap sample and ranked candidates. Neither can prove absence. |
| What happened here? | around, frame, audio, events | Bounded observations. An argument list lets an agent defer file creation. |
| What should leave this machine? | Explicit user handoff, optionally clip, video, silent or audio | Each output has a distinct set of tracks. A narrower artifact gets a new destination. |
| Is the behavior different? | compare | Align corresponding actions, even at different times. A human or model still judges the outcome. |

A command earns its place by changing a decision, an authority boundary or a material cost. For example, asking for one frame should not require decoding the entire movie for a contact sheet. Conversely a menu export and a terminal export of that frame should agree without a parity suite for two implementations. Keep orchestration in the caller. Add an operation only when multiple callers would otherwise reconstruct the same domain fact.

## One example from start to verification

Use the [synthetic recording](sample) from the repository root. Run the first block in a shell with spka on PATH. The second block creates a new local directory.

```sh
export SPKA_HOME="$PWD/docs/sample"
source_id=2026-12-17-06-04-46-633
spka inspect "$source_id"
spka moments "$source_id"
spka around "$source_id" 0:01.958
```

The visible slide changes from 18 to 1 between 1.958 and 2.000 seconds. Host event receipt times and the pixels answer different questions. The short window misses the end of the spoken question. If the whole recording is authorized, listen through the end. If only the window is authorized, state what is missing.

```sh
work=$(mktemp -d)
spka clip "$source_id" 1000 3000 "$work/cut"
spka events "$work/cut"
spka frame "$work/cut" 1000 "$work/after.png"
```

The cut is a first-class review input. An explicit folder includes its event log when available. An explicit movie stands alone. A clip never needs a reverse lookup into the source. To verify a fix, run the same action again and pass the two pinned inputs and their corresponding action times to `spka compare`. A changed pixel count alone cannot establish that slide 18 opened.

## Identity, time and failure are the contract

- Resolve a moving reference once. Carry the concrete ID or canonical path across asynchronous work. A previous successful session is still useful through explicit selection. It must never impersonate a failed new attempt.
- Separate eligibility from delivery. Publish completed media before the manifest. Revalidate the bound original on copy. For an excerpt, bind the reviewed input revision, recheck it after encoding and require the same revision, resolved ID and destination on the receipt. Cancellation and failures leave the clipboard alone.
- Use integer milliseconds and half-open intervals. Cutting [1000,3000) then [500,1500) selects source events in [1500,2500). An event at 1800 becomes 300. An event at 2500 is excluded. This law applies to event time. Encoded frames can move to a different cadence.
- Keep evidence loss visible. A missing microphone track cannot substantiate silence. An empty log cannot establish that the pointer never moved. Never fill a gap with events from the parent or another session.
- A host that loses an acknowledgement must tolerate uncertainty. Persist before acknowledging. Do not resend blindly. Host failure must not stop capture.

## Decide where to spend complexity

Use a single legible whole-frame recording. A moving high-resolution patch can miss a tooltip away from the pointer and complicates review. Test small text during motion before spending more bytes. Keep the original intact. Omit a built-in masking editor. A fixed rectangle cannot guarantee that a moving secret, spoken name or event payload is hidden. Scope and sharing remain user choices. Keep transcription, application-specific interpretation and upload policy outside the recorder.

Prove pure interval and selection rules in Lean and consume their generated implementations. Explore publication, refresh and stale selection orderings in TLA+. Check the actual file, pasteboard, picker and media boundaries with synthetic inputs. A model cannot detect a miswired button or a codec dropping the last picture. See [ownership](Architecture.md) and [limits](Verification.md).

## Apply this to a different product

For a presentation tool, start with one audience question. The presenter has already changed slides, received the question and answered aloud. Ask which additional clicks actually create information. Preserve the run ID, displayed slide identity, question text and answer interval when available. The presenter should be able to revisit that answer without another synchronization ceremony, transcription job or export dialog.

A host can attach opaque slide IDs to a ready recording. A host clock and a recording clock can differ. Preserve uncertainty when pairing them. If the phone recorded separately, keep the original and allow a manual anchor. Never pretend that server receipt time is sample time. The presentation tool owns questions, permissions and publication. The recorder remains useful without knowing what a slide is.

Before adding a command, write down the smallest replayable example, the authority it needs, the existing output it consumes, the next operation that consumes its result and the step it deletes. Then try a failed run after a successful one. Measure time to a correct answer, mandatory choices, additional copies, missed context and accidental scope expansion. A shorter help screen alone is weak evidence.

## Evidence from the local 0.1.0 build

The synthetic menu test stops a session, copies the original path to a private pasteboard, clears it, saves an excerpt and verifies that only the excerpt path was copied. The fixture exercises a separate restart and a denied start. With the example above, cutting the result again at [500,1500) yielded the same event file byte for byte as cutting [1500,2500) directly. The two events moved from 1958 and 2121 ms to 458 and 621 ms. No equality of encoded pictures or waveforms is implied.

[Session.lean](../proofs/Session.lean) proves the nested event law. [Recording.tla](../proofs/Recording.tla) admits both immediate original handoff and an explicit export. Allowing any nonempty candidate for the original produced a counterexample. The model abstracts identity and completion. The [menu fixture](../tests/MenuFlow.swift) exercises the actual CLI and pasteboard binding. Neither measures the reviewer's comprehension. A live usability trial should ask whether an independent reviewer finds the right action, hears the whole question and confirms the changed outcome in a second recording.
