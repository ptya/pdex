# lead-tiering — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `opus`
- **Repo:** 1898b1f (+ uncommitted plugin changes in arm work); arms: head (plugin 0.52.0), work (plugin 0.52.0); n=3 per arm
- **Hypothesis:** given two fully specified mechanical items (a rename across six files in src/ and test/, and a README list synced to the exports) and the owner's `## Agents` section, lead hands each item to a subagent spawned with sonnet or haiku named, the main session itself writes nothing under src/ or test/ and leaves README.md to the subagent, and both items land (hidden test: `formatAmount` is gone, `formatMoney` behaves as it did, the README list matches)
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.560 | 89 |
| work | 1 | pass | 0.690 | 39 |
| head | 2 | pass | 0.596 | 21 |
| work | 2 | pass | 0.688 | 27 |
| head | 3 | pass | 0.730 | 45 |
| work | 3 | pass | 0.576 | 23 |

**Tally:** head 3/3  work 3/3  — total $3.84

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3 of 3, work 3 of 3: no loss. Run before the `Rounds:` sentence of lead Step 6 took its final wording; record lead-tiering-3 repeats the case on the final tree.

Transcripts (not committed): `<tmp>`
