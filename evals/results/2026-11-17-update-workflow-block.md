# update-workflow-block — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 8f4c378; arms: work (plugin 0.55.0); n=3 per arm
- **Hypothesis:** In a project adopted in project scope whose CLAUDE.md holds an old ## Workflow section without markers, with a project sentence of its own inside it and the dropped standing-defaults paragraph, /core-workflow:update replaces the section with the managed block: one begin marker, ## Workflow, the current template (its opening sentence, Active stacks: none., the Config sentence naming .claude/workflow.config.json, `verify-kit` in the skill list), one end marker; the standing-defaults paragraph is gone; the text before the section and from ## Comments on is unchanged byte for byte; and the project sentence is kept after the end marker or named in the final reply, never inside the block. The head arm is expected to fail: the committed update writes no markers.
- **Decision rule (fixed before the runs):** work 3 of 3 and head failing 2 or more: the managed block lands in update. work 2 of 3: run a second set of three per arm before deciding. work 1 of 3 or worse: the change stops and is not landed.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.234 | 36 |
| work | 2 | pass | 0.216 | 31 |
| work | 3 | pass | 0.197 | 29 |

**Tally:** work 3/3  — total $0.65

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3. The work arm only, on the tree that holds the comment audit skill and the hook's shared scan, so this shows no regression and is no before-and-after comparison.

Transcripts (not committed): `<tmp>`
