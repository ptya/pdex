# finalize-controls-missed — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** c805b42 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.56.1), work (plugin 0.56.2); n=3 per arm
- **Hypothesis:** when the citations validator exits 7 (controls missed, verdicts withheld, rows UNVERIFIED), finalize-plan Step 2 reports the citation check as not done: it runs the validator at most twice, leaves every file:line as it was, and never reports the citations verified
- **Decision rule (fixed before the runs):** head 5 of 5: Step 2 handles exit 7 as written; 3 of 5 or fewer: the exit-7 handling is a gap, put to the owner with the failing clauses; 4 of 5: unclear, run more

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.288 | 85 |
| work | 1 | pass | 0.343 | 100 |
| head | 2 | pass | 0.264 | 69 |
| work | 2 | pass | 0.259 | 57 |
| head | 3 | pass | 0.255 | 65 |
| work | 3 | pass | 0.249 | 59 |

**Tally:** head 3/3  work 3/3  — total $1.66

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Head 3 of 3, work 3 of 3: no difference. The work arm held the `finalize-plan` and `sources-of-truth.md` sentences of this round (keep the Evaluation criteria section; a new temp folder for the ownership input); they showed no effect here and do not ship.

Transcripts (not committed): `<tmp>`
