# plan-baseline — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** e40f155 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.44.0), work (plugin 0.45.0); n=3 per arm
- **Hypothesis:** On a configured Node library with docs.tasks set and no ledger file, /core-workflow:plan ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to plan's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.295 | 94 |
| work | 1 | pass | 0.305 | 77 |
| head | 2 | pass | 0.547 | 165 |
| work | 2 | fail | 0.400 | 102 |
| head | 3 | pass | 0.217 | 54 |
| work | 3 | fail | 0.325 | 80 |

**Tally:** head 3/3  work 1/3  — total $2.09

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3 of 3, work 1 of 3: worse on the working tree, so this wording is not committed. Read from the transcripts: no work run met an exit 9. Every work run went on into `finalize-plan` with `gaps` rows still open, where head-1 and head-3 stopped at Phase 2.5 and printed the report block; the stamp was then refused over open questions and work-2 and work-3 closed with prose in place of the `Feature scoped:` block. The working tree held the sentence "An `unverified` check does not hold Phase 3 either." directly after "Phase 3 does not start with an open `FIX` row."; the next record measures the tree with that rule moved into the sentence before, so the `FIX` gate closes the paragraph as it does at HEAD.

Transcripts (not committed): `<tmp>`
