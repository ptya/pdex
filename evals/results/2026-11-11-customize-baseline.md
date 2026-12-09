# customize-baseline — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 74ac8f4 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.35.0), work (plugin 0.35.1); n=3 per arm
- **Hypothesis:** On a configured Node project with no extensions registered, /core-workflow:customize ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to customize's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.079 | 14 |
| work | 1 | pass | 0.081 | 10 |
| head | 2 | pass | 0.075 | 10 |
| work | 2 | pass | 0.081 | 10 |
| head | 3 | pass | 0.073 | 9 |
| work | 3 | pass | 0.090 | 12 |

**Tally:** head 3/3  work 3/3  — total $0.48

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 3 of 3: the change is kept. The change under test is Step 0: the skill runs the config lookup and reads the file it names, where it read the config by file name. Steps 4 and 5 also changed: the default extension path comes from the lookup and the merge target is the file the lookup names.

Transcripts (not committed): `<tmp>/evals-customize-baseline.SQT2Z8/runs/`
