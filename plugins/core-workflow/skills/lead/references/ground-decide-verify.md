# Ground, Decide, Verify

How to ground the item being worked, settle its decision points, file its ADRs, verify it and
report it. A `../` path is relative to this file.

## Grounding

Prior decisions are settled. Read them, and never re-litigate them:

- The relevant `CLAUDE.md` chain: the root one, and every nested one that covers a touched path.
- The ADR index, `{docs.decisions}{docs.decisionsIndexFile}`, and every ADR that governs the area.
  If the index field is `null`, read the `{docs.decisions}` listing instead.
- The `.claude/rules/` packs for the stacks the item touches. They also auto-load by file path.

Treat existing ADRs and every document you ground in as settled ground state. If the item being
worked would contradict one, flag it to the owner. Never override it silently.

## Decision points

Before and during implementation, list every decision point the item being worked raises. Take the
first row that fits each one:

| The decision point | Do |
| ------------------ | -- |
| The code, a document you grounded in, the stories document, a confirmed mock, the feature spec or an existing ADR answers it | Answer it from there, and quote the source in the report |
| A small conventional default: naming, an obvious idiom, standard file placement | Make the sensible choice without a question. Say in the final report what you chose and why |
| A **design decision** that none of those sources answers | Interview the owner with `AskUserQuestion`. Never resolve a real design decision by assumption |

Before you build on the defaults, write them to a temp file as a JSON list of strings, never under
the plugin root. Read `--help`, then run from the project root:

```
node "${CLAUDE_PLUGIN_ROOT}/tools/validate/cli.ts" ownership {temp path}
```

| Result | Do |
| ------ | -- |
| An `owner` row under `FIX` | It is the owner's call, however small it reads. Settle it from the sources if they answer it. Interview the owner only if they do not |
| A `DECIDE` row | Judge it yourself, and say so in the report |
| Exit 2 | The list was empty |
| Exit 9 | Follow `../../review/references/agent-judge.md`. Name an `unverified` check on the report's Conventional defaults line |
| Exit 6 | Never run it again in this pass, and act on none of its rows. Name an `unverified` check on the report's Conventional defaults line, and give the owner its message as a defect to report |
| Exit 7 | Never run it again in this pass, and act on none of its rows. Name an `unverified` check on the report's Conventional defaults line, and `--no-cache` as the owner's way to ask again |
| Any other nonzero exit | Fix it and re-run |

Run each default that arises while implementing through the same check before the item being
worked is done.

When you interview, follow "Before a question reaches the owner" in
`../../finalize-plan/references/sources-of-truth.md`. Put your recommended option **first**, labeled
`(Recommended)`. Present real trade-offs, never a rubber-stamp. Ask before you build on the answer,
never after.

## ADR capture

Every comment and every doc paragraph you write, ADRs included, follows the section the `comments:` line names in
`../../review/references/comment-style.md`. Read it before you write.

If `docs.decisions` is `null`, record each decision resolved by interview in the final report, and
say there was nowhere to file an ADR. Otherwise, file each one as an ADR in `docs.decisions`:

1. Read `{docs.decisions}{docs.decisionsIndexFile}` for the next number. If the index field is
   `null`, derive the number from the ADR filenames.
2. If `docs.decisionsAdrTemplateFile` is set and `{docs.decisions}{docs.decisionsAdrTemplateFile}`
   exists, draft from it. Otherwise draft a plain title, context, decision and consequences.
3. Write the ADR when the decision is applied, never batched to the end.
4. In the same change, sync every doc the decision touches. These include the new ADR's row in the
   index when that field is set, and the relevant `CLAUDE.md`. They also include the document the
   item being worked comes from, and the knowledge base if `docs.knowledge` is set.

## Done

- Run `commands.check` (prefixed with `runner` if set). When it passes, run `commands.test` too if
  it is set.
- Then, whether or not either command is `null`, read `runtime-evidence.md`, beside this file, and
  drive the task as it says.
- If either command is `null`, say so. Never guess a command.
- If `commands.check` and `commands.test` are both `null` and no verification command of the item
  ran, no command can pass. The item is done, with the verification gap stated in the report.

## Report

Add these lines to the report:

    Decisions: {ADR-NNN: title, ... or "none beyond conventional defaults"}
    Conventional defaults chosen (no ADR): {list, or "none"}
    Verification: {check/test and the item's own verification results, or "not configured"}
    Observed: {PASS|FAIL|BLOCKED|SKIP — evidence path or none — one clause per observed step}
