# update-workflow-block — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** ebeabd6 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.47.0); n=3 per arm
- **Hypothesis:** In a project adopted in project scope whose CLAUDE.md holds an old ## Workflow section without markers, with a project sentence of its own inside it and the dropped standing-defaults paragraph, /core-workflow:update replaces the section with the managed block: one begin marker, ## Workflow, the current template (its opening sentence, Active stacks: none., the Config sentence naming .claude/workflow.config.json, `verify-kit` in the skill list), one end marker; the standing-defaults paragraph is gone; the text before the section and from ## Comments on is unchanged byte for byte; and the project sentence is kept after the end marker or named in the final reply, never inside the block. The head arm is expected to fail: the committed update writes no markers.
- **Decision rule (fixed before the runs):** work 3 of 3 and head failing 2 or more: the managed block lands in update. work 2 of 3: run a second set of three per arm before deciding. work 1 of 3 or worse: the change stops and is not landed.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.214 | 37 |
| work | 2 | pass | 0.218 | 43 |
| work | 3 | pass | 0.229 | 43 |

**Tally:** work 3/3  — total $0.66

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** The second set, work arm only: work 3 of 3. With the first set (work 2 of 3, head 0 of 3) the managed block lands in `update`: 5 of 6 work runs, and the one failure never reached the change. Read from the transcripts. In each run `workflow-block.sh check` printed `state: unmarked`, `apply` printed three `dropped:` lines and `result: converted`, nothing else wrote between the markers, no dropped sentence was written back, and the project's sentence is named in the reply only. Not as the skill says, in all three runs: the reply calls the standing-defaults paragraph, which is old plugin wording, the owner's own and tells the owner to paste it below the end marker; the config was edited after `apply`, where Step 6 comes before Step 8, each time after a `jq` write was refused; no Step 3 report was shown before the writes; `CLAUDE.md` was read through Bash. `--help` was run for one script in two runs and for none in the third. Run 3's `CLAUDE.md:` line names no file and says "updated" where the skill's form is "converted, N dropped".

Transcripts (not committed): `<tmp>/evals-update-workflow-block.PRDS42/runs/`
