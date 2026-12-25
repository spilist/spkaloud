Use six design questions to remove work while preserving the result a reviewer can replay.
Start with a repeated cost, choose the smallest change that could remove it, and try to break the guarantee before shipping.

## A one-minute design review

Name one result a person can verify and one wrong outcome that would still look successful.
Trace a single request from the original recording through preview, correction, retry and final evidence.
Pick the question that addresses the largest repeated cost on that path.

1. **Tolerance.** Which part may be approximate, by how much, and in which direction?
2. **Sufficient state.** What is the smallest state that determines the next action?
3. **Selective work.** What can wait, happen once per batch, or run only when its inputs change?
4. **Multiple resolutions.** What cheap observation decides where to look closely?
5. **Separation.** What can proceed independently, and where must both sides agree?
6. **Safe omission.** What evidence proves that skipping work preserves the required outcome?

A useful answer often combines two questions. Keep the cheapest observation that resolves the uncertainty, and put the review in the change or the [experiment record](<records/CheckExperiments.md>).

## 1. Tolerance and error budgets

A shortlist of moments can be approximate; the copied evidence must match the selected input.

- Bloom filters, Count-Min sketches and HyperLogLog answer membership and frequency questions approximately. Use them to rank candidates or delay a count, then confirm before an action.
- Locality-sensitive hashing groups similar inputs for retrieval. Confirm the chosen recording and interval before sharing them.
- Set the allowed error, fallback and audit sample before choosing an approximation. Measure false positives and false negatives separately.

In spkaloud, `moments` offers candidates from sampled changes and sound, but it cannot prove absence. A quiet window, a missing meter and a damaged log remain distinct outcomes.

## 2. Sufficient state and history

Two histories with the same summary can require different next actions. Keep the distinction where it is first lost.

- A sufficient statistic preserves what the next decision needs. Prefix sums, Welford's algorithm and an exponentially weighted moving average compress history; a materialized view or checkpoint lets a later reader reuse it.
- `inputRevision` binds a preview to the observed files, an export receipt binds the selected tracks and interval to the result, and a note outcome distinguishes saved, cancelled, failed and interrupted.
- Keep the original recoverable. Test a correction to an old input, a change of owner and a restart between reading and writing.

Metadata revision is sufficient to detect ordinary replacement without reading every byte. It does not authenticate content or lock files; state that boundary beside the command.

## 3. Selective, deferred and incremental work

Name the input that makes an expensive result stale, and charge maintenance to the workload it accelerates.

- Lazy evaluation, batching and incremental computation avoid work before it is needed. Memoization keys include the executable, recording home, input revision and relevant options.
- Tombstones preserve a deletion against older copies. Copy-on-write and structural sharing reuse unchanged pages or media.
- Measure cold starts, writes, retained bytes and worst pauses as well as typical reads.

Preview one minute before rendering all pages. Reuse a verified page only when the folder binding and inputs match. Batch review scans the event log once, while a single frame avoids decoding the whole movie.

## 4. Multiple resolutions and candidate selection

Load a cheap summary first and full evidence only where a reviewer looks closely.

- A partial index, skip list, jump pointer, quadtree or bounding volume hierarchy narrows candidates before expensive reads. Levels of detail choose a representation for the current view; a cascade sends ambiguous cases to a closer check.
- Keep the rejection rule visible: an item just outside a window, a sparse result and a candidate whose permission changes after selection must still fail correctly.

Use `overview` and `moments` for triage, then crop and inspect the exact frame and original audio. The aligned action in `compare` identifies a time; a person still judges whether the fix worked.

## 5. Separation, concurrency and recovery

Prepare work beside the version people are reading, validate it, switch atomically and keep the old version until its readers finish.

- Double buffering separates production from consumption. Backpressure bounds queues. Optimistic and multiversion concurrency control keep readers on one version while writers proceed; a fencing token or idempotency key rejects a superseded owner or retry.
- Break the connection after commit. Recover the receipt or reconcile the effect before retrying when the receiver cannot deduplicate.

Exports stage in a private sibling directory and publish only after checks finish. Recording keeps one foreground owner; a closing session never promotes incomplete media. A host hears “saved” only after syncing.

## 6. Safe omission and reusable evidence

Write down when the old and cheaper paths must produce the same observable result, including who may act, which version is current and how many external effects occur.

- An invariant holds in every reachable state. Observational equivalence compares what a consumer observes through the agreed interface. Refinement relates an implementation to a specification checked by Lean or TLA+.
- Differential testing, shadow execution and mutation testing check assumptions outside the model. Reuse evidence only while its dependencies match; recheck authority and intent at the effect boundary.

[Verification](Verification.md) owns the proved claims and their boundaries. Retire a test only when the replacement catches the same fault; change one guard deliberately before trusting it.

## Worked example — saving a comparison

- **Result.** A reviewer opens one local report with the before and after frames aligned to the same action.
- **Wrong outcome.** The report saves frames from a recording replaced after the preview, or mixes two actions with the same name.
- **Baseline.** Extracting both evidence folders twice wastes decoding and can combine different revisions.
- **Change.** Keep both input revisions in the preview, recheck them before staging and while saving, and bind the output directory to the source revisions.
- **Guarantee.** Both inputs must still match their observed revisions; a changed input refuses the save and leaves no report. The model assumes changed files advance the revision.
- **Experiment.** Replace each input between preview and save, change a log while rendering the other side, and inspect the resulting frames and refusal message.

## Copy into a design note

- **Result** — Who can verify what, and what wrong result could look successful?
- **Baseline** — For the same completed result, count extra instructions, elapsed time, machine work, repeated checks or publications, handwritten code, false alarms and misses.
- **Change** — Which assumption can we relax, what existing mechanism can we reuse, and what work disappears?
- **Guarantee** — Which inputs, versions, authority and external effects must agree? What invalidates reuse?
- **Experiment** — Compare both paths on the same workload, including cold starts, typical and tail latency, writes, interruptions and recovery.
- **Exit** — What evidence permits deleting the old path? What discrepancy stops rollout, who responds, and how do we recover?

Adapted from [Agent Company’s Design Meta-Patterns](https://github.com/spilist/agent-company/blob/main/docs/Design%20Meta-Patterns.md) for spkaloud.
