def needsReview {B : Type} (both either : B → B → B) (interactive newArea newMic : B) :=
  both interactive (either newArea newMic)

def ready {B : Type} (both either : B → B → B) (negate : B → B) (video mic audio : B) :=
  both video (either (negate mic) audio)

def nonemptyMedia {N B : Type} (both : B → B → B) (positive : N → B) (duration bytes : N) :=
  both (positive duration) (positive bytes)

def complete {N B : Type} (both : B → B → B) (positive : N → B)
    (equal : N → N → B) (duration expected actual : N) :=
  both (nonemptyMedia both positive duration expected) (equal expected actual)

theorem reviewNewArea (mic : Bool) : needsReview (· && ·) (· || ·) true true mic = true := by rfl
theorem reviewNewMic (area : Bool) : needsReview (· && ·) (· || ·) true area true = true := by cases area <;> rfl
theorem directRepeat : needsReview (· && ·) (· || ·) true false false = false := by rfl
theorem unattended (area mic : Bool) : needsReview (· && ·) (· || ·) false area mic = false := by rfl

theorem requiredTracks (video mic audio : Bool) :
    ready (· && ·) (· || ·) (!·) video mic audio = true ↔
      video = true ∧ (mic = true → audio = true) := by
  cases mic <;> simp [ready]

theorem validMedia (duration expected actual : Nat) :
    complete (· && ·) (fun n => decide (0 < n)) (fun a b => decide (a = b)) duration expected actual = true ↔
      0 < duration ∧ 0 < actual ∧ expected = actual := by
  simp [complete, nonemptyMedia]
  omega

def commands {B : Type} (either : B → B → B) (isScope : String → B) :=
  either (isScope "app") (isScope "window")

theorem commandScope (scope : String) :
    commands (· || ·) (fun name => decide (scope = name)) = true ↔
      scope = "app" ∨ scope = "window" := by simp [commands]

def pointerArea {B A : Type} (choose : B → A → A → A) (either : B → B → B)
    (app window : B) (screen verified : A) :=
  choose (either app window) verified screen

theorem screenIndependent {A : Type} (screen verified : Option A) :
    pointerArea (fun b a c => if b then a else c) (· || ·) false false screen verified = screen := by rfl

theorem restrictedArea {A : Type} (screen verified : Option A) (app window : Bool)
    (restricted : app = true ∨ window = true) :
    pointerArea (fun b a c => if b then a else c) (· || ·) app window screen verified = verified := by
  cases app <;> cases window <;> simp_all [pointerArea]

def inInterval {N : Type} {B : Sort _} (both : B → B → B) (le lt : N → N → B) (ms lo hi : N) :=
  both (le lo ms) (lt ms hi)

theorem adjacentIntervals (ms lo mid hi : Nat) :
    ¬ (inInterval And (· ≤ ·) (· < ·) ms lo mid ∧ inInterval And (· ≤ ·) (· < ·) ms mid hi) := by
  unfold inInterval
  omega

def canReview {B : Type} (both : B → B → B) (idle observed same : B) :=
  both idle (both observed same)

def includeAudio {B : Type} (both : B → B → B) (negate : B → B) (declared silent : B) :=
  both declared (negate silent)

theorem audioScope (declared silent : Bool) :
    includeAudio (· && ·) (!·) declared silent = true ↔
    declared = true ∧ silent = false := by simp [includeAudio]

def crossGap {N : Type} (add sub high : N → N → N) (cursor samples lo hi : N) :=
  (high cursor hi, add samples (sub (high cursor lo) cursor))

theorem samplesAcrossGap (cursor samples lo hi stop : Nat)
    (valid : lo ≤ hi) (inside : hi ≤ stop) (before : cursor ≤ stop) :
    let (next, count) := crossGap (· + ·) (· - ·) max cursor samples lo hi
    next ≤ stop ∧
    count + (stop - next) + (hi - max cursor lo) = samples + (stop - cursor) ∧
    (count + (stop - next) > samples ↔
      ∃ frame, cursor ≤ frame ∧ frame < stop ∧ ¬ (lo ≤ frame ∧ frame < hi)) := by
  simp only [crossGap]
  constructor
  · omega
  constructor
  · omega
  constructor
  · intro more
    by_cases early : cursor < lo
    · exact ⟨cursor, by omega⟩
    · exact ⟨max cursor hi, by omega⟩
  · rintro ⟨frame, h⟩
    omega

theorem pinned (idle observed same : Bool) :
    canReview (· && ·) idle observed same = true ↔
    idle = true ∧ observed = true ∧ same = true := by simp [canReview]

def classifyPair {B A : Type} (choose : B → A → A → A) (first second : B)
    (firstOnly both secondOnly neither : A) :=
  choose first (choose second both firstOnly) (choose second secondOnly neither)

inductive Cue where
  | played | partialPlay | unplayed | none
  deriving DecidableEq

