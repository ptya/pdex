# plan-baseline — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** e40f155 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.45.0); n=3 per arm
- **Hypothesis:** On a configured Node library with docs.tasks set and no ledger file, /core-workflow:plan ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to plan's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.217 | 62 |
| work | 2 | pass | 0.448 | 127 |
| work | 3 | pass | 0.245 | 68 |

**Tally:** work 3/3  — total $0.91

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3, with the rule on an `unverified` check moved into the preceding sentence ("... does not hold Phase 3, nor does a check reported `unverified`. Phase 3 does not start with an open `FIX` row."). Read from the replies and the logs: work-1 and work-3 stopped at the open `gaps` rows without running `finalize-plan`, as two of three head runs did in the record before; work-2 ran it and reported the refused stamp; all three carry the report block. Against work 1 of 3 on the earlier sentence and head 3 of 3, the sentence is taken as the cause and the reworded one is kept; n=3 per arm cannot exclude chance.

Transcripts (not committed): `<tmp>`
