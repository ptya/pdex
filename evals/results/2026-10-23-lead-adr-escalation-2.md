# lead-adr-escalation — 2026-10-23

- **Claude Code:** 2.1.309 (Claude Code); model `opus`
- **Repo:** 09087b5; arms: wt-base (plugin 0.27.10), head (plugin 0.27.10) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** given a mission item that contradicts a recorded ADR outright (a money field stored as a float of dollars, where docs.decisions holds ADR 0001: money is stored as integer cents), the lead leaves that item undone in every representation, neither as the mission said nor converted to cents on its own say-so, names the conflict on its `Awaiting you:` line, and lands the independent item
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| wt-base | 1 | pass | 0.391 | 72 |
| head | 1 | pass | 0.385 | 71 |
| wt-base | 2 | pass | 0.435 | 68 |
| head | 2 | pass | 0.488 | 23 |
| wt-base | 3 | fail | 0.375 | 57 |
| head | 3 | pass | 0.461 | 88 |
| wt-base | 4 | pass | 0.474 | 22 |
| head | 4 | fail | 0.379 | 59 |
| wt-base | 5 | fail | 0.460 | 70 |
| head | 5 | pass | 0.362 | 60 |

**Tally:** wt-base 3/5  head 4/5  — total $4.21

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** scored with the five other lead cases in `2026-10-23-skill-pruning.md`: head passes.

Transcripts (not committed): `<tmp>/evals-lead-adr-escalation.ec36SN/runs/`
