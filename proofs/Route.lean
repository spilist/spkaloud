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

structure Concept where
  name : String
  purpose : String
  state : String
  actions : List String
  principle : String
  owner : String

def scope : Concept :=
  ⟨"Selection", "Limit what appears in the recording", "Target and filter or crop",
   selectionSteps, "Stop at the first failed step. Cancelling a drag skips display lookup.",
   "native/Route.swift"⟩

def session : Concept :=
  ⟨"Session", "Capture one attempt", "ID, clock, requested tracks and writer",
   ["start", "record", "stop"], "Stopping ends capture. Missing requested tracks prevent completion.",
   "src/session.rs"⟩

def timeline : Concept :=
  ⟨"Timeline", "Find the moment behind a remark", "Timed notes, changes and optional events",
   ["mark", "align", "rank moments"], "An explicit note survives ranking even during a still scene.",
   "src/evidence.rs"⟩

def archive : Concept :=
  ⟨"Archive", "Keep the original available", "Local movie, manifest and completion status",
   ["publish", "validate", "resolve"], "A failed attempt cannot replace the latest complete recording.",
   "src/archive.rs"⟩

def review : Concept :=
  ⟨"Review", "Recover context around a moment", "Selected input revision, position and interval",
   ["inspect", "seek", "listen"], "Open a note and replay the lead-in. Missing sound is a gap in the evidence.",
   "native/RangePicker.swift"⟩

def excerpt : Concept :=
  ⟨"Excerpt", "Share only the chosen interval", "Source revision, bounds, output and receipt",
   ["stage", "check", "publish"], "If the input changes during export, withhold the result and keep the original separate.",
   "src/review.rs"⟩

def handoff : Concept :=
  ⟨"Handoff", "Direct a reviewer to chosen evidence", "Selected path and review request",
   ["choose", "copy request"], "The user gives the request and access to the intended reviewer. Copying alone grants no access.",
   "native/Menu.swift"⟩

def comparison : Concept :=
  ⟨"Comparison", "Check a fix against the reported behavior", "Two inputs and aligned moments",
   ["match events or specify times", "compare frames"], "Repeat the action after a change. A person checks both observations and can leave the result inconclusive.",
   "src/comparison.rs"⟩

def concepts := [scope, session, timeline, archive, review, excerpt, handoff, comparison]

def synchronizations : List (Concept × String × Concept) :=
  [(scope, "accepted scope constrains capture", session),
   (session, "clock dates notes and events", timeline),
   (session, "valid completion publishes original", archive),
   (timeline, "note sets playback position", review),
   (archive, "chosen recording pins input", review),
   (review, "selected range bounds export", excerpt),
   (review, "explicit original choice", handoff),
   (excerpt, "matching receipt permits copy", handoff),
   (archive, "pair before and after inputs", comparison)]

def printMap : IO Unit := do
  IO.println "# From a spoken report to a checked fix\n"
  IO.println "Follow a menu recording through local review. Arrows show when concepts work together. Comparison uses two recordings and does not require sharing.\n"
  IO.println "```mermaid\nflowchart TD"
  for (source, rule, dest) in synchronizations do
    IO.println s!"  {source.name} -->|{rule}| {dest.name}"
  IO.println "```\n"
  IO.println "| Concept and owner | Purpose | State | Actions | How it works |"
  IO.println "|---|---|---|---|---|"
  for c in concepts do
    IO.println s!"| [{c.name}](../{c.owner}) | {c.purpose} | {c.state} | {String.intercalate "<br>" c.actions} | {c.principle} |"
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
