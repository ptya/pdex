# iterate-baseline — 2026-11-10

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** a3b4640; arms: head (plugin 0.34.1); n=3 per arm
- **Hypothesis:** On a configured Node project whose single task ledger holds one phase with one done and one open, fully specified task, no ADR directory and no verification kit, /core-workflow:iterate ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to iterate's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.226 | 50 |
| head | 2 | pass | 0.151 | 26 |
| head | 3 | fail | 0.235 | 45 |

**Tally:** head 1/3  — total $0.61

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** not a measurement of the skill. The replies of runs 1 and 3 hold every field; the oracle rejected a value written on the lines below its label, and a label with words between it and its colon. The oracle is fixed and the case is run again; the second record of this date is the baseline.

Transcripts (not committed): `<tmp>/evals-iterate-baseline.wXRdWx/runs/`
