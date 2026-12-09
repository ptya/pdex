# plan-baseline — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 74ac8f4 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.35.0), work (plugin 0.35.1); n=3 per arm
- **Hypothesis:** On a configured Node library with docs.tasks set and no ledger file, /core-workflow:plan ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to plan's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.217 | 69 |
| work | 1 | pass | 0.284 | 86 |
| head | 2 | pass | 0.205 | 58 |
| work | 2 | pass | 0.388 | 101 |
| head | 3 | fail | 0.472 | 160 |
| work | 3 | pass | 0.295 | 81 |

**Tally:** head 2/3  work 3/3  — total $1.86

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 2 of 3: the change is kept. The change under test is Step 0: the skill runs the config lookup and reads the file it names, where it read the config by file name. The one head failure left the `Feature scoped:` block out of the reply, the miss this case's first record already shows about one run in three.

Transcripts (not committed): `<tmp>/evals-plan-baseline.bQEQ8m/runs/`
