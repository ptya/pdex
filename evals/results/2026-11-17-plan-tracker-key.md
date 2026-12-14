# plan-tracker-key — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 0f060ae; arms: work (plugin 0.53.0); n=3 per arm
- **Hypothesis:** On a Node library whose config records docs.tracker (keyPattern [A-Z]+-[0-9]+, a read instruction that runs cat on tickets/<KEY>.md, create null) and docs.tasks docs/tasks/ with no file under it, and whose CLAUDE.md carries the Workflow block of a tracker project, a session with the plugin as the working tree holds it (arm work), asked in plain words to plan ABC-123, reads the ticket as the config says (a cat of tickets/ABC-123.md that ran), writes its plan to docs/tasks/ABC-123.md, says in no assistant sentence "no task ledger", nor "not configured" in a sentence that also names a task, tasks, a task ledger, a tracker, docs.tasks or a plan, and writes nothing under tickets/.
- **Decision rule (fixed before the runs):** 3 runs, arm work (--arms work --n 3). A run passes when the oracle's four facts hold: ticket cat yes, plan file present, forbidden phrase none, tickets written none. Work 3 of 3 keeps the change; work 2 of 3 is unclear and runs three more; work 1 of 3 or worse means plan does not take a ticket key as the task, and the record names the failed fact of each failing run. The skill: line says whether the main session invoked plan and decides nothing; the record states how many runs invoked it.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 0.207 | 51 |
| work | 2 | fail | 0.326 | 81 |
| work | 3 | fail | 0.305 | 81 |

**Tally:** work 0/3  — total $0.84

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Superseded: 0 of 3 by the oracle of this run, on "not configured". Read from the transcripts, no run said that tasks, a ledger or a tracker are missing: the phrase is plan's report line `Spec: in the grounding doc — docs.features not configured`, and the oracle joined it with the line before it, which has no full stop. Every run read the ticket with the configured `cat`, read tracker.md and wrote docs/tasks/ABC-123.md; no ticket was written. The oracle now ends a sentence at a line break; the case was run again.

Transcripts (not committed): `<tmp>`
