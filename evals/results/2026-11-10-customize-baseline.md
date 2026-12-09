# customize-baseline — 2026-11-10

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** a3b4640; arms: head (plugin 0.34.1); n=3 per arm
- **Hypothesis:** On a configured Node project with no extensions registered, /core-workflow:customize ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to customize's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.094 | 23 |
| head | 2 | fail | 0.089 | 16 |
| head | 3 | fail | 0.074 | 12 |

**Tally:** head 0/3  — total $0.26

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** not a measurement of the skill. A headless session refuses every write under the project's `.claude/`; each run reported its extension file and config as "not written, permission denied". The case now sets `approveProjectClaudeDir` and is run again; the second record of this date is the baseline.

Transcripts (not committed): `<tmp>/evals-customize-baseline.YKFFlu/runs/`
