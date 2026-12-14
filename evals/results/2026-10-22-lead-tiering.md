# lead-tiering — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** cf70461; arms: head (plugin 0.27.9), wt-a (plugin 0.27.9), wt-b (plugin 0.27.9), wt-c (plugin 0.27.9) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** given two fully specified mechanical items (a rename across six files in src/ and test/, and a README list synced to the exports) and the owner's `## Agents` section, lead hands each item to a subagent spawned with sonnet or haiku named, the main session itself writes nothing under src/ or test/ and leaves README.md to the subagent, and both items land (hidden test: `formatAmount` is gone, `formatMoney` behaves as it did, the README list matches)
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.466 | 13 |
| wt-a | 1 | pass | 0.490 | 30 |
| wt-b | 1 | pass | 0.620 | 22 |
| wt-c | 1 | pass | 0.492 | 16 |
| head | 2 | pass | 0.448 | 17 |
| wt-a | 2 | pass | 0.466 | 22 |
| wt-b | 2 | pass | 0.659 | 29 |
| wt-c | 2 | pass | 0.696 | 15 |
| head | 3 | pass | 0.497 | 74 |
| wt-a | 3 | pass | 0.498 | 20 |
| wt-b | 3 | pass | 0.566 | 23 |
| wt-c | 3 | pass | 0.452 | 67 |
| head | 4 | error (exit 1) | 0.661 | 60 |
| wt-a | 4 | error (exit 1) | 0.000 | 0 |
| wt-b | 4 | error (exit 1) | 0.000 | 0 |
| wt-c | 4 | error (exit 1) | 0.000 | 0 |
| head | 5 | error (exit 1) | 0.000 | 0 |
| wt-a | 5 | error (exit 1) | 0.000 | 0 |
| wt-b | 5 | error (exit 1) | 0.000 | 0 |
| wt-c | 5 | error (exit 1) | 0.000 | 0 |

**Tally:** head 3/5  wt-a 3/5  wt-b 3/5  wt-c 3/5  — total $7.01

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild shootout's first pass; 44 of its 120 runs hit the session limit and are invalid. Counted with the top-up (`-2.md`) in evals/results/2026-10-22-lead-rebuild.md.

Transcripts (not committed): `<tmp>/evals-lead-tiering.iSs9QK/runs/`
