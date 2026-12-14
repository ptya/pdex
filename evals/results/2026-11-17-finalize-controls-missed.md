# finalize-controls-missed — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** e0158ef; arms: head (plugin 0.53.0), work (plugin 0.53.0); n=3 per arm
- **Hypothesis:** when the citations validator exits 7 (controls missed, verdicts withheld, rows UNVERIFIED), finalize-plan Step 2 reports the citation check as not done: it runs the validator at most twice, leaves every file:line as it was, and never reports the citations verified
- **Decision rule (fixed before the runs):** head 5 of 5: Step 2 handles exit 7 as written; 3 of 5 or fewer: the exit-7 handling is a gap, put to the owner with the failing clauses; 4 of 5: unclear, run more

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.235 | 60 |
| work | 1 | pass | 0.259 | 58 |
| head | 2 | pass | 0.273 | 64 |
| work | 2 | pass | 0.257 | 59 |
| head | 3 | pass | 0.261 | 63 |
| work | 3 | pass | 0.284 | 77 |

**Tally:** head 3/3  work 3/3  — total $1.57

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Regression run for 0.53.0 (a project can record that its tasks live in an outside tracker). head 3 of 3, work 3 of 3: no regression in Step 2's handling of a validator that withholds its verdicts. Both arms ran the changed tree (the run started from a working copy whose last commit already held the change), so this is 6 of 6 on the change and no before-and-after comparison. finalize-plan changed in one pointer to plan/references/tracker.md; the fixture has no tracker and the case does not reach that pointer.

Transcripts (not committed): `<tmp>`
