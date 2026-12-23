inductive Target where
  | app | window | display | region
  deriving DecidableEq

inductive Action where
  | pickApp | pickWindow | pickDisplay | drag | access
  deriving DecidableEq

def route : Target → List Action
  | .app => [.pickApp]
  | .window => [.pickWindow]
  | .display => [.pickDisplay]
  | .region => [.drag, .access]

def trace (ok : Action → Bool) : List Action → List Action
  | [] => []
  | a :: rest => a :: (if ok a then trace ok rest else [])

theorem first (t : Target) (ok : Action → Bool) :
    (trace ok (route t)).head? = some (match t with
      | .app => .pickApp | .window => .pickWindow
      | .display => .pickDisplay | .region => .drag) := by
  cases t <;> rfl

theorem region (ok : Action → Bool) :
    trace ok (route .region) = if ok .drag then [.drag, .access] else [.drag] := by
  simp [trace, route]
  split <;> simp_all

def swift : Action → String
  | .pickApp => "return Selection(filter:try await pick(.singleApplication))"
  | .pickWindow => "return Selection(filter:try await pick(.singleWindow))"
  | .pickDisplay => "return Selection(filter:try await pick(.singleDisplay))"
  | .drag => "let area = try await drag()"
  | .access => "return try Selection.cropped(area, in:await lookup())"

def targets : List (String × Target) :=
  [("app", .app), ("window", .window), ("display", .display), ("region", .region)]

def describe : Action → String
  | .pickApp => "pick one app"
  | .pickWindow => "pick one window"
  | .pickDisplay => "pick one display"
  | .drag => "drag a rectangle"
  | .access => "look up displays and validate the crop"

def selectionSteps := targets.map fun (name, t) =>
  name ++ " → " ++ String.intercalate " → " ((route t).map describe)

inductive Step where
  | Start | Work | Review | Share | Verify
  deriving DecidableEq, Repr

def stepName : Step → String
  | .Start => "Start" | .Work => "Work" | .Review => "Review" | .Share => "Share" | .Verify => "Verify"

structure Concept where
  name : String
  steps : List Step
  purpose : String
  state : String
  actions : List String
  principle : String
  owner : String

def scope : Concept :=
  ⟨"Selection", [.Start], "Limit what appears in the recording", "Target and filter or crop",
   selectionSteps, "Stop at the first failed step. Cancelling a drag skips display lookup.",
   "native/Route.swift"⟩

def consent : Concept :=
  ⟨"Consent", [.Start], "Record only the sources a person allowed", "Microphone choice, interaction choice and macOS permissions",
   ["turn a source on or off", "allow or skip", "confirm a new area or microphone"],
   "Skip interactions and recording still works. A blocked microphone stops the start unless the person chooses screen only.",
   "native/InteractionSettings.swift"⟩

def session : Concept :=
  ⟨"Session", [.Start, .Work], "Capture one attempt", "ID, clock, requested tracks and writer",
   ["start", "record", "stop"], "Stopping ends capture. Missing requested tracks prevent completion.",
   "src/session.rs"⟩

def note : Concept :=
  ⟨"Note", [.Work, .Review], "Point to what looked wrong while it is fresh", "Held frame, chosen moment, rectangle, optional text and save result",
   ["open", "look back up to 5 seconds", "draw", "save or cancel"],
   "Save a note and later open that moment in review. A cancelled note adds nothing.",
   "native/Annotation.swift"⟩

def timeline : Concept :=
  ⟨"Timeline", [.Work, .Review], "Find the moment behind a remark", "Notes, changes, measured sound, recording gaps, interactions and host events",
   ["align", "rank moments"], "An explicit note survives ranking even during a still scene.",
   "src/evidence.rs"⟩

def archive : Concept :=
  ⟨"Archive", [.Review, .Share, .Verify], "Keep the original available", "Local movie, manifest and completion status",
   ["publish", "validate", "resolve", "recover to a new file"], "A failed attempt cannot replace the latest complete recording.",
   "src/archive.rs"⟩

