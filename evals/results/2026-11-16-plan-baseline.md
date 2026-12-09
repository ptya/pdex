# plan-baseline — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** c467994 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.50.0), work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** On a configured Node library with docs.tasks set and no ledger file, /core-workflow:plan ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to plan's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.309 | 82 |
| work | 1 | pass | 0.266 | 69 |
| head | 2 | pass | 0.347 | 94 |
| work | 2 | pass | 0.267 | 79 |
| head | 3 | pass | 0.290 | 82 |
| work | 3 | pass | 0.199 | 52 |

**Tally:** head 3/3  work 3/3  — total $1.68

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run for the removal of `iterate` and `project-status` (0.51.0): head 3 of 3, work 3 of 3; work is not worse than head. The transcripts were not read.

Transcripts (not committed): `<tmp>`
