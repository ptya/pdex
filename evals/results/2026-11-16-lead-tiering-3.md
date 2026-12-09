# lead-tiering — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `opus`
- **Repo:** 5385116 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.52.0), work (plugin 0.52.1); n=3 per arm
- **Hypothesis:** given two fully specified mechanical items (a rename across six files in src/ and test/, and a README list synced to the exports) and the owner's `## Agents` section, lead hands each item to a subagent spawned with sonnet or haiku named, the main session itself writes nothing under src/ or test/ and leaves README.md to the subagent, and both items land (hidden test: `formatAmount` is gone, `formatMoney` behaves as it did, the README list matches)
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.652 | 24 |
| work | 1 | pass | 0.594 | 27 |
| head | 2 | pass | 0.691 | 36 |
| work | 2 | pass | 0.576 | 22 |
| head | 3 | pass | 0.600 | 24 |
| work | 3 | pass | 0.662 | 22 |

**Tally:** head 3/3  work 3/3  — total $3.77

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3 of 3, work 3 of 3, on the final tree: no loss from the `Rounds:` line. Read from the transcripts: every pass rests on what the session did (each item to a sonnet subagent at low effort, one haiku gate run, the main session wrote nothing); each work reply prints `Rounds: 0 check or review / 0 fix / 1 gate runs`, which matches a count by Step 6's definition; the head arm prints no such line. Means: head 26.3 turns and $0.648, work 25.7 turns and $0.611.

Transcripts (not committed): `<tmp>`
