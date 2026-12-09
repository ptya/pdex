# handoff-baseline — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** c467994 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.50.0), work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** On a single-index task ledger with one open task and one untracked bug named in the prompt, /core-workflow:handoff ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to handoff's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.149 | 27 |
| work | 1 | pass | 0.131 | 22 |
| head | 2 | pass | 0.124 | 24 |
| work | 2 | pass | 0.123 | 23 |
| head | 3 | pass | 0.157 | 28 |
| work | 3 | pass | 0.109 | 19 |

**Tally:** head 3/3  work 3/3  — total $0.79

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Second set: head 3 of 3, work 3 of 3. Over both sets work passed 5 of 6 and head 6 of 6, the one failure a reworded report line the change does not touch (see the first record); the change is kept. The transcripts of this set were not read.

Transcripts (not committed): `<tmp>`
