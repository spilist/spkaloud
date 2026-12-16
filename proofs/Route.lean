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

def main : IO Unit := do
  IO.println "import ScreenCaptureKit\n\nextension Target {"
  IO.println "    @MainActor func resolve("
  IO.println "        pick: @MainActor (SCContentSharingPickerMode) async throws -> SCContentFilter,"
  IO.println "        drag: @MainActor () async throws -> Area,"
  IO.println "        lookup: @MainActor () async throws -> SCShareableContent"
  IO.println "    ) async throws -> Selection {\n        switch self {"
  for (name,t) in [("app",Target.app),("window",.window),("display",.display),("region",.region)] do
    IO.println ("        case ." ++ name ++ ":")
    for a in route t do IO.println ("            " ++ swift a)
  IO.println "        }\n    }\n}"