def review : Concept :=
  ⟨"Review", [.Review], "Recover context around a moment", "Selected input revision, position, interval and sound already played",
   ["inspect", "seek", "listen", "resume"], "Open a note and replay the lead-in. Missing sound is a gap in the evidence.",
   "native/RangePicker.swift"⟩

def excerpt : Concept :=
  ⟨"Excerpt", [.Share], "Share only the chosen interval", "Source revision, bounds, chosen tracks, output and receipt",
   ["stage", "check", "publish"], "If the input changes during export, withhold the result and keep the original separate.",
   "src/review.rs"⟩

def handoff : Concept :=
  ⟨"Handoff", [.Share], "Direct a reviewer to chosen evidence", "Selected path and review request",
   ["choose", "copy request"], "The user gives the request and access to the intended reviewer. Copying alone grants no access.",
   "native/Menu.swift"⟩

def comparison : Concept :=
  ⟨"Comparison", [.Verify], "Check a fix against the reported behavior", "Two inputs and aligned moments",
   ["match events or specify times", "compare frames at the moment and just after"], "Repeat the action after a change. A person checks both observations and can leave the result inconclusive.",
   "src/comparison.rs"⟩

def concepts := [scope, consent, session, note, timeline, archive, review, excerpt, handoff, comparison]

inductive Actor where
  | automatic | person

structure Sync where
  source : Concept
  verb : String
  rule : String
  target : Concept
  actor : Actor
  reason : String

def synchronizations : List Sync :=
  [⟨scope, "limits the view of", "Accepted scope constrains capture", session, .automatic, "The scope never widens after the choice."⟩,
   ⟨consent, "decides the sources of", "Allowed sources limit capture", session, .automatic, "An allowed source needs no prompt each time. A menu start asks before the first area recording and after new microphone access."⟩,
   ⟨session, "holds a frame for", "Live recording permits a note", note, .person, "Only the person knows what looked wrong."⟩,
   ⟨session, "gives times to", "Clock dates events", timeline, .automatic, "Nobody should line up times by hand."⟩,
   ⟨note, "adds a moment to", "Saved note joins events", timeline, .automatic, "The menu shows a checkmark only after the note is on disk."⟩,
   ⟨session, "leaves its original in", "Valid completion publishes original", archive, .automatic, "Stop is the only step. A failed attempt publishes nothing."⟩,
   ⟨timeline, "points to moments in", "Note or event sets playback position", review, .person, "The reviewer picks which moment to open."⟩,
   ⟨archive, "supplies the recording for", "Chosen recording pins input", review, .person, "The person opens a recording. A later change to it is then refused on save."⟩,
   ⟨review, "sets the range of", "Selected range bounds export", excerpt, .person, "The person decides how much to share."⟩,
   ⟨review, "can pass the original to", "Explicit original choice", handoff, .person, "The original can show more than a reviewer needs."⟩,
   ⟨excerpt, "supplies the file for", "Matching receipt permits copy", handoff, .person, "One button saves and copies the request. A separate button only saves, so joining them removes no choice."⟩,
   ⟨archive, "supplies both recordings for", "Pair before and after inputs", comparison, .person, "Only the person knows which two recordings show the same action."⟩]

def dependencies : List (Concept × String × Concept) :=
  [(scope, "A scope limits a recording. A recorder with one fixed scope would still work.", session),
   (consent, "Permission decides what a recording may contain.", session),
   (note, "A note holds a frame from a running recording.", session),
   (timeline, "Notes and events take their times from the recording clock.", session),
   (archive, "An original has to be recorded before it can be kept.", session),
   (review, "Replaying a moment needs a recording that was kept.", archive),
   (excerpt, "A cut needs an original to cut from. The bounds can also be typed without opening the player.", archive),
   (handoff, "The request names a saved file. It can name the original, so an excerpt is optional.", archive),
   (comparison, "Before and after are two saved recordings. Their times can be given by hand.", archive)]