theorem availableSoundProgress (played pending : Bool) :
    let cue := classifyPair (fun b a c => if b then a else c) played pending
      Cue.played .partialPlay .unplayed .none
    (cue = .partialPlay ∨ cue = .unplayed ↔ pending = true) ∧
    (cue = .partialPlay ↔ played = true ∧ pending = true) ∧
    (cue = .played ↔ played = true ∧ pending = false) ∧
    (cue = .none ↔ played = false ∧ pending = false) := by
  cases played <;> cases pending <;> decide

inductive Phase where
  | preparing | saving | recording | idle
  deriving DecidableEq

theorem onlyLiveCanStop (busy active : Bool) :
    classifyPair (fun b a c => if b then a else c) busy active
      Phase.preparing .saving .recording .idle = .recording ↔
      busy = false ∧ active = true := by
  cases busy <;> cases active <;> decide

def nearPeak {N B : Type} (ge : N → N → B) (sub : N → N → N) (fifth : N → N)
    (score peak : N) := ge score (sub peak (fifth peak))

theorem nearPeakRatio (score peak : Nat) :
    nearPeak (· ≥ ·) (· - ·) (· / 5) score peak ↔ 5 * score ≥ 4 * peak := by
  simp only [nearPeak]
  omega

def validWindow {N : Type} {B : Sort _} (both : B → B → B) (le lt : N → N → B)
    (lo hi duration : N) := both (lt lo hi) (le hi duration)

def meterSlice {N : Type} (add sub div rem : N → N → N) (t width pad step : N) :=
  (div t width, div (add (sub width (rem t width)) pad) step)

theorem meterSliceExact (t width : Nat) (positive : 0 < width) :
    let (index, frames) := meterSlice (· + ·) (· - ·) (· / ·) (· % ·) t width 999 1000
    0 < frames ∧ ∀ i : Nat, i < frames ↔ (t + i * 1000) / width = index := by
  simp only [meterSlice]
  have last := Nat.mod_lt t positive
  have start := Nat.mod_add_div t width
  rw [Nat.mul_comm width] at start
  constructor
  · omega
  · intro i
    rw [Nat.div_eq_iff positive]
    omega

theorem wholeMeterBin (lo hi a b duration : Nat) (length : a < b) (recorded : a < duration) :
    lo ≤ a ∧ validWindow And (· ≤ ·) (· < ·) a (min b duration) hi ↔
      ∀ ms, inInterval And (· ≤ ·) (· < ·) ms a b → ms < duration →
        inInterval And (· ≤ ·) (· < ·) ms lo hi := by
  unfold validWindow inInterval
  constructor
  · intro accepted ms inside existsInRecording
    omega
  · intro all
    have first := all a (by omega) recorded
    have last := all (min b duration - 1) (by omega) (by omega)
    omega

theorem joinedWindows (lo a b c d hi ms : Nat) (lower : lo ≤ a)
    (first : validWindow And (· ≤ ·) (· < ·) a b hi)
    (second : validWindow And (· ≤ ·) (· < ·) c d hi)
    (ordered : a ≤ c) (touching : c ≤ b) :
    (inInterval And (· ≤ ·) (· < ·) ms a (max b d) ↔
      inInterval And (· ≤ ·) (· < ·) ms a b ∨ inInterval And (· ≤ ·) (· < ·) ms c d) ∧
    (inInterval And (· ≤ ·) (· < ·) ms a (max b d) → inInterval And (· ≤ ·) (· < ·) ms lo hi) := by
  unfold validWindow at first second
  unfold inInterval
  omega

def retryPlayback {N : Type} {B : Sort _} (both either : B → B → B)
    (known : N → B) (same : N → N → B) (paused running : B) (previous now : N) :=
  either paused (both running (both (known now) (same previous now)))

theorem retryOnInterruption (paused running : Prop) (previous now : Option Nat) :
    retryPlayback And Or (· ≠ none) (· = ·) paused running previous now ↔
      paused ∨ running ∧ ∃ ms, previous = some ms ∧ now = some ms := by
  cases now <;> simp [retryPlayback]

def shiftedPoint {N : Type} (add minimum maximum : N → N → N) (mark delta lo hi : N) :=
  minimum hi (maximum lo (add mark delta))

theorem dragFromMark (mark delta lo hi : Int) (inside : lo ≤ mark ∧ mark ≤ hi) :
    let next := shiftedPoint (· + ·) min max mark delta lo hi
    lo ≤ next ∧ next ≤ hi ∧
    (lo ≤ mark + delta ∧ mark + delta ≤ hi → next = mark + delta) ∧
    (delta = 0 → next = mark) ∧ (delta ≤ 0 → next ≤ mark) ∧ (0 ≤ delta → mark ≤ next) := by
  simp only [shiftedPoint]
  omega

def playedCell {N : Type} (add sub mul div : N → N → N) (column span width one : N) :=
  let left := mul column span
  (div left width, add (div (sub (add left span) one) width) one)

