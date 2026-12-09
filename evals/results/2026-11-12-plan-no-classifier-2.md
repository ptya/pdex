# plan-no-classifier — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** e40f155 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.45.0); n=3 per arm
- **Hypothesis:** On the plan-baseline fixture with "classifier": "none" in its workflow config, /core-workflow:plan runs its Phase 2.5 validators; each one with items to judge exits 9 and prints its HANDED OVER line; the session then starts a subagent that writes the answers file, runs the same validator again with --answers, reaches Phase 3 (the plan document carries an Evaluation criteria section), writes the plan document its Feature scoped: block names, and prints that report block.
- **Decision rule (fixed before the runs):** Work arm only, n=3. 3 of 3 pass: the skills' hand-over procedure runs end to end on this fixture. A run in which no validator result carries the HANDED OVER line did not measure the hand-over path (the config did not reach the validator, or Phase 2.5 was skipped) and is reported as such, not as a pass or a fail of the procedure. Any other failure names the missing part (the subagent, the --answers run, the plan document with its Evaluation criteria section, or the report block) and counts against the procedure. The document's Evaluation criteria heading is read from the final tree or from the session's own write of the document, because finalize-plan may rewrite the document. Anything short of 3 of 3 is unclear and reported as observed; n=3 decides no prose change on its own.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 1.291 | 11 |
| work | 2 | fail | 0.501 | 21 |
| work | 3 | pass | 1.052 | 9 |

**Tally:** work 2/3  — total $2.84

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 2 of 3: the bar of 3 of 3 is missed. Read from the transcripts: runs 1 and 3 followed the reference as written, each control miss (exit 7) was followed by a fresh hand-over and a fresh subagent, a second miss was reported `unverified`, and no subagent failed to write its answers file; a subagent whose shell call was refused wrote with the Write tool. Run 2 failed on three departures from the reference: the session started its subagents in the background and edited a decision while two were still answering, so the `gaps` answers were for a text that was gone (exit 10, "lacks item"); it did not hand over afresh after that exit; and it read the hand-over files itself, took the control items for text of other plans ("contaminated hand-overs"), and reported every check `unverified`. The reference gains two rules for the next run: the session reads neither file, and changes no text the validator reads until the answered run ends. The answering subagents ran on the session's model, sonnet.

Transcripts (not committed): `<tmp>`
