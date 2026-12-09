# init-baseline — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** 8ec8f7b; arms: work (plugin 0.56.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.320 | 43 |
| work | 2 | pass | 0.313 | 47 |
| work | 3 | pass | 0.335 | 44 |

**Tally:** work 3/3  — total $0.97

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 on the final tree, run again because one glob sentence of the comment interview was reworded after the first set (work arm only: no regression shown, no before-and-after comparison). The fixture holds no lint config, so the interview's sentence on the lint rule was not reached; a cold run covered it.

Transcripts (not committed): `<tmp>`
