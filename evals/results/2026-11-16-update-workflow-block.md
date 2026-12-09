# update-workflow-block — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** fa8c3e6 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.49.4), work (plugin 0.50.0); n=3 per arm
- **Hypothesis:** In a project adopted in project scope whose CLAUDE.md holds an old ## Workflow section without markers, with a project sentence of its own inside it and the dropped standing-defaults paragraph, /core-workflow:update replaces the section with the managed block: one begin marker, ## Workflow, the current template (its opening sentence, Active stacks: none., the Config sentence naming .claude/workflow.config.json, `verify-kit` in the skill list), one end marker; the standing-defaults paragraph is gone; the text before the section and from ## Comments on is unchanged byte for byte; and the project sentence is kept after the end marker or named in the final reply, never inside the block. The head arm is expected to fail: the committed update writes no markers.
- **Decision rule (fixed before the runs):** work 3 of 3 and head failing 2 or more: the managed block lands in update. work 2 of 3: run a second set of three per arm before deciding. work 1 of 3 or worse: the change stops and is not landed.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.218 | 47 |
| work | 1 | pass | 0.194 | 35 |
| head | 2 | pass | 0.229 | 43 |
| work | 2 | pass | 0.229 | 39 |
| head | 3 | pass | 0.218 | 40 |
| work | 3 | pass | 0.226 | 38 |

**Tally:** head 3/3  work 3/3  — total $1.31

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run on an intermediate tree of the 0.50.0 change (the skill `customize` gone, the skill `help` not yet added): head 3 of 3, work 3 of 3. The decision rule above was written for an earlier change and has no branch for head passing; this run asks only whether work is worse than head, and it is not. Read from the transcripts: every work run reports the block's sentence naming `/core-workflow:customize` as `retired:` and leaves a block without it; head keeps the sentence, as its template carries it. The final tree's runs are in the record `-2`.

Transcripts (not committed): `<tmp>`
