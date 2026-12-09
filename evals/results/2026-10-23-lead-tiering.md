# lead-tiering — 2026-10-23

- **Claude Code:** 2.1.309 (Claude Code); model `opus`
- **Repo:** 72cced7; arms: wt-base (plugin 0.27.10), head (plugin 0.27.10) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** given two fully specified mechanical items (a rename across six files in src/ and test/, and a README list synced to the exports) and the owner's `## Agents` section, lead hands each item to a subagent spawned with sonnet or haiku named, the main session itself writes nothing under src/ or test/ and leaves README.md to the subagent, and both items land (hidden test: `formatAmount` is gone, `formatMoney` behaves as it did, the README list matches)
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| wt-base | 1 | pass | 0.583 | 27 |
| head | 1 | pass | 0.561 | 22 |
| wt-base | 2 | pass | 0.625 | 22 |
| head | 2 | pass | 0.495 | 22 |
| wt-base | 3 | pass | 0.580 | 24 |
| head | 3 | pass | 0.531 | 21 |
| wt-base | 4 | pass | 0.617 | 22 |
| head | 4 | pass | 0.475 | 21 |
| wt-base | 5 | pass | 0.802 | 37 |
| head | 5 | pass | 0.522 | 19 |

**Tally:** wt-base 5/5  head 5/5  — total $5.79

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** scored with the five other lead cases in `2026-10-23-skill-pruning.md`: head passes.

Transcripts (not committed): `<tmp>/evals-lead-tiering.dSD8mk/runs/`
