# Operating principles

Judge the result by what a person can replay. Prefer removing work to dividing it. Count bytes, elapsed time and lost samples. Test with synthetic media before asking for private inputs.

Keep one owner for every transition. A visible foreground process owns the recording. Closing a session must never promote incomplete media. A marker is acknowledged only after its event reaches disk.

Keep clips and notes local. Give agents only the interval or frame the user asks for. Do not collect keys, clipboard contents or application names.

Prove pure rules in Lean, check ordering in TLA+, then exercise assumptions at file and device boundaries. Reject a deliberately broken rule before trusting a check. Remove redundant checks.

Adapted from [Agent Company](<https://github.com/spilist/agent-company/blob/main/docs/Core%20Operating%20Principles.md>).
