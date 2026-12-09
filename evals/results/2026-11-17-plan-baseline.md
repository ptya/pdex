# plan-baseline — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 0f060ae; arms: head (plugin 0.53.0), work (plugin 0.53.0); n=3 per arm
- **Hypothesis:** On a configured Node library with docs.tasks set and no ledger file, /core-workflow:plan ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to plan's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.261 | 77 |
| work | 1 | pass | 0.204 | 52 |
| head | 2 | pass | 0.223 | 61 |
| work | 2 | pass | 0.421 | 126 |
| head | 3 | pass | 0.406 | 129 |
| work | 3 | pass | 0.312 | 78 |

**Tally:** head 3/3  work 3/3  — total $1.83

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Regression run for 0.53.0 (a project can record that its tasks live in an outside tracker). head 3 of 3, work 3 of 3: no regression in plan. The fixture has no tracker; the tree of this run differs from the committed one only in parts a project without a tracker does not get (one sentence of the block's tracker part, the two tracker oracles), and such a project's block renders byte for byte as before.

Transcripts (not committed): `<tmp>`
