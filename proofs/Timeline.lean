def elapsed {α : Type} (sub : α → α → α) (start now : α) := sub now start

theorem ordered (s a b : Nat) (h : a ≤ b) :
    elapsed (fun x y : Nat => x - y) s a ≤ elapsed (fun x y : Nat => x - y) s b := by
  simp only [elapsed]
  omega

theorem aligned (s a : Nat) (h : s ≤ a) :
    elapsed (fun x y : Nat => x - y) s a + s = a := by
  simp only [elapsed]
  omega

def main : IO Unit := do
  let term := elapsed (fun a b : String => s!"{a}.saturating_sub({b})") "start" "now"
  IO.println "pub fn elapsed(start: u64, now: u64) -> u64 {"
  IO.println s!"    {term}"
  IO.println "}"