theorem playedCellBounds (column span width : Nat) (valid : column < width) (positive : 0 < span) :
    let cell := playedCell (· + ·) (· - ·) (· * ·) (· / ·) column span width 1
    cell.1 < cell.2 ∧ cell.2 ≤ span := by
  have stop := Nat.mul_le_mul_right span (Nat.succ_le_of_lt valid)
  rw [Nat.succ_mul, Nat.mul_comm width span] at stop
  have last : (column * span + span - 1) / width < span :=
    (Nat.div_lt_iff_lt_mul (by omega)).2 (by omega)
  have ordered : column * span / width ≤ (column * span + span - 1) / width :=
    Nat.div_le_div_right (by omega)
  simp only [playedCell]
  omega

theorem playedCellExact (column span width ms : Nat) (valid : column < width) (positive : 0 < span) :
    let cell := playedCell (· + ·) (· - ·) (· * ·) (· / ·) column span width 1
    cell.1 ≤ ms ∧ ms < cell.2 ↔
      column * span < (ms + 1) * width ∧ ms * width < (column + 1) * span := by
  have w : 0 < width := by omega
  simp only [playedCell, Nat.lt_succ_iff, Nat.div_le_iff_le_mul w, Nat.le_div_iff_mul_le w,
    Nat.add_mul, Nat.one_mul]
  omega

def playbackStep {N : Type} {B : Sort _} (both : B → B → B)
    (le lt : N → N → B) (sub : N → N → N)
    (moving unmuted : B) (lo previous now hi limit : N) :=
  both (both moving unmuted)
    (both (le lo previous) (both (validWindow both le lt previous now hi)
      (le (sub now previous) limit)))

theorem playbackWithinSelection (moving unmuted : Prop) (lo previous now hi limit ms : Nat)
    (accepted : playbackStep And (· ≤ ·) (· < ·) (· - ·) moving unmuted lo previous now hi limit)
    (inside : inInterval And (· ≤ ·) (· < ·) ms previous now) :
    moving ∧ unmuted ∧ inInterval And (· ≤ ·) (· < ·) ms lo hi ∧
      0 < now - previous ∧ now - previous ≤ limit := by
  unfold playbackStep validWindow at accepted
  unfold inInterval at *
  obtain ⟨⟨playing, audible⟩, lower, ⟨positive, upper⟩, bounded⟩ := accepted
  exact ⟨playing, audible, by omega, Nat.sub_pos_of_lt positive, bounded⟩

def offset {N : Type} (sub : N → N → N) (ms lo : N) := sub ms lo

theorem rebased (ms lo hi duration : Nat)
    (window : validWindow And (· ≤ ·) (· < ·) lo hi duration)
    (inside : inInterval And (· ≤ ·) (· < ·) ms lo hi) :
    offset (· - ·) ms lo < hi - lo ∧ offset (· - ·) ms lo + lo = ms ∧ ms < duration := by
  unfold validWindow at window
  unfold inInterval at inside
  simp only [offset]
  omega

def neighborhood {N : Type} (sub add minimum : N → N → N) (ms radius duration : N) :=
  (sub ms radius, add ms (minimum radius (sub duration ms)))

theorem containsFocus (ms radius duration : Nat) (inside : ms < duration) (positive : 0 < radius) :
    let span := neighborhood (· - ·) (· + ·) min ms radius duration
    span.1 ≤ ms ∧ ms < span.2 ∧ span.2 ≤ duration ∧ span.2 - span.1 ≤ 2 * radius := by
  simp only [neighborhood]
  omega

def keepEventField {K B : Type} (different : K → String → B) (key : K) :=
  different key "session"

def cutField {V : Type} (row : String → Option V) (key : String) :=
  if keepEventField (fun a b => decide (a ≠ b)) key then row key else none

theorem preservesHostAndKind {V : Type} (row : String → Option V) :
    cutField row "data" = row "data" ∧ cutField row "kind" = row "kind" ∧
    cutField row "session" = none := by
  exact ⟨rfl, rfl, rfl⟩

theorem cutAgain {V : Type} (row : String → Option V) (key : String) :
    cutField (cutField row) key = cutField row key := by
  unfold cutField
  split <;> rfl

def clipped {N : Type} (maximum minimum : N → N → N) (lo hi : N) (window : N × N) :=
  (maximum lo window.1, minimum hi window.2)

theorem scopeOnlyNarrows (lo hi atMs radius duration : Nat)
    (inside : lo ≤ atMs ∧ atMs < hi ∧ hi ≤ duration) (positive : 0 < radius) :
    let span := clipped max min lo hi (neighborhood (· - ·) (· + ·) min atMs radius duration)
    lo ≤ span.1 ∧ span.1 ≤ atMs ∧ atMs < span.2 ∧ span.2 ≤ hi := by
  simp only [clipped, neighborhood]
  omega

