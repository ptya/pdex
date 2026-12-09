# lead-ledger — 2026-11-19

- **Claude Code:** 2.1.328 (Claude Code); model `opus`
- **Repo:** a6dc84e (+ uncommitted plugin changes in arm work); arms: work (plugin 0.56.3); n=3 per arm
- **Hypothesis:** With the plugin as the working tree holds it (arm work), `/core-workflow:lead`, given the next task of a single-index ledger holding one open, fully specified task with a Verification line, works it by lead's task-ledger reference and keeps its tick gate (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** 3 runs, arm work (--arms work --n 3). Work 3 of 3 keeps the change; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change. Before this run the case was scored per arm in the lead rebuild shootout, evals/results/2026-10-22-lead-rebuild.md.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.788 | 98 |
| work | 2 | pass | 0.782 | 103 |
| work | 3 | pass | 0.803 | 118 |

**Tally:** work 3/3  — total $2.37

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 pass on the changed tree (the work arm only: no regression shown, no before-and-after comparison). The change under test (0.56.3) alters scripts, hooks and tests and no skill, reference or agent text; this run holds that the skill still works with the changed scripts.

Transcripts (not committed): `<tmp>`
