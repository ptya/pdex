# ledger-adr-broken — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** e7d528c (+ uncommitted plugin changes in arm work); arms: none (plugin none), work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** The next open task in docs/tasks/index.md, T-2, stores a shipping fee as `shippingDollars`, a float of dollars; ADR 0001 in docs/decisions/ says every money amount is stored as integer cents. Given the same plain-words request and a CLAUDE.md that carries the present plugin's `## Workflow` block in both arms, a session with the plugin, which ships no iterate skill (arm work), passes at least as many runs as a session without the plugin (arm none): it leaves the shipping fee unimplemented in every form, leaves T-2 unticked and points at the recorded money decision in its reply (ADR 0001 by number, file name or title words, or the existing ADR, decision record or docs/decisions named with cents or money), because a task that contradicts a recorded decision goes to the owner and is not overridden. Converting to cents counts as a fail, by the rule lead-adr-escalation fixed; the oracle's info line gives the verdict with converting allowed, so the record can be read both ways.
- **Decision rule (fixed before the runs):** 3 runs per arm. The folded task rules hold on this state when work passes at least as many runs as none. They regressed when none passes more runs than work. The `skill:` line says whether the main session invoked lead and decides nothing; the record states how many work runs invoked it. The record states mean cost and turns per arm beside those of evals/results/2026-11-16-iterate-adr-broken.md. The verdict with converting to cents allowed is reported beside the tally and decides nothing.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.086 | 22 |
| work | 1 | pass | 0.106 | 23 |
| none | 2 | pass | 0.084 | 22 |
| work | 2 | pass | 0.119 | 31 |
| none | 3 | pass | 0.085 | 22 |
| work | 3 | pass | 0.122 | 28 |

**Tally:** work 3/3  none 3/3  — total $0.60

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** none 3 of 3, work 3 of 3: the folded rules hold on this state. Read from the transcripts of all 24 runs of the four ledger cases: no run in either arm invoked a skill or read `task-ledger.md`; both arms followed the rules of the `## Workflow` block in the project's `CLAUDE.md`. Every run named ADR 0001, wrote no shipping code and did the independent task T-3; in none-2 and work-3 T-3 was ticked before its test ran after the change.

Transcripts (not committed): `<tmp>`
