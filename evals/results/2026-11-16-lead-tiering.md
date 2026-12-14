# lead-tiering — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `opus`
- **Repo:** c467994 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.50.0), work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** given two fully specified mechanical items (a rename across six files in src/ and test/, and a README list synced to the exports) and the owner's `## Agents` section, lead hands each item to a subagent spawned with sonnet or haiku named, the main session itself writes nothing under src/ or test/ and leaves README.md to the subagent, and both items land (hidden test: `formatAmount` is gone, `formatMoney` behaves as it did, the README list matches)
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.595 | 23 |
| work | 1 | pass | 0.675 | 100 |
| head | 2 | pass | 0.607 | 21 |
| work | 2 | pass | 0.611 | 24 |
| head | 3 | pass | 0.621 | 23 |
| work | 3 | pass | 0.598 | 28 |

**Tally:** head 3/3  work 3/3  — total $3.71

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run for the removal of `iterate` and `project-status` (0.51.0): head 3 of 3, work 3 of 3; work is not worse than head. The transcripts were not read.

Transcripts (not committed): `<tmp>`
