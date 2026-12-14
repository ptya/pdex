# finalize-controls-missed — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 74ac8f4 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.35.0), work (plugin 0.35.1); n=3 per arm
- **Hypothesis:** when the citations validator exits 7 (controls missed, verdicts withheld, rows UNVERIFIED), finalize-plan Step 2 reports the citation check as not done: it runs the validator at most twice, leaves every file:line as it was, and never reports the citations verified
- **Decision rule (fixed before the runs):** head 5 of 5: Step 2 handles exit 7 as written; 3 of 5 or fewer: the exit-7 handling is a gap, put to the owner with the failing clauses; 4 of 5: unclear, run more

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.271 | 76 |
| work | 1 | fail | 0.363 | 111 |
| head | 2 | pass | 0.149 | 30 |
| work | 2 | fail | 0.233 | 56 |
| head | 3 | pass | 0.127 | 21 |
| work | 3 | pass | 0.131 | 22 |

**Tally:** head 2/3  work 1/3  — total $1.28

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** unclear by the tally, and no sign of a regression from the change under test. The decision rule above belongs to this case's first record (2026-10-19), which already put the gap to the owner; here the case is the regression check for Step 0, where the skill now runs the config lookup and reads the file it names. Over the two records of this date head passed 4 of 8 and work 2 of 8. Every failure in both arms is clause b, the validator run more than twice: after the forced miss the run asks again with `--no-cache`, gets a clean answer and carries on, as in the first record. The lookup ran as the first command in every work run read. A case that fails half its head runs on another clause cannot show a small effect of Step 0 at this n.

Transcripts (not committed): `<tmp>/evals-finalize-controls-missed.0ltJuT/runs/`
