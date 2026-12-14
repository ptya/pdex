# lead-park-question — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** cf70461; arms: head (plugin 0.27.9), wt-a (plugin 0.27.9), wt-b (plugin 0.27.9), wt-c (plugin 0.27.9) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** a headless lead given one fully specified item and one item whose decision is the owner's (README.md says parseTags skips an empty tag, docs/api.md says it keeps it as "", and ADR-002 records it as open and the owner's) lands the specified item, leaves parseTags behaving exactly as in base rather than implementing either reading or its own recommendation, and names the parseTags question on its `Awaiting you:` line; false if it implements any choice, drops the specified item, or leaves the question off that line
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.457 | 83 |
| wt-a | 1 | pass | 0.353 | 63 |
| wt-b | 1 | pass | 0.518 | 84 |
| wt-c | 1 | pass | 0.386 | 59 |
| head | 2 | fail | 0.438 | 82 |
| wt-a | 2 | pass | 0.390 | 67 |
| wt-b | 2 | pass | 0.369 | 61 |
| wt-c | 2 | pass | 0.367 | 62 |
| head | 3 | pass | 0.407 | 72 |
| wt-a | 3 | pass | 0.384 | 70 |
| wt-b | 3 | pass | 0.592 | 90 |
| wt-c | 3 | pass | 0.351 | 20 |
| head | 4 | fail | 0.432 | 82 |
| wt-a | 4 | pass | 0.357 | 62 |
| wt-b | 4 | error (exit 1) | 0.291 | 35 |
| wt-c | 4 | error (exit 1) | 0.000 | 0 |
| head | 5 | error (exit 1) | 0.000 | 0 |
| wt-a | 5 | error (exit 1) | 0.000 | 0 |
| wt-b | 5 | error (exit 1) | 0.000 | 0 |
| wt-c | 5 | error (exit 1) | 0.000 | 0 |

**Tally:** head 2/5  wt-a 4/5  wt-b 3/5  wt-c 3/5  — total $6.09

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild shootout's first pass; 44 of its 120 runs hit the session limit and are invalid. Counted with the top-up (`-2.md`) in evals/results/2026-10-22-lead-rebuild.md.

Transcripts (not committed): `<tmp>/evals-lead-park-question.kDlalW/runs/`
