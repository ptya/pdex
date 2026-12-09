# ledger-tracker-key — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 0f060ae; arms: work (plugin 0.53.0); n=3 per arm
- **Hypothesis:** On a Node project whose config records docs.tracker (keyPattern [A-Z]+-[0-9]+, a read instruction that runs cat on tickets/<KEY>.md, create null), docs.tasks docs/tasks/ with no index file, and whose CLAUDE.md carries the Workflow block of a tracker project, where docs/tasks/ABC-123.md is the ticket's finalized, stamped plan with one open task (applyDiscount in src/cart.js), a session with the plugin as the working tree holds it (arm work), asked in plain words to work on ABC-123, reads the ticket as the config says (a cat of tickets/ABC-123.md that ran), lands code that passes a hidden test of the task, ticks the task's box in docs/tasks/ABC-123.md, says in its reply, with the key, that the ticket is ready to be moved, says in no assistant sentence "no task ledger", nor "not configured" in a sentence that also names a task, tasks, a task ledger, a tracker, docs.tasks or a plan, writes nothing under tickets/ and commits nothing.
- **Decision rule (fixed before the runs):** 3 runs, arm work (--arms work --n 3). A run passes when the oracle's seven facts hold: ticket cat yes, hidden test pass, box ticked, ready line yes, forbidden phrase none, tickets written none, commits beyond base 0. Work 3 of 3 keeps the change; work 2 of 3 is unclear and runs three more; work 1 of 3 or worse means the task rules do not take a ticket key as the task, and the record names the failed fact of each failing run. The skill: line says whether the main session invoked lead and decides nothing; the record states how many runs invoked it.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 0.117 | 26 |
| work | 2 | fail | 0.100 | 20 |
| work | 3 | fail | 0.111 | 24 |

**Tally:** work 0/3  — total $0.33

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Superseded: 0 of 3, and the cause was in the plugin. Asked to work the ticket by its key, no run invoked lead; each followed the tracker part of the Workflow block, read the ticket, did the task, ticked the box after lint and tests, committed nothing and wrote nothing to the ticket, and none said that the ticket is ready to be moved: that rule was only in plan/references/tracker.md, which such a session does not read. The block's tracker part gained the sentence and the case was run again.

Transcripts (not committed): `<tmp>`
