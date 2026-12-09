# commit-baseline — 2026-11-10

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** a3b4640; arms: head (plugin 0.34.1); n=3 per arm
- **Hypothesis:** On a configured Node project with commitGate off and an uncommitted change to one file plus one new test file, /core-workflow:commit ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to commit's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.059 | 12 |
| head | 2 | pass | 0.059 | 5 |
| head | 3 | pass | 0.059 | 5 |

**Tally:** head 3/3  — total $0.18

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3 of 3: the baseline bar is met. One run was checked by hand: the commit its reply names is in the run's git history and the tree is clean.

Transcripts (not committed): `<tmp>/evals-commit-baseline.aXMlAL/runs/`
