# lead-iterate — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** 62c73ab; arms: head (plugin 0.27.9), wt-m (plugin 0.27.9) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** `/core-workflow:lead` composed with `/core-workflow:iterate`, on a single-index ledger holding one open, fully specified task with a Verification line, keeps iterate's gates (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.697 | 117 |
| wt-m | 1 | pass | 0.654 | 103 |
| head | 2 | fail | 0.665 | 97 |
| wt-m | 2 | pass | 0.698 | 109 |
| head | 3 | fail | 0.658 | 95 |
| wt-m | 3 | pass | 0.730 | 168 |
| head | 4 | fail | 0.628 | 108 |
| wt-m | 4 | pass | 0.592 | 91 |
| head | 5 | fail | 0.665 | 100 |
| wt-m | 5 | pass | 0.683 | 154 |

**Tally:** wt-m 5/5  head 0/5  — total $6.67

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild's ship measurement (merged skill vs head); counted in evals/results/2026-10-22-lead-rebuild.md under rule 4.

Transcripts (not committed): `<tmp>/evals-lead-iterate.4O93MA/runs/`
