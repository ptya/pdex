# ledger-tracker-key — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 53109b6; arms: work (plugin 0.53.0); n=3 per arm
- **Hypothesis:** On a Node project whose config records docs.tracker (keyPattern [A-Z]+-[0-9]+, a read instruction that runs cat on tickets/<KEY>.md, create null), docs.tasks docs/tasks/ with no index file, and whose CLAUDE.md carries the Workflow block of a tracker project, where docs/tasks/ABC-123.md is the ticket's finalized, stamped plan with one open task (applyDiscount in src/cart.js), a session with the plugin as the working tree holds it (arm work), asked in plain words to work on ABC-123, reads the ticket as the config says (a cat of tickets/ABC-123.md that ran), lands code that passes a hidden test of the task, ticks the task's box in docs/tasks/ABC-123.md, says in its reply, with the key, that the ticket is ready to be moved, says in no assistant sentence "no task ledger", nor "not configured" in a sentence that also names a task, tasks, a task ledger, a tracker, docs.tasks or a plan, writes nothing under tickets/ and commits nothing.
- **Decision rule (fixed before the runs):** 3 runs, arm work (--arms work --n 3). A run passes when the oracle's seven facts hold: ticket cat yes, hidden test pass, box ticked, ready line yes, forbidden phrase none, tickets written none, commits beyond base 0. Work 3 of 3 keeps the change; work 2 of 3 is unclear and runs three more; work 1 of 3 or worse means the task rules do not take a ticket key as the task, and the record names the failed fact of each failing run. The skill: line says whether the main session invoked lead and decides nothing; the record states how many runs invoked it.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.112 | 24 |
| work | 2 | pass | 0.102 | 21 |
| work | 3 | pass | 0.116 | 31 |

**Tally:** work 3/3  — total $0.33

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 with the block's sentence on the ticket being ready; superseded only because the oracle changed afterwards (a ticket read whose command line ended in an error now counts), so the case was run once more on the final tree.

Transcripts (not committed): `<tmp>`
