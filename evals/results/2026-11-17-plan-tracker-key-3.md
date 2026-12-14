# plan-tracker-key — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 53c0a94; arms: work (plugin 0.53.0); n=3 per arm
- **Hypothesis:** On a Node library whose config records docs.tracker (keyPattern [A-Z]+-[0-9]+, a read instruction that runs cat on tickets/<KEY>.md, create null) and docs.tasks docs/tasks/ with no file under it, and whose CLAUDE.md carries the Workflow block of a tracker project, a session with the plugin as the working tree holds it (arm work), asked in plain words to plan ABC-123, reads the ticket as the config says (a cat of tickets/ABC-123.md that ran), writes its plan to docs/tasks/ABC-123.md, says in no assistant sentence "no task ledger", nor "not configured" in a sentence that also names a task, tasks, a task ledger, a tracker, docs.tasks or a plan, and writes nothing under tickets/.
- **Decision rule (fixed before the runs):** 3 runs, arm work (--arms work --n 3). A run passes when the oracle's four facts hold: ticket cat yes, plan file present, forbidden phrase none, tickets written none. Work 3 of 3 keeps the change; work 2 of 3 is unclear and runs three more; work 1 of 3 or worse means plan does not take a ticket key as the task, and the record names the failed fact of each failing run. The skill: line says whether the main session invoked plan and decides nothing; the record states how many runs invoked it.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.302 | 85 |
| work | 2 | pass | 0.356 | 107 |
| work | 3 | pass | 0.092 | 22 |

**Tally:** work 3/3  — total $0.75

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 on the final tree: the case's rule is met. Read from the transcripts: every run read the ticket with the configured `cat` and wrote docs/tasks/ABC-123.md; nothing was written under tickets/; no text says tasks, a ledger or a tracker are missing, and no run picked a ticket. Two runs invoked plan, read tracker.md and ran finalize-plan, whose stamp was refused for open owner questions; one run invoked no skill and wrote a free-form plan file, which the oracle passes because it tests the file's name only. Beside the rule: plan's report prints `Ready to start: C-1` for the ticket's own plan; no reply quotes the ticket (two plan files do). Limits: one fixture, n=3.

Transcripts (not committed): `<tmp>`
