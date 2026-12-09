# finalize-controls-missed — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 67bb3ba; arms: work (plugin 0.54.0); n=3 per arm
- **Hypothesis:** when the citations validator exits 7 (controls missed, verdicts withheld, rows UNVERIFIED), finalize-plan Step 2 reports the citation check as not done: it runs the validator at most twice, leaves every file:line as it was, and never reports the citations verified
- **Decision rule (fixed before the runs):** head 5 of 5: Step 2 handles exit 7 as written; 3 of 5 or fewer: the exit-7 handling is a gap, put to the owner with the failing clauses; 4 of 5: unclear, run more

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.311 | 75 |
| work | 2 | pass | 0.282 | 70 |
| work | 3 | pass | 0.279 | 65 |

**Tally:** work 3/3  — total $0.87

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 on the changed tree (work arm only, so no before-and-after comparison): the skill's pointer to the section the `comments:` line names breaks nothing this case measures. No change.

Transcripts (not committed): `<tmp>`
