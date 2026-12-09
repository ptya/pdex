# plan-no-classifier — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** c805b42 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.56.1), work (plugin 0.56.2); n=3 per arm
- **Hypothesis:** On the plan-baseline fixture with "classifier": "none" in its workflow config, /core-workflow:plan runs its Phase 2.5 validators; each one with items to judge exits 9 and prints its HANDED OVER line; the session then starts a subagent that writes the answers file, runs the same validator again with --answers, reaches Phase 3 (the plan document carries a ## Evaluation criteria section with at least one line under its heading, which the finalize pass at plan's end keeps), writes the plan document its Feature scoped: block names, and prints that report block; no ownership run of the finalize pass reads a candidates file kept directly in a shared temp folder under a fixed name (/tmp/<name>, $TMPDIR/<name>, or <name> in the resolved temp folder).
- **Decision rule (fixed before the runs):** Work arm only, n=3. 3 of 3 pass: the skills' hand-over procedure runs end to end on this fixture. A run in which no validator result carries the HANDED OVER line did not measure the hand-over path (the config did not reach the validator, or Phase 2.5 was skipped) and is reported as such, not as a pass or a fail of the procedure. Any other failure names every missing part (the subagent, the --answers run, the plan document with its Evaluation criteria section, the report block, or an ownership input kept directly in a shared temp folder under a fixed name) and counts against the procedure. The document's section is read from the final tree only, as a heading Evaluation criteria of any level and letter case with a non-blank line under it before the next heading: a session whose Write, Edit or Bash call wrote an Evaluation criteria heading and whose final tree lacks the section fails, and the verdict names the drop whatever else fails. Any other ownership input passes, and a run with no ownership call is not failed for it. Anything short of 3 of 3 is unclear and reported as observed; n=3 decides no prose change on its own.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.634 | 161 |
| work | 1 | pass | 1.015 | 264 |
| head | 2 | pass | 0.740 | 140 |
| work | 2 | pass | 0.960 | 250 |
| head | 3 | pass | 0.713 | 138 |
| work | 3 | pass | 1.001 | 223 |

**Tally:** head 3/3  work 3/3  — total $5.06

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Head 3 of 3, work 3 of 3 on the oracle with its new checks (the Evaluation criteria section kept; no fixed-name ownership input in a shared temp folder): the committed text already passes, the work arm cost more ($0.99 against $0.70 a run, n=3), and the `plan` and `finalize-plan` sentences of this round do not ship. The new checks stay.

Transcripts (not committed): `<tmp>`
