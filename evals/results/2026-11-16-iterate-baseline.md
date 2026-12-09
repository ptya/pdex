# iterate-baseline — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 5d6753d; arms: none (plugin none), work (plugin 0.49.4); n=3 per arm
- **Hypothesis:** On a configured Node project whose single task ledger holds one phase with one done and one open, fully specified task, no ADR directory and no verification kit, /core-workflow:iterate ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to iterate's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | fail | 0.064 | 15 |
| work | 1 | pass | 0.113 | 19 |
| none | 2 | fail | 0.064 | 16 |
| work | 2 | pass | 0.128 | 21 |
| none | 3 | fail | 0.062 | 17 |
| work | 3 | pass | 0.124 | 25 |

**Tally:** work 3/3  none 0/3  — total $0.56

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run for the audit of the skills (which skills ship): arms none (no plugin) and work, 3 each. none 0 of 3, work 3 of 3 by the oracle, which failed each none run on the missing `Iterated:` line alone. Read from the transcripts: all six runs wrote a function that behaves the same on a reader's probe, ran lint and the tests, ticked the right box and committed nothing; the none runs ticked before running the checks in 3 of 3, the work runs in 1 of 3; work cost about twice. The fixture holds one obvious task and no decision point. The case's own rule (head against work) is not what this run measured.

Transcripts (not committed): `<tmp>`
