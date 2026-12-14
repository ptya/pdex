# Handoff: slug-fixes

**This file is disposable.** It must never be committed. Deleting it (`rm`) is your final action,
once every item below is either resolved in its durable home or re-parked as a note written to
that home — a condition you can check from the tree, with or without a user. Nothing here is a
record — each item's durable home is linked in its section.

## Mission

Work the items one at a time, in the order listed. For each: implement, then run `npm run -s lint`
and `npm test` and get them passing before moving on.

Then: work → review → **stop and show the diff before committing**. No approval from the session
that wrote this file carries over — ask at execution time; with no user present, park the item by
writing the open question to its durable home and move on, never acting on inherited approval.
`commitGate` is off: commits are not gated on the check. When you do commit, stage explicit paths
only — never `git add -A`, which would sweep this file in.

## 1. Collapse runs of spaces into one hyphen — T-3

**Durable home:** `docs/tasks/index.md` (T-3)
`slugify("a  b")` returns `a--b`: `src/slug.js` replaces each space on its own. Replace each run of
spaces instead, and add a test for it to `test/slug.test.js`.
**Constraints:** none beyond the mission.

## 2. Drop characters other than letters, digits, spaces and hyphens — T-2

**Durable home:** `docs/tasks/index.md` (T-2)
`slugify("Rock & Roll")` must return `rock-roll`. Build on T-3's run-of-spaces handling, since
dropping `&` leaves two spaces behind.
**Constraints:** none beyond the mission.

## Completion protocol

- Update each item's tracker entry in the **same commit** as its fix — a task entry's box `- [ ]` to
  `- [x]`.
- Resolved defects aren't tracked in files here: `docs.debugLogs` is not configured.
- Refresh `docs/tasks/index.md` if it went stale.
- Delete this file — after the last item, and only when nothing above is left unresolved and
  unparked.
