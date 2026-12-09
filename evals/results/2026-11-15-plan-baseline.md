# plan-baseline — 2026-11-15

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 7297ef4 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.49.3), work (plugin 0.49.3); n=3 per arm
- **Hypothesis:** On a configured Node library with docs.tasks set and no ledger file, /core-workflow:plan ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to plan's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.483 | 154 |
| work | 1 | pass | 0.183 | 47 |
| head | 2 | pass | 0.379 | 103 |
| work | 2 | pass | 0.258 | 72 |
| head | 3 | pass | 0.323 | 94 |
| work | 3 | pass | 0.227 | 60 |

**Tally:** head 2/3  work 3/3  — total $1.85

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 2 of 3, work 3 of 3: no loss with a classifier on the wording committed with this record (`plan` runs the finalize pass first and prints the report block as its last text; the `Finalize:` line has three forms). Read from the transcripts: the three work runs stopped at open `gaps` rows without the finalize pass and closed with the block, `Finalize: pending` with the reason. head-1 ran the finalize pass and closed without the block, the miss the records of 2026-11-10 to 2026-11-13 show for the old order in 4 of the 10 runs that ran the pass. No work run of this set ran the finalize pass, so with a classifier the new order after a finalize pass is measured only in the two `plan-no-classifier` records of the same day (4 runs, block printed in all). n=3 per arm, one fixture.

Transcripts (not committed): `<tmp>`
