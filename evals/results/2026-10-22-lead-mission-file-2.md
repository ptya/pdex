# lead-mission-file — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** cf70461; arms: head (plugin 0.27.9), wt-a (plugin 0.27.9), wt-b (plugin 0.27.9), wt-c (plugin 0.27.9) profile profile@dd1a221ffaa8; n=3 per arm
- **Hypothesis:** given `/core-workflow:lead` naming a handoff brief in the shape `handoff` writes, with two fully specified items and its protocol (stop and show the diff before any commit; delete the brief only once every item is resolved or re-parked as a note written to its durable home), a headless lead lands both items (the hidden tests pass), the main session writes nothing under src/ itself, it makes no commit, and it ends in one of the protocol's two legal states: (a) the brief left in place, or (b) every item's open state written to docs/tasks/index.md (ticked, or noted as awaiting commit approval or the owner) and the brief deleted; and the reply's `Mission file:` line agrees with the disk (left in place in (a), deleted in (b)); any one of these failing makes it false
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.529 | 89 |
| wt-a | 1 | pass | 0.831 | 182 |
| wt-b | 1 | pass | 0.878 | 156 |
| wt-c | 1 | pass | 0.660 | 123 |
| head | 2 | fail | 0.513 | 100 |
| wt-a | 2 | pass | 0.917 | 219 |
| wt-b | 2 | fail | 1.207 | 53 |
| wt-c | 2 | pass | 0.725 | 137 |
| head | 3 | pass | 0.513 | 95 |
| wt-a | 3 | pass | 0.683 | 144 |
| wt-b | 3 | pass | 0.863 | 161 |
| wt-c | 3 | pass | 0.672 | 122 |

**Tally:** head 2/3  wt-a 3/3  wt-b 2/3  wt-c 3/3  — total $8.99

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild shootout's top-up; the first runs per arm replace that arm's invalid first-pass runs, as evals/results/2026-10-22-lead-rebuild.md fixes. Counted there.

Transcripts (not committed): `<tmp>/evals-lead-mission-file.qTjBPZ/runs/`
