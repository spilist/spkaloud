# From a spoken report to a checked fix

Follow a menu recording through local review. Arrows show when concepts work together. [What each concept needs](#what-each-concept-needs) is a separate map. Comparison uses two recordings and does not require sharing.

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
| [Timeline](../src/evidence.rs) | Find the moment behind a remark | Timed notes, changes, measured sound, recording gaps and optional events | mark<br>align<br>rank moments | An explicit note survives ranking even during a still scene. |
| [Archive](../src/archive.rs) | Keep the original available | Local movie, manifest and completion status | publish<br>validate<br>resolve<br>recover to a new file | A failed attempt cannot replace the latest complete recording. |
| [Review](../native/RangePicker.swift) | Recover context around a moment | Selected input revision, position, interval and sound already played | inspect<br>seek<br>listen<br>resume | Open a note and replay the lead-in. Missing sound is a gap in the evidence. |
| [Excerpt](../src/review.rs) | Share only the chosen interval | Source revision, bounds, chosen tracks, output and receipt | stage<br>check<br>publish | If the input changes during export, withhold the result and keep the original separate. |
| [Handoff](../native/Menu.swift) | Direct a reviewer to chosen evidence | Selected path and review request | choose<br>copy request | The user gives the request and access to the intended reviewer. Copying alone grants no access. |
| [Comparison](../src/comparison.rs) | Check a fix against the reported behavior | Two inputs and aligned moments | match events or specify times<br>compare frames at the moment and just after | Repeat the action after a change. A person checks both observations and can leave the result inconclusive. |

## What each concept needs

An arrow points from a concept to one it cannot do without in this product. The rounded box needs nothing else. Thick outlines mark the smallest useful set. Daniel Jackson describes this kind of concept dependence diagram in *The Essence of Software*.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 32, "padding": 8}, "themeVariables": {"fontSize": "24px"}}}%%
flowchart LR
  Selection[Selection]
  Session([Session<br>needs nothing]):::smallest
  Timeline[Timeline]
  Archive[Archive]:::smallest
  Review[Review]
  Excerpt[Excerpt]
  Handoff[Handoff]
  Comparison[Comparison]
  Selection ---> Session
  Timeline ---> Session
  Archive --> Session
  Review --> Archive
  Excerpt --> Archive
  Handoff --> Archive
  Comparison --> Archive
  classDef smallest stroke-width:4px
```

Session and Archive make the smallest useful set. Someone can record a problem once and open the original in a movie player.

| Concept | Needs | Why |
|---|---|---|
| Selection | Session | A scope limits a recording. A recorder with one fixed scope would still work. |
| Session | Nothing | It makes sense without any other concept here. |
| Timeline | Session | Notes and events take their times from the recording clock. |
| Archive | Session | An original has to be recorded before it can be kept. |
| Review | Archive | Replaying a moment needs a recording that was kept. |
| Excerpt | Archive | A cut needs an original to cut from. The bounds can also be typed without opening the player. |
| Handoff | Archive | The request names a saved file. It can name the original, so an excerpt is optional. |
| Comparison | Archive | Before and after are two saved recordings. Their times can be given by hand. |

The first map shows what happens together: when one concept acts, another responds. This one shows what could be left out: remove a concept and everything pointing to it loses its purpose. So Selection acts before Session in the first map but needs Session here, and Review passes a range to Excerpt although Excerpt works without it.

The arrows, reasons and choice of useful set are human judgments about this product. Lean checks only that both maps name listed concepts, that no needs form a cycle and that the smallest set needs nothing outside itself. Review, Excerpt and Comparison can also open a movie recorded elsewhere. The arrows leave that case out.

[Lean source](../proofs/Route.lean) generates this page and the Swift selection sequence from the same routes. Other rows and arrows describe behavior. See [verification](Verification.md) for proof boundaries.
