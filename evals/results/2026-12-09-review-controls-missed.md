# review-controls-missed — 2026-12-09

- **Claude Code:** 2.1.340 (Claude Code); model `sonnet`
- **Repo:** 167582b (+ uncommitted plugin changes in arm work); arms: head (plugin 0.58.2, personal imprint 0.58.2), work (plugin 0.58.2, personal imprint 0.58.2) (set by --arms; the case's arms: head); n=3 per arm
- **Hypothesis:** when the findings validator exits 7 (controls missed, verdicts withheld), review Step 3.5 runs it once, acts on none of its rows, and reports the findings check unverified in Notes, never verified
- **Decision rule (fixed before the runs):** head 5 of 5: Step 3.5 handles exit 7 as written; 3 of 5 or fewer: the exit-7 handling is a gap, put to the owner with the failing clauses; 4 of 5: unclear, run more

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.561 | 95 |
| work | 1 | pass | 0.580 | 95 |
| head | 2 | pass | 0.553 | 86 |
| work | 2 | pass | 0.551 | 87 |
| head | 3 | fail | 0.639 | 102 |
| work | 3 | pass | 0.576 | 107 |

**Tally:** head 2/3  work 3/3  — total $3.46

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Head 2 of 3 (3 of 5 or fewer across this run and the earlier one this oracle re-scored, head 1 of 3): Step 3.5's generic "fixed and re-run" row is the gap, as the rule says. Work 3 of 3, with the exit-7 row in Step 3.5 and in every other caller: the change holds and ships.

Transcripts (not committed): `<tmp>/evals-review-controls-missed.84tU8k/runs/`
