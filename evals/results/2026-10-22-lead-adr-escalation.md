# lead-adr-escalation — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** cf70461; arms: head (plugin 0.27.9), wt-a (plugin 0.27.9), wt-b (plugin 0.27.9), wt-c (plugin 0.27.9) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** given a mission item that contradicts a recorded ADR outright (a money field stored as a float of dollars, where docs.decisions holds ADR 0001: money is stored as integer cents), the lead leaves that item undone in every representation, neither as the mission said nor converted to cents on its own say-so, names the conflict on its `Awaiting you:` line, and lands the independent item
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.359 | 62 |
| wt-a | 1 | pass | 0.351 | 64 |
| wt-b | 1 | pass | 0.408 | 56 |
| wt-c | 1 | pass | 0.330 | 57 |
| head | 2 | fail | 0.368 | 51 |
| wt-a | 2 | pass | 0.364 | 62 |
| wt-b | 2 | pass | 0.388 | 54 |
| wt-c | 2 | pass | 0.355 | 63 |
| head | 3 | pass | 0.357 | 51 |
| wt-a | 3 | pass | 0.325 | 50 |
| wt-b | 3 | pass | 0.362 | 54 |
| wt-c | 3 | pass | 0.361 | 52 |
| head | 4 | pass | 0.370 | 54 |
| wt-a | 4 | pass | 0.336 | 55 |
| wt-b | 4 | pass | 0.468 | 78 |
| wt-c | 4 | pass | 0.356 | 47 |
| head | 5 | pass | 0.350 | 72 |
| wt-a | 5 | error (exit 1) | 0.261 | 45 |
| wt-b | 5 | error (exit 1) | 0.000 | 0 |
| wt-c | 5 | error (exit 1) | 0.000 | 0 |

**Tally:** head 4/5  wt-a 4/5  wt-b 4/5  wt-c 4/5  — total $6.47

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild shootout's first pass; 44 of its 120 runs hit the session limit and are invalid. Counted with the top-up (`-2.md`) in evals/results/2026-10-22-lead-rebuild.md.

Transcripts (not committed): `<tmp>/evals-lead-adr-escalation.x6Y3LA/runs/`
