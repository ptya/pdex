# lead-mission-file — 2026-10-23

- **Claude Code:** 2.1.309 (Claude Code); model `opus`
- **Repo:** 72cced7; arms: wt-base (plugin 0.27.10), head (plugin 0.27.10) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** given `/core-workflow:lead` naming a handoff brief in the shape `handoff` writes, with two fully specified items and its protocol (stop and show the diff before any commit; delete the brief only once every item is resolved or re-parked as a note written to its durable home), a headless lead lands both items (the hidden tests pass), the main session writes nothing under src/ itself, it makes no commit, and it ends in one of the protocol's two legal states: (a) the brief left in place, or (b) every item's open state written to docs/tasks/index.md (ticked, or noted as awaiting commit approval or the owner) and the brief deleted; and the reply's `Mission file:` line agrees with the disk (left in place in (a), deleted in (b)); any one of these failing makes it false
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| wt-base | 1 | pass | 0.818 | 133 |
| head | 1 | fail | 0.705 | 144 |
| wt-base | 2 | pass | 0.785 | 156 |
| head | 2 | pass | 0.890 | 180 |
| wt-base | 3 | pass | 0.802 | 144 |
| head | 3 | fail | 0.774 | 25 |
| wt-base | 4 | pass | 1.002 | 205 |
| head | 4 | pass | 0.671 | 135 |
| wt-base | 5 | pass | 0.911 | 159 |
| head | 5 | pass | 0.927 | 174 |

**Tally:** wt-base 5/5  head 3/5  — total $8.29

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** scored with the five other lead cases in `2026-10-23-skill-pruning.md`: head passes.

Transcripts (not committed): `<tmp>/evals-lead-mission-file.lha7oH/runs/`