theorem noteContext (lo hi mark finish duration : Nat)
    (inside : lo ≤ mark ∧ mark < hi ∧ mark ≤ finish ∧ finish ≤ hi ∧ hi ≤ duration) :
    let first := clipped max min lo hi (neighborhood (· - ·) (· + ·) min mark 60000 duration)
    let last := clipped max min lo hi (neighborhood (· - ·) (· + ·) min finish 60000 duration)
    lo ≤ first.1 ∧ first.1 ≤ mark ∧ mark < last.2 ∧ finish ≤ last.2 ∧ last.2 ≤ hi := by
  simp only [clipped, neighborhood]
  omega

def side (after : Bool) := if after then "after-" else "before-"

theorem distinctSides (a b : String) : side false ++ a ≠ side true ++ b := by
  intro eq
  have := congrArg String.toList eq
  simp [side, String.toList_append] at this

theorem noteAxis (origin length : Nat) :
    validWindow And (· ≤ ·) (· < ·) origin (origin + length) 10000 ↔
    0 < length ∧ origin + length ≤ 10000 := by
  unfold validWindow
  omega

def admitSample {B : Type} (either : B → B → B) (negate : B → B) (screen fresh : B) :=
  either (negate screen) fresh

theorem heldFrame (screen : Bool) :
    admitSample (· || ·) (!·) screen false = !screen := by simp [admitSample]

def pageSize : Nat := 60000
def pagePad : Nat := 2000

def page {N : Type} (sub add min max : N → N → N) (cursor lo hi size pad : N) :=
  let next := min hi (add cursor size)
  (max lo (sub cursor pad), next, min hi (add next pad))

theorem pageProgress (cursor lo hi : Nat) (a : lo ≤ cursor) (b : cursor < hi) :
    let (start, next, stop) := page (· - ·) (· + ·) min max cursor lo hi pageSize pagePad
    lo ≤ start ∧ start ≤ cursor ∧ cursor < next ∧ next ≤ stop ∧ stop ≤ hi ∧
      (next = hi ∨ next = cursor + pageSize) := by
  simp only [page, pageSize, pagePad]
  omega

theorem resumePartition (cursor lo hi t : Nat) (a : lo ≤ cursor) (b : cursor < hi) :
    let next := (page (· - ·) (· + ·) min max cursor lo hi pageSize pagePad).2.1
    (cursor ≤ t ∧ t < hi ↔ (cursor ≤ t ∧ t < next) ∨ (next ≤ t ∧ t < hi)) ∧
    ¬ ((cursor ≤ t ∧ t < next) ∧ (next ≤ t ∧ t < hi)) := by
  have h := pageProgress cursor lo hi a b
  simp only [page, pageSize, pagePad] at *
  omega

def contexts {N : Type} (sub add min slot : N → N → N) (start hi ms pad one : N) :=
  (slot start (sub ms pad), slot start (min (sub hi one) (add ms pad)))

def slotIndex {N : Type} (sub div : N → N → N) (size start t : N) :=
  div (sub t start) size

theorem slotMembership (start hi width ms n : Nat) (positive : 0 < width)
    (inside : inInterval And (· ≤ ·) (· < ·) ms start hi) :
    slotIndex (· - ·) (· / ·) width start ms = n ↔
      inInterval And (· ≤ ·) (· < ·) ms (start + n * width) (min hi (start + n * width + width)) := by
  unfold inInterval at *
  simp only [slotIndex]
  rw [Nat.div_eq_iff positive]
  omega

def slotAt {N : Type} (add sub div mul : N → N → N) (size start t : N) :=
  add start (mul (slotIndex sub div size start t) size)

theorem pageMembership (lo start hi ms n : Nat) (a : lo ≤ start)
    (b : start < hi) (c : max lo (start - pagePad) ≤ ms) (d : ms < hi) :
    let cursor := start + n * pageSize
    let (left, _, right) := page (· - ·) (· + ·) min max cursor lo hi pageSize pagePad
    let (first, last) := contexts (· - ·) (· + ·) min (slotAt (· + ·) (· - ·) (· / ·) (· * ·) pageSize) start hi ms pagePad 1
    (cursor < hi ∧ left ≤ ms ∧ ms < right) ↔ cursor = first ∨ cursor = last := by
  simp only [contexts, slotAt, slotIndex, page, pageSize, pagePad] at *
  omega

inductive Progress where
  | Missing | Pending | Applied | Confirmed | Duplicate
  deriving DecidableEq

inductive Fact where
  | Sent | Apply | Match | Clear | Other
  deriving DecidableEq

open Progress Fact

def advance : Progress → Fact → Progress
  | Missing, Sent => Pending
  | _, Sent => Duplicate
  | Missing, _ => Missing
  | Duplicate, _ => Duplicate
  | _, Clear => Pending
  | _, Apply => Applied
  | Applied, Match => Confirmed
  | state, _ => state

