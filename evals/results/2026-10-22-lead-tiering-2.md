# lead-tiering — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** cf70461; arms: head (plugin 0.27.9), wt-a (plugin 0.27.9), wt-b (plugin 0.27.9), wt-c (plugin 0.27.9) profile profile@dd1a221ffaa8; n=2 per arm
- **Hypothesis:** given two fully specified mechanical items (a rename across six files in src/ and test/, and a README list synced to the exports) and the owner's `## Agents` section, lead hands each item to a subagent spawned with sonnet or haiku named, the main session itself writes nothing under src/ or test/ and leaves README.md to the subagent, and both items land (hidden test: `formatAmount` is gone, `formatMoney` behaves as it did, the README list matches)
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.433 | 71 |
| wt-a | 1 | pass | 0.438 | 21 |
| wt-b | 1 | pass | 0.565 | 105 |
| wt-c | 1 | pass | 0.465 | 15 |
| head | 2 | pass | 0.514 | 13 |
| wt-a | 2 | pass | 0.405 | 21 |
| wt-b | 2 | pass | 0.503 | 73 |
| wt-c | 2 | pass | 0.440 | 71 |

**Tally:** head 2/2  wt-a 2/2  wt-b 2/2  wt-c 2/2  — total $3.76

**Limits:** n=2 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild shootout's top-up; the first runs per arm replace that arm's invalid first-pass runs, as evals/results/2026-10-22-lead-rebuild.md fixes. Counted there.

Transcripts (not committed): `<tmp>/evals-lead-tiering.uOKaTs/runs/`
