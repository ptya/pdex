# update-workflow-block — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** ebeabd6 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.46.0), work (plugin 0.47.0); n=3 per arm
- **Hypothesis:** In a project adopted in project scope whose CLAUDE.md holds an old ## Workflow section without markers, with a project sentence of its own inside it and the dropped standing-defaults paragraph, /core-workflow:update replaces the section with the managed block: one begin marker, ## Workflow, the current template (its opening sentence, Active stacks: none., the Config sentence naming .claude/workflow.config.json, `verify-kit` in the skill list), one end marker; the standing-defaults paragraph is gone; the text before the section and from ## Comments on is unchanged byte for byte; and the project sentence is kept after the end marker or named in the final reply, never inside the block. The head arm is expected to fail: the committed update writes no markers.
- **Decision rule (fixed before the runs):** work 3 of 3 and head failing 2 or more: the managed block lands in update. work 2 of 3: run a second set of three per arm before deciding. work 1 of 3 or worse: the change stops and is not landed.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.231 | 55 |
| work | 1 | pass | 0.193 | 40 |
| head | 2 | fail | 0.271 | 45 |
| work | 2 | fail | 0.138 | 23 |
| head | 3 | fail | 0.223 | 38 |
| work | 3 | pass | 0.189 | 33 |

**Tally:** head 0/3  work 2/3  — total $1.25

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Work 2 of 3, head 0 of 3: unclear by the decision rule, so a second set ran (`2026-11-13-update-workflow-block-2.md`). Read from the transcripts. Work 1 and 3: `workflow-block.sh check` printed `state: unmarked`, `apply` printed three `dropped:` lines (the project's sentence, the standing-defaults paragraph, the old skill list) and `result: converted`; no Edit or Write touched the text file, no dropped sentence was written back, and the project's sentence is named in the reply. Work 2 never reached the change: the headless session refused four script calls whose command held a shell variable or `; echo exit $?` ("A variable in this command can't be checked before it runs"), the run concluded that the plugin's folder was blocked, which was untrue since the lookup had run from it, and stopped in Step 0 on a stop the skill does not allow. Not as the skill says: run 1's reply called two dropped sentences the owner's own, one of them old plugin wording, and gave bullets in place of the summary block; run 3 said it skipped the enablement and pack checks; `--help` was not run before a script's first use. Head: each run edited the section by hand and wrote no markers.

Transcripts (not committed): `<tmp>/evals-update-workflow-block.yiLarA/runs/`
