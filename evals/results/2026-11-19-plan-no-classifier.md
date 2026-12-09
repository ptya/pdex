# plan-no-classifier — 2026-11-19

- **Claude Code:** 2.1.328 (Claude Code); model `sonnet`
- **Repo:** 63b65b7; arms: work (plugin 0.57.0, personal imprint 0.57.0); n=3 per arm
- **Hypothesis:** On the plan-baseline fixture with "classifier": "none" in its workflow config, /core-workflow:plan runs its Phase 2.5 validators; each one with items to judge exits 9 and prints its HANDED OVER line; the session then starts a subagent that writes the answers file, runs the same validator again with --answers and gets back a result that is not an exit 10 (a call the harness refused, an error result that is no "Exit code" or a denied permission, is not that run), reaches Phase 3 (the plan document carries an Evaluation criteria section, its heading of any level and letter case, with at least one non-blank line under the heading before the next heading, which the finalize pass at plan's end keeps), writes the plan document its Feature scoped: block names, and prints that report block; no ownership run of the finalize pass reads a candidates file kept directly in a shared temp folder under a fixed name (/tmp/<name>, $TMPDIR/<name>, or <name> in the resolved temp folder) or kept in a folder that an mktemp -d call without an X template made under a fixed name directly in one of those (a -p or --tmpdir folder is the parent of a relative template, never the made folder); within one command, a leading $NAME or ${NAME} set earlier to a literal path or to a whole $(mktemp -d <template with no X>), and a bare file name after a cd to either, are read as that path.
- **Decision rule (fixed before the runs):** Work arm only, n=3. 3 of 3 pass: the skills' hand-over procedure runs end to end on this fixture. A run in which no validator result carries the HANDED OVER line did not measure the hand-over path (the config did not reach the validator, or Phase 2.5 was skipped) and is reported as such, not as a pass or a fail of the procedure. Any other failure names every missing part (the subagent, the --answers run, the plan document with its Evaluation criteria section, the report block, or an ownership input kept directly in a shared temp folder under a fixed name or in a fixed-name folder an mktemp -d call made there) and counts against the procedure. The document's section is read from the final tree only, as a heading Evaluation criteria of any level and letter case with a non-blank line under it before the next heading: a session whose Write, Edit or Bash call wrote an Evaluation criteria heading and whose final tree lacks the section fails, and the verdict names the drop whatever else fails. Any other ownership input passes, and a run with no ownership call is not failed for it. Anything short of 3 of 3 is unclear and reported as observed; n=3 decides no prose change on its own.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 2.041 | 328 |
| work | 2 | pass | 1.403 | 217 |
| work | 3 | pass | 1.151 | 174 |

**Tally:** work 3/3  — total $4.60

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3. The set was made because (c) no longer counts a refused rerun and (f) fails more shapes of a fixed temp folder. Read from the oracle alone; no transcript was read. The runs were made on the tree of the commit this record comes with, at a snapshot that is in no repository (the Repo line's name) and at the number 0.57.0, before the version digit moved; the work arm only, so no before-and-after comparison.

Transcripts (not committed): `<tmp>/evals-plan-no-classifier.VPJaNv/runs/`