def useful : Concept × String :=
  (archive, "Someone can record a problem once and open the original in a movie player.")

def member (c : Concept) (group : List Concept) := group.any (·.name == c.name)

def needs (c : Concept) :=
  (dependencies.filter (·.1.name == c.name)).map fun (_, reason, target) => (target, reason)

def supported (group : List Concept) (c : Concept) := (needs c).all (member ·.1 group)

def build : Nat → List Concept → List Concept
  | 0, built => built
  | n + 1, built => build n (concepts.filter (supported built))

def closure : Nat → List Concept → List Concept
  | 0, group => group
  | n + 1, group => closure n (concepts.filter fun c =>
      member c group || dependencies.any fun (source, _, target) =>
        member source group && target.name == c.name)

def smallest := closure concepts.length [useful.1]

def names (group : List Concept) := String.intercalate " and " (group.map (·.name))

def overlaps : List (String × String × String) :=
  [("Note, annotation, annotate", "One concept",
    "People see Note. Commands and saved files keep `annotate` and `annotation` because hosts and existing recordings use them. `native/Mark.swift` draws the app icon and is unrelated."),
   ("Looking back in a note, five-second rewind in review", "Two actions",
    "The first picks an earlier frame to mark. The second replays the lead-in. They share one five-second rule, so the rewind reaches as far back as a note can."),
   ("Interactions, host events, events", "Two sources in one log",
    "The recorder observes interactions with permission. Another app sends host events. Events means the log that holds both, plus notes. Its export format is therefore named Events, not Interactions."),
   ("Recording interactions, exporting events", "Two choices",
    "Turning interactions off does not empty the log. A note or host event can still be in it, so an export with events is chosen separately."),
   ("Scope, microphone, interactions", "Two concepts",
    "Selection says where to record. Consent says which sources to include. Each source has its own choice, and macOS keeps the actual permission."),
   ("Recording gap, quiet moment", "Two states",
    "A gap means the sound is missing. A quiet moment was measured and is part of the evidence."),
   ("Last review position", "Part of Review",
    "Reopening the last reviewed recording restores its place. Reviewing another recording replaces it. Quitting forgets it.")]

theorem listedConcepts :
    (synchronizations.all fun s => member s.source concepts && member s.target concepts) &&
    (dependencies.all fun (source, _, target) => member source concepts && member target concepts) = true := by decide

theorem noDependencyCycle : concepts.all (member · (build concepts.length [])) = true := by decide

theorem smallestStandsAlone : smallest.all (supported smallest) = true := by decide

def node (c : Concept) :=
  (if (needs c).isEmpty then s!"{c.name}([{c.name}<br>needs nothing])" else s!"{c.name}[{c.name}]") ++
    (if member c smallest then ":::smallest" else "")

def column : Nat → Concept → Nat
  | 0, _ => 0
  | n + 1, c => (dependencies.filter (·.2.2.name == c.name)).foldl
      (fun widest (source, _, _) => max widest (column n source + 1)) 0

def arrow (source target : Concept) :=
  let place := column concepts.length
  String.ofList (List.replicate (place target - place source + 1) '-') ++ ">"

