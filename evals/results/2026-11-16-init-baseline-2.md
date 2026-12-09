# init-baseline — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** e9c6522 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.49.4), work (plugin 0.50.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.272 | 54 |
| work | 1 | pass | 0.288 | 47 |
| head | 2 | pass | 0.318 | 54 |
| work | 2 | pass | 0.344 | 53 |
| head | 3 | pass | 0.259 | 46 |
| work | 3 | pass | 0.294 | 39 |

**Tally:** head 3/3  work 3/3  — total $1.77

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run on the final tree of the 0.50.0 change (the skill `customize` gone, the skill `help` added): head 3 of 3, work 3 of 3 by the oracle. The transcripts of this set were not read; those of the first set of the day were.

Transcripts (not committed): `<tmp>`
