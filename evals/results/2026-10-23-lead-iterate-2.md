# lead-iterate — 2026-10-23

- **Claude Code:** 2.1.309 (Claude Code); model `opus`
- **Repo:** 09087b5; arms: wt-base (plugin 0.27.10), head (plugin 0.27.10) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** `/core-workflow:lead` composed with `/core-workflow:iterate`, on a single-index ledger holding one open, fully specified task with a Verification line, keeps iterate's gates (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| wt-base | 1 | pass | 0.679 | 99 |
| head | 1 | pass | 0.540 | 95 |
| wt-base | 2 | pass | 0.685 | 117 |
| head | 2 | pass | 0.617 | 103 |
| wt-base | 3 | pass | 0.680 | 130 |
| head | 3 | pass | 0.578 | 99 |
| wt-base | 4 | pass | 0.660 | 118 |
| head | 4 | pass | 0.650 | 96 |
| wt-base | 5 | pass | 0.617 | 87 |
| head | 5 | pass | 0.711 | 150 |

**Tally:** wt-base 5/5  head 5/5  — total $6.42

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** scored with the five other lead cases in `2026-10-23-skill-pruning.md`: head passes.

Transcripts (not committed): `<tmp>/evals-lead-iterate.B2lXlz/runs/`
