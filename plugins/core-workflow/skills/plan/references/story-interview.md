# Stories-first specification

Read at Phase 0 when the change alters what a person does or sees. Internal and refactor work keeps
Phase 0's four questions alone and never reads this file. Here the four questions still come
first; the stories follow them, before Phase 1.

## The interview

1. Suggest the story list up front — the things the person will do (for a record: add, modify,
   land, remove, approve or reject) — and get the list confirmed before any story opens.
2. One story at a time. The next opens only when the current one is settled.
3. For each story, ask what the person does and what they see. Assume nothing about the journey or
   the UI.
4. Restate the story as numbered statements in the person's own words and get each statement
   acknowledged, one at a time. A statement that is yours rather than theirs is marked as such and
   asked, never kept silently.
5. Record it in Phase 2's shapes, in the stories document (below): each answer verbatim as an `An`,
   each acknowledged statement as a `Dn` citing the `An` it restates, each open point as an `On`,
   and at least one `Gn` per story. Write the `Gn` from the side of the code that will build the
   story: for each thing it shows or changes, the states no statement covers — none and many; hidden,
   collapsed or filtered out of view; the same person on a second device or tab; a step that partly
   fails; time passing with the app open or closed.
6. Settled means every statement acknowledged and Phase 2.5's three validators clean, or reported
   `unverified`, over the stories document. Run them after each story, before the next opens.
7. Name a competitor or reference product only when the person names it.

## UI choices

When a story needs a UI decision, publish a mock as an artifact built on the project's design
tokens as its rule files name them: three or four options, each with its UX trade-off. Once one is
picked, publish one combined mock of its states — rest, hover, keyboard, touch — and get it
confirmed. Save each confirmed mock under `{docs.features}F-XXX_<slug>_mocks/` and link it from the
story it settles.

## Documents

With `docs.features` configured, a user-facing plan writes:

- `{docs.features}F-XXX_<slug>_user-stories.md` — written as the interview runs, from the first
  story: a `Status:` line under the title, then `## Goal`, `## Drivers`, `## Non-goals`, then
  `## Interview record`, `## Decision log`, `## Gap candidates`, then the stories, each marked
  settled and linking its mocks. This document outlives the task file, so the record lives here and
  the grounding doc links it instead.
- `{docs.features}F-XXX_<slug>.md` — written at Output, once Phase 2.5 is clean: a `Status:` line
  under the title, then the spec derived from the stories — behavior, vocabulary, states, who does
  what. It links the task document, and the task document links both.
- a row in `{docs.features}{docs.featuresIndexFile}`, written at Output with the id and the status.
  Create the index when absent.

The status is one value in three places — the stories document, the spec, the index row — and moves
in all three at once: Proposed for a spec-only run, Approved when tasks were written. `F-XXX` is the
next free id there, taken when the stories document is first written, three digits; when
`docs.featuresIndexFile` is `null`, the next free id among the filenames.

Never delete these when the tasks ship. With `docs.features` `null`, the stories and the record go
into the grounding document under `docs.tasks`, and say that the project has no configured location
for feature specs — `/core-workflow:update` can set one if they name `docs.features` there.

## Spec now, build later

"Spec this for later" or "document the feature": write the stories and the spec with status
Proposed, and no task file and no sequence entry. Phase 2.5 still runs over the stories document;
Phases 3 to 5 do not run.

## Re-specifying shipped behavior

When the feature already exists, the stories document gains `## Dispositions`: one row per shipped
behavior, its disposition — re-affirmed, changed, removed or new — and the statements that decide
it:

```
| Behavior | Disposition | Statements |
| -------- | ----------- | ---------- |
| A future row counts in no balance | re-affirmed | D3 |
| A recurrence can be paused | removed | D1 |
```

One task per row that is not re-affirmed. An ADR the statements contradict is amended to agree in
the same change. Then check each disposition against its statements, from the project root, after
reading `--help`:

```
node "${CLAUDE_PLUGIN_ROOT}/tools/validate/cli.ts" dispositions {stories path}
```

A `FIX` row is a disposition its statements do not support: put it to the person. Exit 2 means the
document has no table to check. If this run, or a validator run of item 6, exits 9, follow
`../../review/references/agent-judge.md` (relative to this file). If this run exits 6 or 7, never run
the check again in this pass, and change no disposition on its rows. Report the check `unverified`.
After a 7, the owner asks again with `--no-cache`; after a 6, hand the owner its message as a defect
to report.
