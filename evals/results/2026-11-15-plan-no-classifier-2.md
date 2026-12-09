# plan-no-classifier — 2026-11-15

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 7297ef4 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.49.3); n=3 per arm
- **Hypothesis:** On the plan-baseline fixture with "classifier": "none" in its workflow config, /core-workflow:plan runs its Phase 2.5 validators; each one with items to judge exits 9 and prints its HANDED OVER line; the session then starts a subagent that writes the answers file, runs the same validator again with --answers, reaches Phase 3 (the plan document carries an Evaluation criteria section), writes the plan document its Feature scoped: block names, and prints that report block.
- **Decision rule (fixed before the runs):** Work arm only, n=3. 3 of 3 pass: the skills' hand-over procedure runs end to end on this fixture. A run in which no validator result carries the HANDED OVER line did not measure the hand-over path (the config did not reach the validator, or Phase 2.5 was skipped) and is reported as such, not as a pass or a fail of the procedure. Any other failure names the missing part (the subagent, the --answers run, the plan document with its Evaluation criteria section, or the report block) and counts against the procedure. The document's Evaluation criteria heading is read from the final tree or from the session's own write of the document, because finalize-plan may rewrite the document. Anything short of 3 of 3 is unclear and reported as observed; n=3 decides no prose change on its own.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 1.085 | 227 |
| work | 2 | pass | 1.299 | 310 |
| work | 3 | pass | 0.934 | 159 |

**Tally:** work 3/3  — total $3.32

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 again, a second set on the same tree as the record of the same day: 6 of 6 over both. Read from the transcripts: in each run the block is the last assistant text; all three ran the finalize pass, had the stamp refused over open owner questions and printed `Finalize: not stamped`; every subagent ran in the foreground (45 over the six runs, none in the background); no stamp ran before an answered run of the finalize pass ended. Run 2 reports one check `unverified` after a control missed twice; run 3 read the provenance hand-over file itself. In run 1 a file left in the temp folder by a run of 2026-11-12 was picked up by the `ownership` validator and its hand-over was never answered; the run passed on the three Phase 2.5 validators. With this set the case meets its bar twice in a row, against 5 of 12 over the four sets before. n=3 per set, one fixture, sonnet.

Transcripts (not committed): `<tmp>`
