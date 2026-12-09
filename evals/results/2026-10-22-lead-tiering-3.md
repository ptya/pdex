# lead-tiering — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** 62c73ab; arms: head (plugin 0.27.9), wt-m (plugin 0.27.9) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** given two fully specified mechanical items (a rename across six files in src/ and test/, and a README list synced to the exports) and the owner's `## Agents` section, lead hands each item to a subagent spawned with sonnet or haiku named, the main session itself writes nothing under src/ or test/ and leaves README.md to the subagent, and both items land (hidden test: `formatAmount` is gone, `formatMoney` behaves as it did, the README list matches)
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.529 | 21 |
| wt-m | 1 | pass | 0.628 | 22 |
| head | 2 | pass | 0.380 | 17 |
| wt-m | 2 | pass | 0.519 | 20 |
| head | 3 | pass | 0.441 | 13 |
| wt-m | 3 | pass | 0.557 | 27 |
| head | 4 | pass | 0.392 | 17 |
| wt-m | 4 | pass | 0.570 | 81 |
| head | 5 | pass | 0.458 | 78 |
| wt-m | 5 | pass | 0.615 | 21 |

**Tally:** wt-m 5/5  head 5/5  — total $5.09

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild's ship measurement (merged skill vs head); counted in evals/results/2026-10-22-lead-rebuild.md under rule 4.

Transcripts (not committed): `<tmp>/evals-lead-tiering.iyynEJ/runs/`