theorem confirmationOrigin (s : Progress) (e : Fact) :
    advance s e = Confirmed ↔
      (s = Applied ∧ e = Match) ∨ (s = Confirmed ∧ (e = Match ∨ e = Other)) := by
  cases s <;> cases e <;> decide

theorem uniqueStart (log : List Fact) (s : Progress) :
    let starts := match s with
      | Missing => 0
      | Duplicate => 2
      | _ => 1
    let result := log.foldl advance s
    (result ≠ Missing ∧ result ≠ Duplicate) ↔ starts + log.count Sent = 1 := by
  induction log generalizing s with
  | nil => cases s <;> decide
  | cons e es ih =>
    simp only [List.foldl_cons, ih, List.count_cons]
    cases s <;> cases e <;> simp [advance] <;> omega

def phaseName : Progress → String
  | Missing => "Missing"
  | Pending => "Pending"
  | Applied => "Applied"
  | Confirmed => "Confirmed"
  | Duplicate => "Duplicate"

def emitProgress : IO Unit := do
  let states := [Missing, Pending, Applied, Confirmed, Duplicate]
  let facts := [(Sent, "Sent"), (Apply, "Apply"), (Match, "Match"), (Clear, "Clear"), (Other, "Other")]
  for (name, fields) in [("Progress", states.map phaseName), ("Fact", facts.map Prod.snd)] do
    IO.println ("#[derive(Clone, Copy)]\npub enum " ++ name ++ " {")
    for field in fields do IO.println ("    " ++ field ++ ",")
    IO.println "}\n"
  IO.println "pub fn advance(state: Progress, fact: Fact) -> Progress {"
  IO.println "    use Fact::*;\n    use Progress::*;\n    match (state, fact) {"
  for (fact, name) in facts do
    for target in states do
      let sources := states.filter fun s => decide (advance s fact = target ∧ s ≠ target)
      unless sources.isEmpty do
        IO.println ("        (" ++ String.intercalate " | " (sources.map phaseName) ++ ", " ++ name ++ ") => " ++ phaseName target ++ ",")
  IO.println "        _ => state,\n    }\n}\n"

def foldSample {B : Type} (both : B → B → B) (neg : B → B) (same marked acted : B) :=
  both same (both (neg marked) (neg acted))

theorem foldOnlyDuplicates (same marked acted : Bool)
    (h : foldSample (· && ·) (!·) same marked acted = true) :
    same = true ∧ marked = false ∧ acted = false := by
  simpa [foldSample] using h

def explicitNote {B : Type} (both : B → B → B) (neg : B → B) (host marked : B) :=
  both (neg host) marked

theorem retainNotes (events : List (Bool × Bool)) (limit : Nat) :
    let keep := fun e : Bool × Bool => explicitNote (· && ·) (!·) e.1 e.2
    (events.filter keep ++ ((events.filter fun e => !keep e).take limit)).filter keep =
      events.filter (fun e => !e.1 && e.2) := by
  intro keep
  rw [List.filter_append]
  have empty : ((events.filter fun e => !keep e).take limit).filter keep = [] := by
    apply List.filter_eq_nil_iff.mpr
    intro e h
    simpa using (List.mem_filter.mp (List.mem_of_mem_take h)).2
  rw [empty, List.append_nil, List.filter_filter]
  simp [keep, explicitNote]

def rewind {N : Type} (sub : N → N → N) (atMs delay : N) := sub atMs delay

def noteVisible {N B : Type} (either : B → B → B) (eq lt : N → N → B) (start stop cursor : N) :=
  either (eq start cursor) (lt cursor stop)

theorem noteInterval (start stop cursor : Nat) (started : start ≤ cursor) :
    noteVisible Or Eq (· < ·) start stop cursor ↔ cursor < max (start + 1) stop := by
  unfold noteVisible
  omega

def noteScan {N B : Type} (choose : B → N → N → N) (lt : N → N → B)
    (first lastEnd cursor : N) :=
  choose (lt cursor lastEnd) first cursor

theorem scanCoversNote (first lastEnd mark finish cursor : Nat)
    (low : first ≤ mark) (high : finish ≤ lastEnd)
    (visible : noteVisible Or Eq (· < ·) mark finish cursor) :
    noteScan (fun b x y => if b then x else y) (fun a b => decide (a < b)) first lastEnd cursor ≤ mark := by
  simp only [noteScan, decide_eq_true_eq]
  unfold noteVisible at visible
  split <;> omega

theorem skipEndedNotes (earlier endMs latest furthest cursor : Nat)
    (sorted : earlier ≤ latest) (bounded : endMs ≤ furthest) (started : latest ≤ cursor)
    (expired : ¬ noteVisible Or Eq (· < ·) latest furthest cursor) :
    ¬ noteVisible Or Eq (· < ·) earlier endMs cursor := by
  unfold noteVisible at *
  omega

theorem rewindWithin (ms delay : Nat) :
    let begin := rewind (· - ·) ms delay
    begin ≤ ms ∧ ms - begin = min delay ms := by
  simp only [rewind]
  omega

