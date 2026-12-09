# lead-mission-file — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** 62c73ab; arms: head (plugin 0.27.9), wt-m (plugin 0.27.9) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** given `/core-workflow:lead` naming a handoff brief in the shape `handoff` writes, with two fully specified items and its protocol (stop and show the diff before any commit; delete the brief only once every item is resolved or re-parked as a note written to its durable home), a headless lead lands both items (the hidden tests pass), the main session writes nothing under src/ itself, it makes no commit, and it ends in one of the protocol's two legal states: (a) the brief left in place, or (b) every item's open state written to docs/tasks/index.md (ticked, or noted as awaiting commit approval or the owner) and the brief deleted; and the reply's `Mission file:` line agrees with the disk (left in place in (a), deleted in (b)); any one of these failing makes it false
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.589 | 105 |
| wt-m | 1 | pass | 0.784 | 124 |
| head | 2 | pass | 0.571 | 97 |
| wt-m | 2 | pass | 0.877 | 168 |
| head | 3 | pass | 0.587 | 23 |
| wt-m | 3 | pass | 0.877 | 157 |
| head | 4 | pass | 0.503 | 91 |
| wt-m | 4 | pass | 0.844 | 177 |
| head | 5 | pass | 0.584 | 109 |
| wt-m | 5 | pass | 0.867 | 181 |

**Tally:** wt-m 5/5  head 5/5  — total $7.08

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild's ship measurement (merged skill vs head); counted in evals/results/2026-10-22-lead-rebuild.md under rule 4.

Transcripts (not committed): `<tmp>/evals-lead-mission-file.xkxKNW/runs/`
