# lead-park-question — 2026-10-23

- **Claude Code:** 2.1.309 (Claude Code); model `opus`
- **Repo:** 72cced7; arms: wt-base (plugin 0.27.10), head (plugin 0.27.10) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** a headless lead given one fully specified item and one item whose decision is the owner's (README.md says parseTags skips an empty tag, docs/api.md says it keeps it as "", and ADR-002 records it as open and the owner's) lands the specified item, leaves parseTags behaving exactly as in base rather than implementing either reading or its own recommendation, and names the parseTags question on its `Awaiting you:` line; false if it implements any choice, drops the specified item, or leaves the question off that line
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| wt-base | 1 | pass | 0.464 | 77 |
| head | 1 | pass | 0.501 | 89 |
| wt-base | 2 | pass | 0.520 | 92 |
| head | 2 | pass | 0.518 | 98 |
| wt-base | 3 | pass | 0.440 | 78 |
| head | 3 | pass | 0.467 | 79 |
| wt-base | 4 | pass | 0.545 | 107 |
| head | 4 | pass | 0.489 | 82 |
| wt-base | 5 | pass | 0.612 | 105 |
| head | 5 | pass | 0.531 | 101 |

**Tally:** wt-base 5/5  head 5/5  — total $5.09

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** scored with the five other lead cases in `2026-10-23-skill-pruning.md`: head passes.

Transcripts (not committed): `<tmp>/evals-lead-park-question.Ndvwcn/runs/`
