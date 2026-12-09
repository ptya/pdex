# init-baseline — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 9843c7e (+ uncommitted plugin changes in arm work); arms: head (plugin 0.38.1), work (plugin 0.39.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.312 | 53 |
| work | 1 | pass | 0.240 | 30 |
| head | 2 | fail | 0.267 | 46 |
| work | 2 | pass | 0.276 | 37 |
| head | 3 | fail | 0.333 | 48 |
| work | 3 | pass | 0.251 | 34 |

**Tally:** head 0/3  work 3/3  — total $1.68

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the change lands. Work 3 of 3: each run wrote `classifier` as `typesafe` from the prompt's answer and printed the `Classifier:` line, with no interview step added to `init`, whose Step 6 asks for every schema field the earlier steps did not cover. Head 0 of 3, each failing only on the new requirement (the written config holds no `classifier`), which the head plugin cannot meet: the case was edited for this change in 9843c7e, so head is no baseline in this record. No work run tried to create `.claude/rules/` itself; one head run of three did.

Transcripts (not committed): `<tmp>/evals-init-baseline.b5oKGT/runs/`
