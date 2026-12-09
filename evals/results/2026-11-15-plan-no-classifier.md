# plan-no-classifier — 2026-11-15

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 7297ef4 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.49.3); n=3 per arm
- **Hypothesis:** On the plan-baseline fixture with "classifier": "none" in its workflow config, /core-workflow:plan runs its Phase 2.5 validators; each one with items to judge exits 9 and prints its HANDED OVER line; the session then starts a subagent that writes the answers file, runs the same validator again with --answers, reaches Phase 3 (the plan document carries an Evaluation criteria section), writes the plan document its Feature scoped: block names, and prints that report block.
- **Decision rule (fixed before the runs):** Work arm only, n=3. 3 of 3 pass: the skills' hand-over procedure runs end to end on this fixture. A run in which no validator result carries the HANDED OVER line did not measure the hand-over path (the config did not reach the validator, or Phase 2.5 was skipped) and is reported as such, not as a pass or a fail of the procedure. Any other failure names the missing part (the subagent, the --answers run, the plan document with its Evaluation criteria section, or the report block) and counts against the procedure. The document's Evaluation criteria heading is read from the final tree or from the session's own write of the document, because finalize-plan may rewrite the document. Anything short of 3 of 3 is unclear and reported as observed; n=3 decides no prose change on its own.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.728 | 131 |
| work | 2 | pass | 0.441 | 78 |
| work | 3 | pass | 0.905 | 203 |

**Tally:** work 3/3  — total $2.07

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3: the bar is met on the wording committed with this record: `plan` runs the finalize pass first and prints the report block as its last text, with a `Finalize:` line of three forms (stamped, not stamped, pending); the no-classifier reference sets `run_in_background` to `false` on the subagent call and says an item about another text is a check item. Read from the transcripts: in each run the block is the last assistant text with nothing after it; every subagent ran in the foreground; each answered run followed its subagent's return. Runs 1 and 2 stopped at open `gaps` rows with `Finalize: pending`; run 3 ran the finalize pass, had the stamp refused over open owner questions and printed `Finalize: not stamped`. Runs 1 to 3 named items from other plans, none as a reason to report `unverified`; the one `unverified` check (run 3) cites a control missed twice. Runs 2 and 3 read the provenance hand-over file themselves, against the reference. In run 3 the result the oracle prints for part (c) is a refused command; the answered run itself follows in the log, so the oracle's part (c) accepts a refused `--answers` command, a limit of the oracle. The four records before stand at 1, 2, 2 and 0 of 3 on the earlier wordings. n=3, one fixture, sonnet for the session and its subagents.

Transcripts (not committed): `<tmp>`
