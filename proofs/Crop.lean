def fits {N B : Type} (le : N → N → B) (both : B → B → B)
    (sub : N → N → N) (zero min start len limit : N) : B :=
  both (le zero start) (both (le min len) (both (le len limit) (le start (sub limit len))))

theorem exactBounds (start len limit : Int) :
    fits (fun a b => decide (a ≤ b)) (· && ·) (· - ·) 0 16 start len limit = true ↔
      0 ≤ start ∧ 16 ≤ len ∧ start + len ≤ limit := by
  simp [fits]
  omega

theorem subtractionSafe (len limit : Int) (lo : 16 ≤ len) (hi : len ≤ limit) :
    0 ≤ limit - len ∧ limit - len ≤ limit := by omega

def main : IO Unit := do
  let term := fits (fun a b : String => s!"{a} <= {b}") (fun a b => s!"{a} && {b}")
    (fun a b => s!"{a} - {b}") "0" "16" "start" "length" "limit"
  IO.println "func fits(_ start: Int, _ length: Int, _ limit: Int) -> Bool {"
  IO.println s!"    {term}"
  IO.println "}"
