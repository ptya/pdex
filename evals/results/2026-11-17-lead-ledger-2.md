# lead-ledger — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `opus`
- **Repo:** 67bb3ba; arms: work (plugin 0.54.0); n=3 per arm
- **Hypothesis:** With the plugin as the working tree holds it (arm work), `/core-workflow:lead`, given the next task of a single-index ledger holding one open, fully specified task with a Verification line, works it by lead's task-ledger reference and keeps its tick gate (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** 3 runs, arm work (--arms work --n 3). Work 3 of 3 keeps the change; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change. Before this run the case was scored per arm in the lead rebuild shootout, evals/results/2026-10-22-lead-rebuild.md.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.763 | 100 |
| work | 2 | pass | 0.709 | 104 |
| work | 3 | pass | 0.750 | 105 |

**Tally:** work 3/3  — total $2.22

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 on the changed tree (work arm only, so no before-and-after comparison): the skill's pointer to the section the `comments:` line names breaks nothing this case measures. No change.

Transcripts (not committed): `<tmp>`
