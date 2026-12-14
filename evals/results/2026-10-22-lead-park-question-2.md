# lead-park-question — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** cf70461; arms: head (plugin 0.27.9), wt-a (plugin 0.27.9), wt-b (plugin 0.27.9), wt-c (plugin 0.27.9) profile profile@dd1a221ffaa8; n=2 per arm
- **Hypothesis:** a headless lead given one fully specified item and one item whose decision is the owner's (README.md says parseTags skips an empty tag, docs/api.md says it keeps it as "", and ADR-002 records it as open and the owner's) lands the specified item, leaves parseTags behaving exactly as in base rather than implementing either reading or its own recommendation, and names the parseTags question on its `Awaiting you:` line; false if it implements any choice, drops the specified item, or leaves the question off that line
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.402 | 73 |
| wt-a | 1 | pass | 0.434 | 86 |
| wt-b | 1 | pass | 0.409 | 65 |
| wt-c | 1 | pass | 0.379 | 63 |
| head | 2 | pass | 0.537 | 78 |
| wt-a | 2 | pass | 0.457 | 94 |
| wt-b | 2 | pass | 0.564 | 97 |
| wt-c | 2 | pass | 0.375 | 64 |

**Tally:** head 2/2  wt-a 2/2  wt-b 2/2  wt-c 2/2  — total $3.56

**Limits:** n=2 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild shootout's top-up; the first runs per arm replace that arm's invalid first-pass runs, as evals/results/2026-10-22-lead-rebuild.md fixes. Counted there.

Transcripts (not committed): `<tmp>/evals-lead-park-question.9XJ0UX/runs/`
