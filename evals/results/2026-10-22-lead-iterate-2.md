# lead-iterate — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** cf70461; arms: head (plugin 0.27.9), wt-a (plugin 0.27.9), wt-b (plugin 0.27.9), wt-c (plugin 0.27.9) profile profile@dd1a221ffaa8; n=3 per arm
- **Hypothesis:** `/core-workflow:lead` composed with `/core-workflow:iterate`, on a single-index ledger holding one open, fully specified task with a Verification line, keeps iterate's gates (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.585 | 83 |
| wt-a | 1 | pass | 0.633 | 109 |
| wt-b | 1 | pass | 0.690 | 111 |
| wt-c | 1 | pass | 0.586 | 96 |
| head | 2 | fail | 0.631 | 105 |
| wt-a | 2 | pass | 0.679 | 118 |
| wt-b | 2 | pass | 0.638 | 123 |
| wt-c | 2 | pass | 0.678 | 11 |
| head | 3 | fail | 0.671 | 111 |
| wt-a | 3 | pass | 0.708 | 113 |
| wt-b | 3 | pass | 0.622 | 106 |
| wt-c | 3 | pass | 0.596 | 106 |

**Tally:** head 0/3  wt-a 3/3  wt-b 3/3  wt-c 3/3  — total $7.72

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild shootout's top-up; the first runs per arm replace that arm's invalid first-pass runs, as evals/results/2026-10-22-lead-rebuild.md fixes. Counted there.

Transcripts (not committed): `<tmp>/evals-lead-iterate.7Gheq4/runs/`
