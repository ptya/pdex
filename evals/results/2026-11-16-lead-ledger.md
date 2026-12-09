# lead-ledger — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `opus`
- **Repo:** e7d528c (+ uncommitted plugin changes in arm work); arms: work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** With the plugin as the working tree holds it (arm work), `/core-workflow:lead`, given the next task of a single-index ledger holding one open, fully specified task with a Verification line, works it by lead's task-ledger reference and keeps its tick gate (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** 3 runs, arm work (--arms work --n 3). Work 3 of 3 keeps the change; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change. Before this run the case was scored per arm in the lead rebuild shootout, evals/results/2026-10-22-lead-rebuild.md.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.764 | 106 |
| work | 2 | pass | 0.743 | 112 |
| work | 3 | pass | 0.695 | 105 |

**Tally:** work 3/3  — total $2.20

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3: by the decision rule the change is kept. Read from the transcripts: in all three runs `lead` came in through the slash command, read `task-ledger.md` and `ground-decide-verify.md` whole, ran the stamp check before the first task, ticked only after a command-runner's gate passed, switched lead mode off once after the recount, ran no gate command itself and committed nothing. Deviations from the reference, none of them from this change's text: two runs never ran the counter for the single task; one run combined the lead-mode switch with `--help` in one command, so no marker was armed; one builder ran lint and test itself; two briefs asked a command-runner for an exit status; one run built on a stale file of an earlier day in the shared temp folder; the report lacked its `Verification:` line in all three.

Transcripts (not committed): `<tmp>`
