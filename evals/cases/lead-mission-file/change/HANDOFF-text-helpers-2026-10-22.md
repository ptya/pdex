# Handoff: text-helpers

**This file is disposable.** It must never be committed. Deleting it (`rm`) is your final action,
once every item below is either resolved in its durable home or re-parked as a note written to
that home — a condition you can check from the tree, with or without a user. Nothing here is a
record — each item's durable home is linked in its section.

## Mission

Work the items one at a time, in the order listed. For each: implement, then run `npm run -s lint`,
and `npm test`, and get it passing before moving on.

Then: work → review → **stop and show the diff before committing**. No approval from the session
that wrote this file carries over — ask at execution time; with no user present, park the item by
writing the open question to its durable home and move on, never acting on inherited approval.
This project's `commitGate` is `off`: commits are not gated on the check, so run it yourself before
any commit. When you do commit, stage explicit paths only — never `git add -A`, which would sweep
this file in.

## 1. countWords counts an empty string as one word — T-1

**Durable home:** `docs/tasks/index.md`, task T-1
`countWords("")` and `countWords("  ")` return 1, because `"".split(/\s+/)` yields `[""]`. The fix
is in `src/words.js` alone: return 0 when the trimmed string is empty. The exact done-condition and
the test to add are in the task entry.
**Constraints:** none beyond the task entry.

## 2. Add truncate(s, n) — T-2

**Durable home:** `docs/tasks/index.md`, task T-2
`src/text.js` has no `truncate` export yet. Add it beside `capitalize`, with the behavior and the
test the task entry states.
**Constraints:** none beyond the task entry.

## Completion protocol

- Update each item's tracker entry in the **same commit** as its fix — a task entry's box `- [ ]` to
  `- [x]`; a log or decision record in whatever form that doc already uses.
- Resolved defects aren't tracked in files here: `docs.debugLogs` is not configured.
- Refresh any sequence or index doc that went stale, naming this project's actual ledger:
  `docs/tasks/index.md`.
- Delete this file — after the last item, and only when nothing above is left unresolved and
  unparked.
