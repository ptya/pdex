# init-baseline — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 59b184c (+ uncommitted plugin changes in arm work); arms: head (plugin 0.34.3), work (plugin 0.35.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.270 | 43 |
| work | 1 | pass | 0.238 | 31 |
| head | 2 | pass | 0.279 | 46 |
| work | 2 | pass | 0.230 | 29 |
| head | 3 | pass | 0.278 | 52 |
| work | 3 | pass | 0.247 | 31 |

**Tally:** head 3/3  work 3/3  — total $1.54

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 3 of 3: the change is kept. The change under test is the plan-store wording of Steps 5 and 6 (the offer of the word `uncommitted`, the apply call and the allow-rule check). The fixture records `docs.tasks` as `null`, so these runs show the rewording costs nothing on a project that keeps no plans. The path that records `uncommitted` is not in this fixture; it was run once cold in a throwaway project with a scratch home folder: the config was written with the word, the store and its README were created, the rule check reported both rules absent, and the run stopped at the question to the owner without writing the settings file.

Transcripts (not committed): `<tmp>/evals-init-baseline.mokHRs/runs/`
