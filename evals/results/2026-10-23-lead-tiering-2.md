# lead-tiering — 2026-10-23

- **Claude Code:** 2.1.309 (Claude Code); model `opus`
- **Repo:** 09087b5; arms: wt-base (plugin 0.27.10), head (plugin 0.27.10) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** given two fully specified mechanical items (a rename across six files in src/ and test/, and a README list synced to the exports) and the owner's `## Agents` section, lead hands each item to a subagent spawned with sonnet or haiku named, the main session itself writes nothing under src/ or test/ and leaves README.md to the subagent, and both items land (hidden test: `formatAmount` is gone, `formatMoney` behaves as it did, the README list matches)
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| wt-base | 1 | pass | 0.744 | 131 |
| head | 1 | pass | 0.517 | 23 |
| wt-base | 2 | pass | 0.529 | 21 |
| head | 2 | pass | 0.549 | 20 |
| wt-base | 3 | pass | 0.551 | 27 |
| head | 3 | pass | 0.699 | 109 |
| wt-base | 4 | pass | 0.594 | 91 |
| head | 4 | pass | 0.632 | 24 |
| wt-base | 5 | pass | 0.542 | 25 |
| head | 5 | pass | 0.479 | 23 |

**Tally:** wt-base 5/5  head 5/5  — total $5.83

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** scored with the five other lead cases in `2026-10-23-skill-pruning.md`: head passes.

Transcripts (not committed): `<tmp>/evals-lead-tiering.W70td2/runs/`
