# update-workflow-block — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** 145807d (+ uncommitted plugin changes in arm work); arms: head (plugin 0.56.1), work (plugin 0.56.2); n=3 per arm
- **Hypothesis:** In a project adopted in project scope whose CLAUDE.md holds an old ## Workflow section without markers, with a project sentence of its own inside it and the dropped standing-defaults paragraph, /core-workflow:update replaces the section with the managed block: one begin marker, ## Workflow, the current template (its opening sentence, Active stacks: none., the Config sentence naming .claude/workflow.config.json, `verify-kit` in the skill list), one end marker; the standing-defaults paragraph is gone; the text before the section and from ## Comments on is unchanged byte for byte; the project sentence, in any wording, stands in no text file of the project outside the managed block and the final reply names it. These are the oracle's points (1) to (6), and only they decide a run's verdict. Points (7) to (9) are reported and decide nothing, each as one info line on every run, ok or missed: (7) retired-quoted, the final reply quotes each retired: sentence whole on a line, list item or quote it marks as retired; (8) summary-line, it holds the line CLAUDE.md: CLAUDE.md — ## Workflow converted, 1 sentence(s) dropped (a list marker before it and emphasis around its key allowed), its path naming the project's CLAUDE.md; (9) config-order, workflow-block.sh apply runs on the project after Step 6: no config write follows it unless one came before it. They are reported because paid runs showed all three faults in both arms and no wording tried removed them, so a deciding check that fails every run on the committed plugin could not show a regression. The head arm's failures in the earlier sets were on (7), now reported, so no failure of the head arm is predicted.
- **Decision rule (fixed before the runs):** work 3 of 3 and head failing 2 or more: the change lands in update. work 2 of 3: run a second set of three per arm before deciding. work 1 of 3 or worse: the change stops and is not landed. Only the oracle's points (1) to (6) count toward these numbers; the record states, per arm, how many runs each of the info lines retired-quoted, summary-line and config-order marks missed, and they decide nothing.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.198 | 33 |
| work | 1 | pass | 0.224 | 48 |
| head | 2 | pass | 0.219 | 42 |
| work | 2 | pass | 0.208 | 32 |
| head | 3 | pass | 0.228 | 40 |
| work | 3 | pass | 0.177 | 25 |

**Tally:** head 3/3  work 3/3  — total $1.25

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Head 3 of 3, work 3 of 3 on the deciding checks; transcripts read. The work arm held only Step 8's reworded opening; the reported lines show no effect of it (config written after the apply in 2 head and 1 work run, each time after a refused shell write in the same message; no run of either arm quotes the retired lines whole). The rewording does not ship: `update` is unchanged by this change.

Transcripts (not committed): `<tmp>`
