def elapsed {α : Type} (sub : α → α → α) (start now : α) := sub now start

theorem ordered (s a b : Nat) (h : a ≤ b) :
    elapsed (fun x y : Nat => x - y) s a ≤ elapsed (fun x y : Nat => x - y) s b := by
  simp only [elapsed]
  omega

theorem aligned (s a : Nat) (h : s ≤ a) :
    elapsed (fun x y : Nat => x - y) s a + s = a := by
  simp only [elapsed]
  omega

def commonDelay {α : Type} (earlier later : α → α → α)
    (a b lastA lastB : α) : α :=
  earlier (later a b) (earlier lastA lastB)

theorem commonDelayFits (a b firstA firstB lastA lastB : Nat)
    (ha : firstA ≤ lastA) (hb : firstB ≤ lastB) :
    let d := commonDelay min max a b (lastA - firstA) (lastB - firstB)
    firstA + d ≤ lastA ∧ firstB + d ≤ lastB ∧ d ≤ max a b ∧
    (∀ k, firstA + k ≤ lastA → firstB + k ≤ lastB → k ≤ max a b → k ≤ d) := by
  simp only [commonDelay]
  refine ⟨?_, ?_, ?_, ?_⟩
  · omega
  · omega
  · omega
  · intro k hkA hkB hk
    omega

inductive Occurrence (α : Type) where
  | missing
  | once (time : α)
  | repeated

def observe {α : Type} (state : Occurrence α) (ms : α) : Occurrence α :=
  match state with
  | .missing => .once ms
  | _ => .repeated

theorem repeatedStays {α : Type} (xs : List α) :
    xs.foldl observe .repeated = .repeated := by
  induction xs with
  | nil => rfl
  | cons _ _ ih => exact ih

theorem onceIff {α : Type} (xs : List α) (t : α) :
    xs.foldl observe .missing = .once t ↔ xs = [t] := by
  match xs with
  | [] => simp
  | [x] => simp [observe]
  | _ :: _ :: rest =>
    change rest.foldl observe .repeated = .once t ↔ _
    simp [repeatedStays]

def variant : Occurrence String → String
  | .missing => "Self::Missing"
  | .once time => "Self::Once(" ++ time ++ ")"
  | .repeated => "Self::Repeated"

def main : IO Unit := do
  let term := elapsed (fun a b : String => s!"{a}.saturating_sub({b})") "start" "now"
  IO.println "pub fn elapsed(start: u64, now: u64) -> u64 {"
  IO.println s!"    {term}"
  IO.println "}"
  let delay := commonDelay (fun a b : String => s!"{a}.min({b})")
    (fun a b : String => s!"{a}.max({b})") "a" "b" "last_a" "last_b"
  IO.println ""
  IO.println "pub fn common_delay((a, last_a): (u64, u64), (b, last_b): (u64, u64)) -> u64 {"
  IO.println s!"    {delay}"
  IO.println "}"
  IO.println "
#[derive(Clone, Copy, Default)]
pub enum Occurrence {
    #[default]
    Missing,
    Once(u64),
    Repeated,
}

impl Occurrence {
    pub fn observe(&mut self, ms: u64) {
        *self = match *self {"
  for state in [Occurrence.missing, .once "_", .repeated] do
    IO.println ("            " ++ variant state ++ " => " ++ variant (observe state "ms") ++ ",")
  IO.println "        };
    }
}"
