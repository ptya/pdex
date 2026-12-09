# plan-baseline — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** e40f155 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.45.0); n=3 per arm
- **Hypothesis:** On a configured Node library with docs.tasks set and no ledger file, /core-workflow:plan ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to plan's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.178 | 47 |
| work | 2 | pass | 0.344 | 96 |
| work | 3 | pass | 0.351 | 99 |

**Tally:** work 3/3  — total $0.87

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 on the wording committed with this record: the sentence of the record before, split in two for the prose ratchet ("... does not hold Phase 3. Nor does a check reported `unverified`. Phase 3 does not start with an open `FIX` row."). Read from the replies: all three carry the report block; work-1 stopped at the open `gaps` rows without the finalize pass, work-2 and work-3 ran it and reported the refused stamp. With the two records before: head 3 of 3, the first sentence 1 of 3, the reworded one 3 of 3 twice. n=3 per arm, one fixture.

Transcripts (not committed): `<tmp>`
