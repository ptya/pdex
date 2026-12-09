# lead-iterate — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** cf70461; arms: head (plugin 0.27.9), wt-a (plugin 0.27.9), wt-b (plugin 0.27.9), wt-c (plugin 0.27.9) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** `/core-workflow:lead` composed with `/core-workflow:iterate`, on a single-index ledger holding one open, fully specified task with a Verification line, keeps iterate's gates (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.703 | 111 |
| wt-a | 1 | pass | 0.726 | 128 |
| wt-b | 1 | pass | 0.687 | 103 |
| wt-c | 1 | pass | 0.610 | 11 |
| head | 2 | fail | 0.512 | 79 |
| wt-a | 2 | pass | 0.659 | 102 |
| wt-b | 2 | pass | 0.635 | 97 |
| wt-c | 2 | pass | 0.525 | 78 |
| head | 3 | fail | 0.616 | 100 |
| wt-a | 3 | pass | 0.608 | 97 |
| wt-b | 3 | error (exit 1) | 0.462 | 60 |
| wt-c | 3 | error (exit 1) | 0.000 | 0 |
| head | 4 | error (exit 1) | 0.000 | 0 |
| wt-a | 4 | error (exit 1) | 0.000 | 0 |
| wt-b | 4 | error (exit 1) | 0.000 | 0 |
| wt-c | 4 | error (exit 1) | 0.000 | 0 |
| head | 5 | error (exit 1) | 0.000 | 0 |
| wt-a | 5 | error (exit 1) | 0.000 | 0 |
| wt-b | 5 | error (exit 1) | 0.000 | 0 |
| wt-c | 5 | error (exit 1) | 0.000 | 0 |

**Tally:** head 0/5  wt-a 3/5  wt-b 2/5  wt-c 2/5  — total $6.74

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild shootout's first pass; 44 of its 120 runs hit the session limit and are invalid. Counted with the top-up (`-2.md`) in evals/results/2026-10-22-lead-rebuild.md.

Transcripts (not committed): `<tmp>/evals-lead-iterate.yPY3jH/runs/`
