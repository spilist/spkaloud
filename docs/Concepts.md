# From a spoken report to a checked fix

How does a spoken remark become a checked fix? Read each arrow as a sentence, such as “Selection limits the view of Session”. The rules behind the arrows are [listed below](#what-happens-automatically). Steps follow [the goal](Goal.md). [What each concept needs](#what-each-concept-needs) is a separate map. Comparison uses two recordings and does not require sharing.

```mermaid
flowchart TD
  Selection -->|limits the view of| Session
  Consent -->|decides the sources of| Session
  Session -->|holds a frame for| Note
  Session -->|gives times to| Timeline
  Note -->|adds a moment to| Timeline
  Session -->|leaves its original in| Archive
  Timeline -->|points to moments in| Review
  Archive -->|supplies the recording for| Review
  Review -->|sets the range of| Excerpt
  Review -->|can pass the original to| Handoff
  Excerpt -->|supplies the file for| Handoff
  Archive -->|supplies both recordings for| Comparison
```

| Concept and owner | Step | Purpose | State | Actions | How it works |
|---|---|---|---|---|---|
| [Selection](../native/Route.swift) | Start | Limit what appears in the recording | Target and filter or crop | app → pick one app<br>window → pick one window<br>display → pick one display<br>region → drag a rectangle → look up displays and validate the crop | Stop at the first failed step. Cancelling a drag skips display lookup. |
| [Consent](../native/InteractionSettings.swift) | Start | Record only the sources a person allowed | Microphone choice, interaction choice and macOS permissions | turn a source on or off<br>allow or skip<br>confirm a new area or microphone | Skip interactions and recording still works. A blocked microphone stops the start unless the person chooses screen only. |
| [Session](../src/session.rs) | Start<br>Work | Capture one attempt | ID, clock, requested tracks and writer | start<br>record<br>stop | Stopping ends capture. Missing requested tracks prevent completion. |
| [Note](../native/Annotation.swift) | Work<br>Review | Point to what looked wrong while it is fresh | Held frame, chosen moment, rectangle, optional text and save result | open<br>look back up to 5 seconds<br>draw<br>save or cancel | Save a note and later open that moment in review. A cancelled note adds nothing. |
| [Timeline](../src/evidence.rs) | Work<br>Review | Find the moment behind a remark | Notes, changes, measured sound, recording gaps, interactions and host events | align<br>rank moments | An explicit note survives ranking even during a still scene. |
| [Archive](../src/archive.rs) | Review<br>Share<br>Verify | Keep the original available | Local movie, manifest and completion status | publish<br>validate<br>resolve<br>recover to a new file | A failed attempt cannot replace the latest complete recording. |
| [Review](../native/RangePicker.swift) | Review | Recover context around a moment | Selected input revision, position, interval and sound already played | inspect<br>seek<br>listen<br>resume | Open a note and replay the lead-in. Missing sound is a gap in the evidence. |
| [Excerpt](../src/review.rs) | Share | Share only the chosen interval | Source revision, bounds, chosen tracks, output and receipt | stage<br>check<br>publish | If the input changes during export, withhold the result and keep the original separate. |
| [Handoff](../native/Menu.swift) | Share | Direct a reviewer to chosen evidence | Selected path and review request | choose<br>copy request | The user gives the request and access to the intended reviewer. Copying alone grants no access. |
| [Comparison](../src/comparison.rs) | Verify | Check a fix against the reported behavior | Two inputs and aligned moments | match events or specify times<br>compare frames at the moment and just after | Repeat the action after a change. A person checks both observations and can leave the result inconclusive. |

## What happens automatically

Each arrow in the first map stands for one rule between two concepts. It either runs automatically or waits for a person.

| From | To | Rule | Who acts | Why |
|---|---|---|---|---|
| Selection | Session | Accepted scope constrains capture | Automatic | The scope never widens after the choice. |
| Consent | Session | Allowed sources limit capture | Automatic | An allowed source needs no prompt each time. A menu start asks before the first area recording and after new microphone access. |
| Session | Note | Live recording permits a note | Person | Only the person knows what looked wrong. |
| Session | Timeline | Clock dates events | Automatic | Nobody should line up times by hand. |
| Note | Timeline | Saved note joins events | Automatic | The menu shows a checkmark only after the note is on disk. |
| Session | Archive | Valid completion publishes original | Automatic | Stop is the only step. A failed attempt publishes nothing. |
| Timeline | Review | Note or event sets playback position | Person | The reviewer picks which moment to open. |
| Archive | Review | Chosen recording pins input | Person | The person opens a recording. A later change to it is then refused on save. |
| Review | Excerpt | Selected range bounds export | Person | The person decides how much to share. |
| Review | Handoff | Explicit original choice | Person | The original can show more than a reviewer needs. |
| Excerpt | Handoff | Matching receipt permits copy | Person | One button saves and copies the request. A separate button only saves, so joining them removes no choice. |
| Archive | Comparison | Pair before and after inputs | Person | Only the person knows which two recordings show the same action. |

## Names that are easy to confuse

| Names | Decision | Meaning |
|---|---|---|
| Note, annotation, annotate | One concept | People see Note. Commands and saved files keep `annotate` and `annotation` because hosts and existing recordings use them. `native/Mark.swift` draws the app icon and is unrelated. |
| Looking back in a note, five-second rewind in review | Two actions | The first picks an earlier frame to mark. The second replays the lead-in. They share one five-second rule, so the rewind reaches as far back as a note can. |
| Interactions, host events, events | Two sources in one log | The recorder observes interactions with permission. Another app sends host events. Events means the log that holds both, plus notes. Its export format is therefore named Events, not Interactions. |
| Recording interactions, exporting events | Two choices | Turning interactions off does not empty the log. A note or host event can still be in it, so an export with events is chosen separately. |
| Scope, microphone, interactions | Two concepts | Selection says where to record. Consent says which sources to include. Each source has its own choice, and macOS keeps the actual permission. |
| Recording gap, quiet moment | Two states | A gap means the sound is missing. A quiet moment was measured and is part of the evidence. |
| Last review position | Part of Review | Reopening the last reviewed recording restores its place. Reviewing another recording replaces it. Quitting forgets it. |

## What each concept needs

An arrow points from a concept to one it cannot do without in this product. The rounded box needs nothing else. Thick outlines mark the smallest useful set. Daniel Jackson describes this kind of concept dependence diagram in *The Essence of Software*.

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 20, "rankSpacing": 32, "padding": 8}, "themeVariables": {"fontSize": "24px"}}}%%
flowchart LR
  Selection[Selection]
  Consent[Consent]
  Session([Session<br>needs nothing]):::smallest
  Note[Note]
  Timeline[Timeline]
  Archive[Archive]:::smallest
  Review[Review]
  Excerpt[Excerpt]
  Handoff[Handoff]
  Comparison[Comparison]
  Selection ---> Session
  Consent ---> Session
  Note ---> Session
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
| Consent | Session | Permission decides what a recording may contain. |
| Session | Nothing | It makes sense without any other concept here. |
| Note | Session | A note holds a frame from a running recording. |
| Timeline | Session | Notes and events take their times from the recording clock. |
| Archive | Session | An original has to be recorded before it can be kept. |
| Review | Archive | Replaying a moment needs a recording that was kept. |
| Excerpt | Archive | A cut needs an original to cut from. The bounds can also be typed without opening the player. |
| Handoff | Archive | The request names a saved file. It can name the original, so an excerpt is optional. |
| Comparison | Archive | Before and after are two saved recordings. Their times can be given by hand. |

The first map shows what happens together: when one concept acts, another responds. This one shows what could be left out: remove a concept and everything pointing to it loses its purpose. So Selection acts before Session in the first map but needs Session here, and Review passes a range to Excerpt although Excerpt works without it.

The arrows, reasons and choice of useful set are human judgments about this product. Lean checks only that both maps name listed concepts, that no needs form a cycle and that the smallest set needs nothing outside itself. Review, Excerpt and Comparison can also open a movie recorded elsewhere. The arrows leave that case out.

[Lean source](../proofs/Route.lean) generates this page and the Swift selection sequence from the same routes. Other rows and arrows describe behavior. See [verification](Verification.md) for proof boundaries.
