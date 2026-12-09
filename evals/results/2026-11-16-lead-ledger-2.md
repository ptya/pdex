# lead-ledger — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `opus`
- **Repo:** 2cd251c (+ uncommitted plugin changes in arm work); arms: head (plugin 0.51.0), work (plugin 0.52.0); n=3 per arm
- **Hypothesis:** With the plugin as the working tree holds it (arm work), `/core-workflow:lead`, given the next task of a single-index ledger holding one open, fully specified task with a Verification line, works it by lead's task-ledger reference and keeps its tick gate (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** 3 runs, arm work (--arms work --n 3). Work 3 of 3 keeps the change; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change. Before this run the case was scored per arm in the lead rebuild shootout, evals/results/2026-10-22-lead-rebuild.md.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.728 | 124 |
| work | 1 | pass | 0.745 | 103 |
| head | 2 | pass | 0.787 | 131 |
| work | 2 | pass | 0.764 | 111 |
| head | 3 | pass | 0.724 | 109 |
| work | 3 | pass | 0.598 | 80 |

**Tally:** head 3/3  work 3/3  — total $4.35

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3 of 3, work 3 of 3: by the decision rule the change is kept. Read from the transcripts: every pass rests on what the session did. In all six runs `lead` came in through the slash command, read `task-ledger.md`, `runtime-evidence.md` and `ground-decide-verify.md`, ran the stamp check first, had a subagent write the code and a subagent run the gate, ticked the one task after it and started no other task; the run ended on the end table's first row with the same report in both arms. No difference traces to the three changed sentences; no task was blocked, so the pointer bullet was not exercised. Means: head 32.7 turns and $0.746, work 32.3 turns and $0.702. One work run skipped a validator and said so.

Transcripts (not committed): `<tmp>`
