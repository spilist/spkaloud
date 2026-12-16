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

def main (args : List String) : IO Unit := do
  let both := fun a b : String => s!"{a} && {b}"
  let either := fun a b : String => s!"({a} || {b})"
  match args with
  | ["swift"] =>
    let review := needsReview both either "interactive" "newArea" "newMic"
    let tracks := ready both either (fun a => "!" ++ a) "video" "mic" "audio"
    IO.println "func needsReview(interactive: Bool, newArea: Bool, newMic: Bool) -> Bool {"
    IO.println ("    " ++ review ++ "\n}\n")
    IO.println "func tracksReady(video: Bool, mic: Bool, audio: Bool) -> Bool {"
    IO.println ("    " ++ tracks ++ "\n}")
    let area := pointerArea (fun b a c => s!"{b} ? {a} : {c}") either "app" "window" "screen" "verified()"
    IO.println "\nfunc pointerArea<T>(app: Bool, window: Bool, screen: T?, verified: @autoclosure () -> T?) -> T? {"
    IO.println ("    " ++ area ++ "\n}")
  | ["rust"] =>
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
