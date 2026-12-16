# Operating principles

Judge the result by what a person can replay. Prefer removing work to dividing it. Count bytes, elapsed time and lost samples. Test with synthetic media before asking for private inputs.

Keep one owner for every transition. A visible foreground process owns the recording. Closing a session must never promote incomplete media. A marker is acknowledged only after its event reaches disk.

Keep clips and notes local. Give agents only the interval or frame the user asks for. Persist only approved action categories within the selected scope. Never store raw keys, typed characters, clipboard contents or application names in automatic events. Omit uncertain interactions. Keep recording available without interaction permission.

Prove pure rules in Lean, check ordering in TLA+, then exercise assumptions at file and device boundaries. Reject a deliberately broken rule before trusting a check. Remove redundant checks.

Adapted from [Agent Company](<https://github.com/spilist/agent-company/blob/main/docs/Core%20Operating%20Principles.md>).

## Design review

Before adding a layer, identify the moment the person needs to recover. Keep only enough information to recover it. Compare the same finished outcome, including misses, interruptions and machine cost. A smaller file that hides the defect is a failed experiment.

For a protocol change, name the forbidden result, map each transition to its implementation and break one guard deliberately. Delete a check only when the replacement catches the same fault. Record what remains unproved.

See [Design Meta-Patterns](https://github.com/spilist/agent-company/blob/main/docs/Design%20Meta-Patterns.md) and [Lean and TLA+ Verification Prompt](https://github.com/spilist/agent-company/blob/main/docs/Lean%20and%20TLA%2B%20Verification%20Prompt.md).

Start each menu action with the first thing the person expects to see. Name the forbidden detour and the effect that must wait for consent. Model both before generating the route. Keep one integration example for each distinct OS boundary. A cancelled picker must never become a successful synthetic recording.
