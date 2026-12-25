Documents tell the next reader what to do now. Each fact has one owner, and other pages link to it.

- **Current state only.** Say how it is and why, in the present. Leave out dates, finished tasks and the story of a change. Git keeps history.
- **Records are the exception.** Files in `docs/records/` say what was observed and on which build. Put a date under the heading, not in it. [Measurements](Measurements.md) names the build beside each number.
- **English for contributors.** Pages for people using the app keep their published languages.
- **The filename is the title.** Leave out the H1. The [agent skill](../skills/spkaloud/SKILL.md) is published as it stands and keeps its own format.
- **Short.** Start with a paragraph that says what the page is for. Before adding a page, look for the one that owns the subject. Remove a page that no reader needs.

`make docs` runs a pinned [awiki](https://github.com/corca-ai/awiki) with these [rules](../awiki.toml). It rejects an H1, a page that does not start with a paragraph, a page without links and a link to a missing file. [Docs.ts](../tools/Docs.ts) adds a date outside `docs/records/` and a link to a missing heading. Neither tool judges whether a sentence is true or current.

Use the [core operating principles](Principles.md) and [design meta-patterns](<Design Meta-Patterns.md>) to judge and remove work. Edit [Route.lean](../proofs/Route.lean) to change the [concept map](Concepts.md).