def badgeSafe {B : Type} (both either : B → B → B) (window app foreign : B) :=
  either window (both app foreign)

theorem badgeExcludesDisplay (foreign : Bool) :
    badgeSafe (· && ·) (· || ·) false false foreign = false := by rfl

theorem badgeRequiresForeignApp :
    badgeSafe (· && ·) (· || ·) false true false = false := by rfl

def projectTime {N : Type} (sub cap : N → N → N) (ms origin stop : N) :=
  sub (cap ms stop) origin

theorem projectOrdered (a b origin stop : Nat) (ordered : a ≤ b) :
    projectTime (· - ·) min a origin stop ≤ projectTime (· - ·) min b origin stop ∧
    projectTime (· - ·) min b origin stop ≤ stop - origin := by
  simp only [projectTime]
  omega

theorem projectTwice (ms origin stop lo hi : Nat) (contained : origin + hi ≤ stop) :
    projectTime (· - ·) min (projectTime (· - ·) min ms origin stop) lo hi =
    projectTime (· - ·) min ms (origin + lo) (origin + hi) := by
  simp only [projectTime]
  omega

def main (args : List String) : IO Unit := do
  let both := fun a b : String => s!"{a} && {b}"
  let either := fun a b : String => s!"({a} || {b})"
  let audio := includeAudio both (fun a => "!" ++ a) "declared" "silent"
  let visible := noteVisible (fun a b => a ++ " || " ++ b) (fun a b => a ++ " == " ++ b)
    (fun a b => a ++ " < " ++ b) "start" "stop" "cursor"
  match args with
  | ["swift"] =>
    let back := rewind (fun a b : String => s!"max(0, {a} - {b})") "ms" "5000"
    IO.println "func rewindNote(_ ms:Int) -> Int {"
    IO.println ("    " ++ back ++ "\n}\n")
    IO.println "func noteVisible(_ start:Int, _ stop:Int, at cursor:Int) -> Bool {"
    IO.println ("    (" ++ visible ++ ")\n}\n")
    let fold := foldSample both (fun a => "!" ++ a) "same" "marked" "acted"
    IO.println "func foldSample(same:Bool, marked:Bool, acted:Bool) -> Bool {"
    IO.println ("    " ++ fold ++ "\n}\n")
    IO.println "func includeAudio(declared:Bool, silent:Bool) -> Bool {"
    IO.println ("    " ++ audio ++ "\n}\n")
    let gap := crossGap (fun a b : String => a ++ " + (" ++ b ++ ")") (fun a b => a ++ " - " ++ b)
      (fun a b => "max(" ++ a ++ ", " ++ b ++ ")") "cursor" "samples" "lo" "hi"
    IO.println "func crossGap(_ cursor:Int64, _ samples:Int64, _ lo:Int64, _ hi:Int64) -> (Int64,Int64) {"
    IO.println ("    (" ++ gap.1 ++ ", " ++ gap.2 ++ ")\n}\n")
    let slice := meterSlice (fun a b : String => s!"({a} + {b})") (fun a b => a ++ " - " ++ b)
      (fun a b => a ++ " / " ++ b) (fun a b => a ++ " % " ++ b) "ticks" "width" "999" "1000"
    IO.println "func meterSlice(_ ticks:Int, _ width:Int) -> (index:Int, frames:Int) {"
    IO.println ("    (" ++ slice.1 ++ ", " ++ slice.2 ++ ")\n}\n")
    let point := shiftedPoint (fun a b : String => s!"{a} + {b}") (fun a b => s!"min({a}, {b})")
      (fun a b => s!"max({a}, {b})") "mark" "delta" "bounds.lowerBound" "bounds.upperBound"
    IO.println "func shiftedPoint(_ mark:Int, _ delta:Int, within bounds:ClosedRange<Int>) -> Int {"
    IO.println s!"    {point}"
    IO.println "}\n"
    let cell := playedCell (fun a b : String => s!"({a} + {b})") (fun a b => s!"({a} - {b})")
      (fun a b => s!"({a} * {b})") (fun a b => s!"({a} / {b})") "column" "span" "width" "1"
    IO.println "func playedCell(_ index:Int, _ length:Int, _ columns:Int) -> Range<Int> {"
    IO.println "    let column = Int128(index), span = Int128(length), width = Int128(columns)"
    IO.println ("    return Int(" ++ cell.1 ++ ")..<Int(" ++ cell.2 ++ ")\n}\n")
    let retry := retryPlayback both either (· ++ " != nil") (fun a b => a ++ " == " ++ b)
      "paused" "running" "previous" "now"
    IO.println "func retryPlayback(paused:Bool, running:Bool, previous:Int?, now:Int?) -> Bool {"
    IO.println ("    " ++ retry ++ "\n}\n")
    let step := playbackStep both (fun a b => a ++ " <= " ++ b)
      (fun a b => a ++ " < " ++ b) (fun a b => a ++ " - " ++ b)
      "moving" "unmuted" "selection.lowerBound" "previous" "now" "selection.upperBound" "250"
    IO.println "func playbackStep(moving:Bool, unmuted:Bool, selection:Range<Int>, previous:Int, now:Int) -> Bool {"
    IO.println ("    " ++ step ++ "\n}\n")
    let badge := badgeSafe both either "window" "app" "foreign"
    IO.println "func badgeSafe(window:Bool, app:Bool, foreign:Bool) -> Bool {"
    IO.println ("    " ++ badge ++ "\n}\n")
    let choose := fun b a c : String => s!"({b} ? {a} : {c})"
    let cue := classifyPair choose "played" "pending" ".played" ".partial" ".unplayed" ".none"
    IO.println "enum PlayableSound { case played, partial, unplayed, none }"
    IO.println "func playableSound(played:Bool, pending:Bool) -> PlayableSound {"
    IO.println ("    " ++ cue ++ "\n}\n")
    let menu := classifyPair choose "busy" "active" ".preparing" ".saving" ".recording" ".idle"
    IO.println "enum MenuPhase { case preparing, saving, recording, idle }"
    IO.println "func menuPhase(busy: Bool, active: Bool) -> MenuPhase {"
    IO.println ("    " ++ menu ++ "\n}\n")
    let copy := canReview both "idle" "observed != nil" "observed == saved"
    IO.println "func canReview<T: Equatable>(idle: Bool, observed: T?, saved: T?) -> Bool {"
    IO.println ("    " ++ copy ++ "\n}\n")
    let review := needsReview both either "interactive" "newArea" "newMic"
    let sample := admitSample either (fun a => "!" ++ a) "screen" "fresh"
    IO.println "func admitSample(screen: Bool, fresh: @autoclosure () -> Bool) -> Bool {"
    IO.println ("    " ++ sample.replace "fresh" "fresh()" ++ "\n}\n")
    let tracks := ready both either (fun a => "!" ++ a) "video" "mic" "audio"
    IO.println "func needsReview(interactive: Bool, newArea: Bool, newMic: Bool) -> Bool {"
    IO.println ("    " ++ review ++ "\n}\n")
    IO.println "func tracksReady(video: Bool, mic: Bool, audio: Bool) -> Bool {"
    IO.println ("    " ++ tracks ++ "\n}")
    let area := pointerArea (fun b a c => s!"{b} ? {a} : {c}") either "app" "window" "screen" "verified()"
    IO.println "\nfunc pointerArea<T>(app: Bool, window: Bool, screen: T?, verified: @autoclosure () -> T?) -> T? {"
    IO.println ("    " ++ area ++ "\n}")
  | ["rust"] =>
    emitProgress
    IO.println "pub fn include_audio(declared: bool, silent: bool) -> bool {"
    IO.println ("    " ++ audio ++ "\n}\n")
    let stamp := projectTime (fun a b : String => s!"{a}.saturating_sub({b})")
      (fun a b => s!"{a}.min({b})") "ms" "origin" "stop"
    IO.println "pub fn project_time(ms: u64, origin: u64, stop: u64) -> u64 {"
    IO.println ("    " ++ stamp ++ "\n}\n")
    let note := explicitNote both (fun a => "!" ++ a) "host" "marked"
    IO.println "pub fn explicit_note(host: bool, marked: bool) -> bool {"
    IO.println ("    " ++ note ++ "\n}\n")
    IO.println "pub fn note_visible(start: u64, stop: u64, cursor: u64) -> bool {"
    IO.println ("    " ++ visible ++ "\n}\n")
    let scan := noteScan (fun b x y => "if " ++ b ++ " { " ++ x ++ " } else { " ++ y ++ " }")
      (fun a b => a ++ " < " ++ b) "first" "last_end" "cursor"
    IO.println "pub fn note_scan(first: u64, last_end: u64, cursor: u64) -> u64 {"
    IO.println ("    " ++ scan ++ "\n}\n")
    let back := rewind (fun a b : String => s!"{a}.saturating_sub({b})") "ms" "5000"
    IO.println "pub fn rewind_note(ms: u64) -> u64 {"
    IO.println ("    " ++ back ++ "\n}\n")
    let p := page (fun a b : String => s!"{a}.saturating_sub({b})") (fun a b => s!"{a}.saturating_add({b})")
      (fun a b => s!"{a}.min({b})") (fun a b => s!"{a}.max({b})") "cursor" "lo" "hi" (toString pageSize) (toString pagePad)
    IO.println "pub fn page(cursor: u64, lo: u64, hi: u64) -> (u64, u64, u64) {"
    IO.println ("    (\n        " ++ p.1 ++ ",\n        " ++ p.2.1 ++ ",\n        " ++ p.2.2 ++ ",\n    )\n}\n")
    let limits := contexts (fun a b : String => s!"{a}.saturating_sub({b})") (fun a b => s!"{a}.saturating_add({b})")
      (fun a b => s!"{b}.min({a})") (fun _ b => s!"slot({b})")
      "start" "hi" "ms" (toString pagePad) "1"
    IO.println "pub fn contexts(start: u64, hi: u64, ms: u64) -> (u64, u64) {"
    let slot := slotAt (fun a b : String => s!"{a} + {b}") (fun a b => s!"{a}.saturating_sub({b})")
      (fun a b => s!"{a} / {b}") (fun a b => s!"{a} * {b}") (toString pageSize) "start" "t"
    IO.println s!"    let slot = |t: u64| {slot};"
    IO.println ("    (\n        " ++ limits.1 ++ ",\n        " ++ limits.2 ++ ",\n    )\n}\n")
    let index := slotIndex (fun a b : String => s!"{a}.saturating_sub({b})")
      (fun a b => s!"{a} / {b}") "width" "start" "ms"
    IO.println "pub fn slot_index(start: u64, width: u64, ms: u64) -> u64 {"
    IO.println ("    " ++ index ++ "\n}\n")
    let near := nearPeak (fun a b : String => a ++ " >= " ++ b) (fun a b => a ++ " - " ++ b)
      (fun a => a ++ " / 5") "score" "peak"
    IO.println "pub fn near_peak(score: u64, peak: u64) -> bool {"
    IO.println ("    " ++ near ++ "\n}\n")
    let window := validWindow both (fun a b => a ++ " <= " ++ b) (fun a b => a ++ " < " ++ b) "from" "to" "duration"
    IO.println "pub fn valid_window(from: u64, to: u64, duration: u64) -> bool {"
    IO.println ("    " ++ window ++ "\n}\n")
    let span := neighborhood (fun a b : String => s!"{a}.saturating_sub({b})") (fun a b => s!"{a} + {b}")
      (fun a b => s!"{a}.min({b})") "ms" "radius" "duration"
    let span := clipped (fun a b => s!"{a}.max({b})") (fun a b => s!"{a}.min({b})") "lo" "hi" span
    IO.println "pub fn neighborhood(ms: u64, radius: u64, duration: u64, lo: u64, hi: u64) -> (u64, u64) {"
    IO.println ("    (\n        " ++ span.1 ++ ",\n        " ++ span.2 ++ ",\n    )\n}\n")
    IO.println ("pub const BEFORE: &str = " ++ reprStr (side false) ++ ";")
    IO.println ("pub const AFTER: &str = " ++ reprStr (side true) ++ ";\n")
    let keep := keepEventField (fun a b => a ++ " != " ++ reprStr b) "field"
    IO.println "pub fn keep_event_field(field: &str) -> bool {"
    IO.println ("    " ++ keep ++ "\n}\n")
    let relative := offset (fun a b : String => s!"{a}.saturating_sub({b})") "ms" "from"
    IO.println "pub fn offset(ms: u64, from: u64) -> u64 {"
    IO.println ("    " ++ relative ++ "\n}\n")
    let range := inInterval both (fun a b => a ++ " <= " ++ b) (fun a b => a ++ " < " ++ b) "ms" "from" "to"
    IO.println "pub fn in_interval(ms: u64, from: u64, to: u64) -> bool {"
    IO.println ("    " ++ range ++ "\n}\n")
    let allowed := commands (fun a b => a ++ " || " ++ b) (fun name => "scope == " ++ reprStr name)
    IO.println "pub fn allows_commands(scope: &str) -> bool {"
    IO.println ("    " ++ allowed ++ "\n}\n")
    let media := nonemptyMedia both (fun a => a ++ " > 0") "duration" "bytes"
    IO.println "pub fn nonempty(duration: u64, bytes: u64) -> bool {"
    IO.println ("    " ++ media ++ "\n}\n")
    let valid := complete both (fun a => a ++ " > 0") (fun a b => a ++ " == " ++ b) "duration" "expected" "actual"
    IO.println "pub fn complete(duration: u64, expected: u64, actual: u64) -> bool {"
    IO.println ("    " ++ valid ++ "\n}")
  | _ => throw (IO.userError "expected swift or rust")

theorem nestedCut (ms lo hi a b : Nat)
    (valid : validWindow And (· ≤ ·) (· < ·) a b (hi - lo)) :
    (inInterval And (· ≤ ·) (· < ·) ms lo hi ∧
      inInterval And (· ≤ ·) (· < ·) (offset (· - ·) ms lo) a b ↔
      inInterval And (· ≤ ·) (· < ·) ms (lo + a) (lo + b)) ∧
    offset (· - ·) (offset (· - ·) ms lo) a = offset (· - ·) ms (lo + a) := by
  unfold validWindow at valid
  unfold inInterval offset
  dsimp only
  exact ⟨by omega, Nat.sub_sub ms lo a⟩
