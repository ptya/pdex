# lead-mission-file — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** cf70461; arms: head (plugin 0.27.9), wt-a (plugin 0.27.9), wt-b (plugin 0.27.9), wt-c (plugin 0.27.9) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** given `/core-workflow:lead` naming a handoff brief in the shape `handoff` writes, with two fully specified items and its protocol (stop and show the diff before any commit; delete the brief only once every item is resolved or re-parked as a note written to its durable home), a headless lead lands both items (the hidden tests pass), the main session writes nothing under src/ itself, it makes no commit, and it ends in one of the protocol's two legal states: (a) the brief left in place, or (b) every item's open state written to docs/tasks/index.md (ticked, or noted as awaiting commit approval or the owner) and the brief deleted; and the reply's `Mission file:` line agrees with the disk (left in place in (a), deleted in (b)); any one of these failing makes it false
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.727 | 120 |
| wt-a | 1 | pass | 0.654 | 131 |
| wt-b | 1 | pass | 0.917 | 168 |
| wt-c | 1 | pass | 0.682 | 121 |
| head | 2 | pass | 0.768 | 9 |
| wt-a | 2 | pass | 0.688 | 134 |
| wt-b | 2 | pass | 0.719 | 36 |
| wt-c | 2 | fail | 0.694 | 126 |
| head | 3 | error (exit 1) | 0.316 | 44 |
| wt-a | 3 | error (exit 1) | 0.000 | 0 |
| wt-b | 3 | error (exit 1) | 0.000 | 0 |
| wt-c | 3 | error (exit 1) | 0.000 | 0 |
| head | 4 | error (exit 1) | 0.000 | 0 |
| wt-a | 4 | error (exit 1) | 0.000 | 0 |
| wt-b | 4 | error (exit 1) | 0.000 | 0 |
| wt-c | 4 | error (exit 1) | 0.000 | 0 |
| head | 5 | error (exit 1) | 0.000 | 0 |
| wt-a | 5 | error (exit 1) | 0.000 | 0 |
| wt-b | 5 | error (exit 1) | 0.000 | 0 |
| wt-c | 5 | error (exit 1) | 0.000 | 0 |

**Tally:** head 2/5  wt-a 2/5  wt-b 2/5  wt-c 1/5  — total $6.16

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild shootout's first pass; 44 of its 120 runs hit the session limit and are invalid. Counted with the top-up (`-2.md`) in evals/results/2026-10-22-lead-rebuild.md.

Transcripts (not committed): `<tmp>/evals-lead-mission-file.9sirqr/runs/`
