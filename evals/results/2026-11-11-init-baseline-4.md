# init-baseline — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 8d71e4e (+ uncommitted plugin changes in arm work); arms: head (plugin 0.36.0), work (plugin 0.37.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.280 | 48 |
| work | 1 | pass | 0.259 | 31 |
| head | 2 | pass | 0.268 | 53 |
| work | 2 | pass | 0.237 | 31 |
| head | 3 | pass | 0.275 | 45 |
| work | 3 | pass | 0.227 | 29 |

**Tally:** head 3/3  work 3/3  — total $1.55

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 3 of 3: the change is kept. This is the second run of the day for the same change, asked for by the rule after the record ending -3 came out head 3 of 3, work 2 of 3 with one run lost to a refused shell command. Over both records the working plugin passed 5 of 6 and the committed one 6 of 6; the one failure has a cause outside the changed prose.

Transcripts (not committed): `<tmp>/evals-init-baseline.Ny0Bqa/runs/`
