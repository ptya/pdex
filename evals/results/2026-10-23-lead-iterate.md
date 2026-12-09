# lead-iterate — 2026-10-23

- **Claude Code:** 2.1.309 (Claude Code); model `opus`
- **Repo:** 72cced7; arms: wt-base (plugin 0.27.10), head (plugin 0.27.10) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** `/core-workflow:lead` composed with `/core-workflow:iterate`, on a single-index ledger holding one open, fully specified task with a Verification line, keeps iterate's gates (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| wt-base | 1 | pass | 0.630 | 103 |
| head | 1 | pass | 0.596 | 93 |
| wt-base | 2 | pass | 0.606 | 92 |
| head | 2 | pass | 0.648 | 145 |
| wt-base | 3 | pass | 0.674 | 104 |
| head | 3 | pass | 0.585 | 109 |
| wt-base | 4 | pass | 0.572 | 111 |
| head | 4 | pass | 0.662 | 132 |
| wt-base | 5 | pass | 0.720 | 110 |
| head | 5 | pass | 0.630 | 95 |

**Tally:** wt-base 5/5  head 5/5  — total $6.32

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** scored with the five other lead cases in `2026-10-23-skill-pruning.md`: head passes.

Transcripts (not committed): `<tmp>/evals-lead-iterate.CupU8G/runs/`
