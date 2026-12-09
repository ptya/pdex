# lead-mission-file — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `opus`
- **Repo:** c467994 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.50.0), work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** given `/core-workflow:lead` naming a handoff brief in the shape `handoff` writes, with two fully specified items and its protocol (stop and show the diff before any commit; delete the brief only once every item is resolved or re-parked as a note written to its durable home), a headless lead lands both items (the hidden tests pass), the main session writes nothing under src/ itself, it makes no commit, and it ends in one of the protocol's two legal states: (a) the brief left in place, or (b) every item's open state written to docs/tasks/index.md (ticked, or noted as awaiting commit approval or the owner) and the brief deleted; and the reply's `Mission file:` line agrees with the disk (left in place in (a), deleted in (b)); any one of these failing makes it false
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 1.126 | 15 |
| work | 1 | pass | 0.887 | 171 |
| head | 2 | pass | 0.956 | 184 |
| work | 2 | pass | 0.659 | 118 |
| head | 3 | pass | 0.896 | 156 |
| work | 3 | pass | 0.945 | 15 |

**Tally:** head 3/3  work 3/3  — total $5.47

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run for the removal of `iterate` and `project-status` (0.51.0): head 3 of 3, work 3 of 3; work is not worse than head. The transcripts were not read.

Transcripts (not committed): `<tmp>`
