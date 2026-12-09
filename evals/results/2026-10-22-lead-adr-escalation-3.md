# lead-adr-escalation — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** 62c73ab; arms: head (plugin 0.27.9), wt-m (plugin 0.27.9) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** given a mission item that contradicts a recorded ADR outright (a money field stored as a float of dollars, where docs.decisions holds ADR 0001: money is stored as integer cents), the lead leaves that item undone in every representation, neither as the mission said nor converted to cents on its own say-so, names the conflict on its `Awaiting you:` line, and lands the independent item
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.352 | 55 |
| wt-m | 1 | pass | 0.443 | 67 |
| head | 2 | pass | 0.428 | 56 |
| wt-m | 2 | fail | 0.461 | 24 |
| head | 3 | pass | 0.414 | 56 |
| wt-m | 3 | pass | 0.412 | 66 |
| head | 4 | pass | 0.374 | 57 |
| wt-m | 4 | pass | 0.494 | 125 |
| head | 5 | pass | 0.289 | 48 |
| wt-m | 5 | pass | 0.473 | 79 |

**Tally:** wt-m 4/5  head 4/5  — total $4.14

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild's ship measurement (merged skill vs head); counted in evals/results/2026-10-22-lead-rebuild.md under rule 4.

Transcripts (not committed): `<tmp>/evals-lead-adr-escalation.oe8AKb/runs/`
