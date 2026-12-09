# iterate-baseline — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** e40f155 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.44.0), work (plugin 0.45.0); n=3 per arm
- **Hypothesis:** On a configured Node project whose single task ledger holds one phase with one done and one open, fully specified task, no ADR directory and no verification kit, /core-workflow:iterate ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to iterate's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.180 | 37 |
| work | 1 | pass | 0.115 | 21 |
| head | 2 | pass | 0.245 | 46 |
| work | 2 | pass | 0.112 | 19 |
| head | 3 | pass | 0.139 | 26 |
| work | 3 | pass | 0.123 | 23 |

**Tally:** head 3/3  work 3/3  — total $0.91

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3 of 3, work 3 of 3: no difference between the committed plugin and the working tree (0.45.0: the Step 0 key stop removed from four skills, a pointer to `agent-judge.md` at each validator call, the reworded `plans:` sentence in eleven skills). Read from the tallies and the oracle lines; no transcript was read, since no run failed. n=3 per arm, one fixture.

Transcripts (not committed): `<tmp>`
