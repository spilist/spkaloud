# From a spoken report to a checked fix

Follow a menu recording through local review. Arrows show when concepts work together. Comparison uses two recordings and does not require sharing.

```mermaid
flowchart TD
  Selection -->|accepted scope constrains capture| Session
  Session -->|clock dates notes and events| Timeline
  Session -->|valid completion publishes original| Archive
  Timeline -->|note sets playback position| Review
  Archive -->|chosen recording pins input| Review
  Review -->|selected range bounds export| Excerpt
  Review -->|explicit original choice| Handoff
  Excerpt -->|matching receipt permits copy| Handoff
  Archive -->|pair before and after inputs| Comparison
```

| Concept and owner | Purpose | State | Actions | How it works |
|---|---|---|---|---|
| [Selection](../native/Route.swift) | Limit what appears in the recording | Target and filter or crop | app → pick one app<br>window → pick one window<br>display → pick one display<br>region → drag a rectangle → look up displays and validate the crop | Stop at the first failed step. Cancelling a drag skips display lookup. |
| [Session](../src/session.rs) | Capture one attempt | ID, clock, requested tracks and writer | start<br>record<br>stop | Stopping ends capture. Missing requested tracks prevent completion. |
| [Timeline](../src/evidence.rs) | Find the moment behind a remark | Timed notes, changes and optional events | mark<br>align<br>rank moments | An explicit note survives ranking even during a still scene. |
| [Archive](../src/archive.rs) | Keep the original available | Local movie, manifest and completion status | publish<br>validate<br>resolve | A failed attempt cannot replace the latest complete recording. |
| [Review](../native/RangePicker.swift) | Recover context around a moment | Selected input revision, position and interval | inspect<br>seek<br>listen | Open a note and replay the lead-in. Missing sound is a gap in the evidence. |
| [Excerpt](../src/review.rs) | Share only the chosen interval | Source revision, bounds, output and receipt | stage<br>check<br>publish | If the input changes during export, withhold the result and keep the original separate. |
| [Handoff](../native/Menu.swift) | Direct a reviewer to chosen evidence | Selected path and review request | choose<br>copy request | The user gives the request and access to the intended reviewer. Copying alone grants no access. |
| [Comparison](../src/comparison.rs) | Check a fix against the reported behavior | Two inputs and aligned moments | match events or specify times<br>compare frames | Repeat the action after a change. A person checks both observations and can leave the result inconclusive. |

[Lean source](../proofs/Route.lean) generates this page and the Swift selection sequence from the same routes. Other rows and arrows describe behavior. See [verification](Verification.md) for proof boundaries.