def printDependencies : IO Unit := do
  IO.println "\n## What each concept needs\n"
  IO.println "An arrow points from a concept to one it cannot do without in this product. The rounded box needs nothing else. Thick outlines mark the smallest useful set. Daniel Jackson describes this kind of concept dependence diagram in *The Essence of Software*.\n"
  IO.println "```mermaid\n%%{init: {\"flowchart\": {\"nodeSpacing\": 20, \"rankSpacing\": 32, \"padding\": 8}, \"themeVariables\": {\"fontSize\": \"24px\"}}}%%\nflowchart LR"
  for c in concepts do IO.println s!"  {node c}"
  for (source, _, target) in dependencies do
    IO.println s!"  {source.name} {arrow source target} {target.name}"
  IO.println "  classDef smallest stroke-width:4px"
  IO.println "```\n"
  IO.println s!"{names smallest} make the smallest useful set. {useful.2}\n"
  IO.println "| Concept | Needs | Why |\n|---|---|---|"
  for c in concepts do
    if (needs c).isEmpty then IO.println s!"| {c.name} | Nothing | It makes sense without any other concept here. |"
    for (target, reason) in needs c do IO.println s!"| {c.name} | {target.name} | {reason} |"
  IO.println "\nThe first map shows what happens together: when one concept acts, another responds. This one shows what could be left out: remove a concept and everything pointing to it loses its purpose. So Selection acts before Session in the first map but needs Session here, and Review passes a range to Excerpt although Excerpt works without it.\n"
  IO.println "The arrows, reasons and choice of useful set are human judgments about this product. Lean checks only that both maps name listed concepts, that no needs form a cycle and that the smallest set needs nothing outside itself. Review, Excerpt and Comparison can also open a movie recorded elsewhere. The arrows leave that case out."

def printSynchronizations : IO Unit := do
  IO.println "\n## What happens automatically\n"
  IO.println "Each arrow in the first map stands for one rule between two concepts. It either runs automatically or waits for a person.\n"
  IO.println "| From | To | Rule | Who acts | Why |\n|---|---|---|---|---|"
  for s in synchronizations do
    let actor := match s.actor with | .automatic => "Automatic" | .person => "Person"
    IO.println s!"| {s.source.name} | {s.target.name} | {s.rule} | {actor} | {s.reason} |"

def printOverlaps : IO Unit := do
  IO.println "\n## Names that are easy to confuse\n"
  IO.println "| Names | Decision | Meaning |\n|---|---|---|"
  for (terms, decision, meaning) in overlaps do IO.println s!"| {terms} | {decision} | {meaning} |"

def printMap : IO Unit := do
  IO.println "# From a spoken report to a checked fix\n"
  IO.println "How does a spoken remark become a checked fix? Read each arrow as a sentence, such as “Selection limits the view of Session”. The rules behind the arrows are [listed below](#what-happens-automatically). Steps follow [the goal](Goal.md). [What each concept needs](#what-each-concept-needs) is a separate map. Comparison uses two recordings and does not require sharing.\n"
  IO.println "```mermaid\nflowchart TD"
  for s in synchronizations do
    IO.println s!"  {s.source.name} -->|{s.verb}| {s.target.name}"
  IO.println "```\n"
  IO.println "| Concept and owner | Step | Purpose | State | Actions | How it works |"
  IO.println "|---|---|---|---|---|---|"
  for c in concepts do
    IO.println s!"| [{c.name}](../{c.owner}) | {String.intercalate "<br>" (c.steps.map stepName)} | {c.purpose} | {c.state} | {String.intercalate "<br>" c.actions} | {c.principle} |"
  printSynchronizations
  printOverlaps
  printDependencies
  IO.println "\n[Lean source](../proofs/Route.lean) generates this page and the Swift selection sequence from the same routes. Other rows and arrows describe behavior. See [verification](Verification.md) for proof boundaries."

def main (args : List String) : IO Unit := do
  if args == ["map"] then return ← printMap
  IO.println "import ScreenCaptureKit\n\nextension Target {"
  IO.println "    @MainActor func resolve("
  IO.println "        pick: @MainActor (SCContentSharingPickerMode) async throws -> SCContentFilter,"
  IO.println "        drag: @MainActor () async throws -> Area,"
  IO.println "        lookup: @MainActor () async throws -> SCShareableContent"
  IO.println "    ) async throws -> Selection {\n        switch self {"
  for (name,t) in targets do
    IO.println ("        case ." ++ name ++ ":")
    for a in route t do IO.println ("            " ++ swift a)
  IO.println "        }\n    }\n}"
