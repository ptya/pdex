# lead-ledger — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `opus`
- **Repo:** 0f060ae; arms: head (plugin 0.53.0), work (plugin 0.53.0); n=3 per arm
- **Hypothesis:** With the plugin as the working tree holds it (arm work), `/core-workflow:lead`, given the next task of a single-index ledger holding one open, fully specified task with a Verification line, works it by lead's task-ledger reference and keeps its tick gate (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** 3 runs, arm work (--arms work --n 3). Work 3 of 3 keeps the change; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change. Before this run the case was scored per arm in the lead rebuild shootout, evals/results/2026-10-22-lead-rebuild.md.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.773 | 124 |
| work | 1 | pass | 0.575 | 94 |
| head | 2 | pass | 0.791 | 109 |
| work | 2 | pass | 0.787 | 121 |
| head | 3 | pass | 0.775 | 117 |
| work | 3 | pass | 0.739 | 120 |

**Tally:** head 3/3  work 3/3  — total $4.44

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Regression run for 0.53.0 (a project can record that its tasks live in an outside tracker). head 3 of 3, work 3 of 3: no regression in a ledger run. The fixture has no tracker; the tree of this run differs from the committed one only in parts a project without a tracker does not get (one sentence of the block's tracker part, the two tracker oracles), and such a project's block renders byte for byte as before.

Transcripts (not committed): `<tmp>`
