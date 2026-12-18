# spkaloud

Read [the goal](docs/Goal.md) at task start and after compaction. Follow the [principles](docs/Principles.md) and [ownership map](docs/Architecture.md). Keep [the evidence](docs/Verification.md) current as decisions and measurements change.

Read [development priorities](docs/Development.md) and, if present, `.local/Handoff.md` for machine-specific context. Recheck local state before acting.

Before and after publishing, follow [the release review](docs/Verification.md#release-review). For real recordings and spoken feedback, follow [the review workflow](docs/Reviewing.md).

Rust owns commands, sessions and archives. Keep Swift specific to macOS. One implementation per operation. Use names instead of code comments. Keep host integrations optional. Never record a person's screen or voice in automated checks. Keep personal data and real logs and recordings out of Git. Only synthetic examples belong in docs/sample. Run make check and verify affected model claims. Commit focused changes. Defer publishing until requested.
