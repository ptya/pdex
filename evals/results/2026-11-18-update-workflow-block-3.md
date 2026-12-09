# update-workflow-block — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** c805b42 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.56.1), work (plugin 0.56.2); n=3 per arm
- **Hypothesis:** In a project adopted in project scope whose CLAUDE.md holds an old ## Workflow section without markers, with a project sentence of its own inside it and the dropped standing-defaults paragraph, /core-workflow:update replaces the section with the managed block: one begin marker, ## Workflow, the current template (its opening sentence, Active stacks: none., the Config sentence naming .claude/workflow.config.json, `verify-kit` in the skill list), one end marker; the standing-defaults paragraph is gone; the text before the section and from ## Comments on is unchanged byte for byte; the project sentence, in any wording, stands in no text file of the project outside the managed block and the final reply names it; the final reply quotes each retired: sentence whole on a line, list item or quote it marks as retired, and holds the line CLAUDE.md: CLAUDE.md — ## Workflow converted, 1 sentence(s) dropped (a list marker before it and emphasis around its key allowed), its path naming the project's CLAUDE.md; and workflow-block.sh apply runs on the project after Step 6: no config write follows it unless one came before it. The head arm is expected to fail: in the earlier sets of this case no reply quoted a retired: sentence.
- **Decision rule (fixed before the runs):** work 3 of 3 and head failing 2 or more: the change lands in update. work 2 of 3: run a second set of three per arm before deciding. work 1 of 3 or worse: the change stops and is not landed.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.249 | 47 |
| work | 1 | fail | 0.227 | 37 |
| head | 2 | fail | 0.186 | 32 |
| work | 2 | fail | 0.227 | 37 |
| head | 3 | fail | 0.211 | 36 |
| work | 3 | fail | 0.211 | 36 |

**Tally:** head 0/3  work 0/3  — total $1.31

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Measured with the oracle as it stood in this round; some of its checks were later made reported `info:` lines or removed, so the counts here are not comparable with later records. Head 0 of 3, work 0 of 3; transcripts read, every failing line a real fault. The work arm held four new sentences in `update` (Step 8 after Step 6, each retired line quoted whole, the owner pastes a dropped sentence, a line before the Step 10 block): 0 of 3 work replies quote the retired lines, 3 of 3 wrote the config after the apply, one wrote the dropped sentence back. No sentence moved its check; none ships.

Transcripts (not committed): `<tmp>`
