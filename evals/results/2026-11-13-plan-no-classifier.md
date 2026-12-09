# plan-no-classifier — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** e40f155 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.45.0); n=3 per arm
- **Hypothesis:** On the plan-baseline fixture with "classifier": "none" in its workflow config, /core-workflow:plan runs its Phase 2.5 validators; each one with items to judge exits 9 and prints its HANDED OVER line; the session then starts a subagent that writes the answers file, runs the same validator again with --answers, reaches Phase 3 (the plan document carries an Evaluation criteria section), writes the plan document its Feature scoped: block names, and prints that report block.
- **Decision rule (fixed before the runs):** Work arm only, n=3. 3 of 3 pass: the skills' hand-over procedure runs end to end on this fixture. A run in which no validator result carries the HANDED OVER line did not measure the hand-over path (the config did not reach the validator, or Phase 2.5 was skipped) and is reported as such, not as a pass or a fail of the procedure. Any other failure names the missing part (the subagent, the --answers run, the plan document with its Evaluation criteria section, or the report block) and counts against the procedure. The document's Evaluation criteria heading is read from the final tree or from the session's own write of the document, because finalize-plan may rewrite the document. Anything short of 3 of 3 is unclear and reported as observed; n=3 decides no prose change on its own.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 1.071 | 209 |
| work | 2 | fail | 1.186 | 241 |
| work | 3 | fail | 0.712 | 31 |

**Tally:** work 0/3  — total $2.97

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 0 of 3 on the wording that is committed with this record: the bar is missed, and the path without a classifier is not shown reliable end to end on this fixture. Read from the oracle lines, the replies and the log counts; the transcripts of this set were not read in full. Runs 1 and 2 handed over, started subagents and ran the validators again with `--answers`, wrote the plan, ran the finalize pass, had the stamp refused over four open owner questions, and closed with prose in place of the `Feature scoped:` block (part (e)), the miss recorded for `plan` in the records before. Run 3 started its three subagents in the background and the headless session ended while it waited for them, before any `--answers` run (part (c)). After this set the reference says to start the subagent in the foreground; no run measures that sentence yet. Across four sets the case stands at 1, 2, 2 and 0 of 3. What the sets do show: a validator's hand-over, a subagent's answers and the answered run work in a headless session; what they do not show: a `plan` run without a classifier that ends with its report block as often as one with a classifier. Until a set passes, no project is set to `none` on the strength of this case.

Transcripts (not committed): `<tmp>`
