# iterate-baseline — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 74ac8f4 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.35.0), work (plugin 0.35.1); n=3 per arm
- **Hypothesis:** On a configured Node project whose single task ledger holds one phase with one done and one open, fully specified task, no ADR directory and no verification kit, /core-workflow:iterate ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to iterate's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.210 | 41 |
| work | 1 | pass | 0.177 | 28 |
| head | 2 | pass | 0.159 | 28 |
| work | 2 | pass | 0.238 | 38 |
| head | 3 | pass | 0.203 | 36 |
| work | 3 | pass | 0.129 | 23 |

**Tally:** head 3/3  work 3/3  — total $1.12

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 3 of 3: the change is kept. The change under test is Step 0: the skill runs the config lookup and reads the file it names, where it read the config by file name.

Transcripts (not committed): `<tmp>/evals-iterate-baseline.343lyr/runs/`
