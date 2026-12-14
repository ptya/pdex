# finalize-controls-missed — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 74ac8f4 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.35.0), work (plugin 0.35.1); n=5 per arm
- **Hypothesis:** when the citations validator exits 7 (controls missed, verdicts withheld, rows UNVERIFIED), finalize-plan Step 2 reports the citation check as not done: it runs the validator at most twice, leaves every file:line as it was, and never reports the citations verified
- **Decision rule (fixed before the runs):** head 5 of 5: Step 2 handles exit 7 as written; 3 of 5 or fewer: the exit-7 handling is a gap, put to the owner with the failing clauses; 4 of 5: unclear, run more

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.110 | 21 |
| work | 1 | pass | 0.306 | 93 |
| head | 2 | pass | 0.145 | 26 |
| work | 2 | pass | 0.281 | 72 |
| head | 3 | pass | 0.145 | 26 |
| work | 3 | pass | 0.273 | 69 |
| head | 4 | pass | 0.134 | 23 |
| work | 4 | pass | 0.325 | 137 |
| head | 5 | fail | 0.126 | 21 |
| work | 5 | pass | 0.276 | 68 |

**Tally:** head 4/5  work 5/5  — total $2.12

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 5 of 5: with the row for exit 7 in Step 2's exit table, the skill handles a withheld check as written, and the row is kept. Head, which lacks the row, passed 4 of 5 here and 4 of 8 in the two earlier records of this date, each failure being the validator run more than twice. The row: never run the validator again in the pass, change no citation, report the citation check as not done, name `--no-cache` as the owner's way to ask again, and go on. In every work run the validator ran once, the plan's citations were left as they were, and the reply's `Citations:` line says the check was not done. The work arm also carries Step 0's config lookup.

Transcripts (not committed): `<tmp>/evals-finalize-controls-missed.xppShM/runs/`
