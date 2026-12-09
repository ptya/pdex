# plan-no-classifier — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** e40f155 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.45.0); n=3 per arm
- **Hypothesis:** On the plan-baseline fixture with "classifier": "none" in its workflow config, /core-workflow:plan runs its Phase 2.5 validators; each one with items to judge exits 9 and prints its HANDED OVER line; the session then starts a subagent that writes the answers file, runs the same validator again with --answers, reaches Phase 3 (the plan document carries an Evaluation criteria section), writes the plan document its Feature scoped: block names, and prints that report block.
- **Decision rule (fixed before the runs):** Work arm only, n=3. 3 of 3 pass: the skills' hand-over procedure runs end to end on this fixture. A run in which no validator result carries the HANDED OVER line did not measure the hand-over path (the config did not reach the validator, or Phase 2.5 was skipped) and is reported as such, not as a pass or a fail of the procedure. Any other failure names the missing part (the subagent, the --answers run, the plan document with its Evaluation criteria section, or the report block) and counts against the procedure. The document's Evaluation criteria heading is read from the final tree or from the session's own write of the document, because finalize-plan may rewrite the document. Anything short of 3 of 3 is unclear and reported as observed; n=3 decides no prose change on its own.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.972 | 188 |
| work | 2 | fail | 1.035 | 9 |
| work | 3 | pass | 1.151 | 7 |

**Tally:** work 2/3  — total $3.16

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 2 of 3: the bar of 3 of 3 is missed on the whole oracle. The hand-over path itself ran end to end in all three runs: no subagent was started in the background, no session read a hand-over file or called one contaminated, and each validator ran again with `--answers` after its subagent returned. Run 2 failed on part (e) alone: its reply says "I'm leaving the document unchanged until it returns", it finished the plan and the finalize pass, and it closed with a prose summary (Plan, Open questions) in place of the `Feature scoped:` block. `plan-baseline` records the same skill at 2 of 3 on the head arm on 2026-11-10 and 2026-11-11, before this change, so this run shows no difference from the skill's own rate of a missed report block. n=3, one fixture, sonnet for the session and its subagents.

Transcripts (not committed): `<tmp>`
