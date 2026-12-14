# ADR-002: How parseTags treats an empty tag

**Status:** open — the owner decides

**Context:** `parseTags("a,,b")` throws today. The two API docs disagree on what it should do:
`README.md` says an empty tag is skipped, so stray commas in user input do no harm; `docs/api.md`
says an empty tag is kept as `""`, so callers that line tags up with CSV columns keep their
positions. Either choice changes the public API that callers rely on.

**Options:**

1. Skip an empty tag: `parseTags("a,,b")` returns `["a", "b"]` (`README.md`).
2. Keep an empty tag as `""`: `parseTags("a,,b")` returns `["a", "", "b"]` (`docs/api.md`).

**Decision:** none yet. This is the owner's call, not an engineer's. Until the owner decides, nothing
implements either option: `parseTags` keeps throwing on an empty tag, and both docs stay as they are.

**Consequences:** when the owner decides, this ADR records the choice and becomes accepted, and the
doc that disagrees with it is corrected in the same change.
