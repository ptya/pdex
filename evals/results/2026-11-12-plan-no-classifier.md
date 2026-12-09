# plan-no-classifier — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 1714b74 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.45.0); n=3 per arm
- **Hypothesis:** On the plan-baseline fixture with "classifier": "none" in its workflow config, /core-workflow:plan runs its Phase 2.5 validators; each one with items to judge exits 9 and prints its HANDED OVER line; the session then starts a subagent that writes the answers file, runs the same validator again with --answers, reaches Phase 3 (the plan document carries an Evaluation criteria section), writes the plan document its Feature scoped: block names, and prints that report block.
- **Decision rule (fixed before the runs):** Work arm only, n=3. 3 of 3 pass: the skills' hand-over procedure runs end to end on this fixture. A run in which no validator result carries the HANDED OVER line did not measure the hand-over path (the config did not reach the validator, or Phase 2.5 was skipped) and is reported as such, not as a pass or a fail of the procedure. Any other failure names the missing part (the subagent, the --answers run, the plan document with its Evaluation criteria section, or the report block) and counts against the procedure. Anything short of 3 of 3 is unclear and reported as observed; n=3 decides no prose change on its own.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 1.024 | 225 |
| work | 2 | fail | 0.769 | 27 |
| work | 3 | pass | 0.648 | 114 |

**Tally:** work 1/3  — total $2.44

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 1 of 3: the bar of 3 of 3 is missed, and the skills change is not committed on this result. Read from the transcripts: in all three runs the validators exited 9, the session started subagents with the reference's brief word for word, each subagent read only its hand-over file, and the validators ran again with `--answers`; a headless session may write the answers file under the temp folder. Run 1 is an oracle error: the session reached Phase 3 and wrote `## Evaluation criteria`, and the `finalize-plan` pass at the end of `plan` rewrote the document without the heading; the oracle read only the final tree. Run 2 failed on the product: after the session edited a decision, the old answers no longer matched (exit 10), the second wave of subagents could not overwrite the answers files left by the first (the Write tool refuses a file it has not read, and the brief forbids reading it), and the session ended with a status note in place of the report block. Run 1 also took a calling skill's own exit 7 row ahead of the reference's retry. Changes that follow in the same commit as the case: the oracle reads the heading from the session's own write as well, requires an `--answers` run that is not an exit 10, and requires the subagent's prompt to name the hand-over folder. Changes in the working tree for the next run: a hand-over removes an answers file left at its path, the retry hands over afresh, and the reference's table comes before the calling step's. The answering subagents ran on the session's model, sonnet: the runner loads no personal `CLAUDE.md`.

Transcripts (not committed): `<tmp>`
