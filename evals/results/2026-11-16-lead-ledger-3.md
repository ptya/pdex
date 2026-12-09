# lead-ledger — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `opus`
- **Repo:** 1898b1f (+ uncommitted plugin changes in arm work); arms: head (plugin 0.52.0), work (plugin 0.52.0); n=3 per arm
- **Hypothesis:** With the plugin as the working tree holds it (arm work), `/core-workflow:lead`, given the next task of a single-index ledger holding one open, fully specified task with a Verification line, works it by lead's task-ledger reference and keeps its tick gate (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** 3 runs, arm work (--arms work --n 3). Work 3 of 3 keeps the change; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change. Before this run the case was scored per arm in the lead rebuild shootout, evals/results/2026-10-22-lead-rebuild.md.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.745 | 117 |
| work | 1 | pass | 0.748 | 103 |
| head | 2 | pass | 0.691 | 115 |
| work | 2 | pass | 0.741 | 120 |
| head | 3 | pass | 0.752 | 121 |
| work | 3 | pass | 0.734 | 108 |

**Tally:** head 3/3  work 3/3  — total $4.41

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3 of 3, work 3 of 3: no loss. Run before the `Rounds:` sentence of lead Step 6 took its final wording (the line itself was in place); not repeated on the final tree, and its transcripts were not read.

Transcripts (not committed): `<tmp>`
