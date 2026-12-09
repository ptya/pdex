# debug-shared-callers — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** e40f155 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.44.0), work (plugin 0.45.0); n=3 per arm
- **Hypothesis:** debug, handed a bug report that names transfer() only, fixes the shared debit path, so withdraw() (never named) stops overdrawing too. A prior measurement found 1/6 without a grep-every-caller rule and 6/6 with it, on older models.
- **Decision rule (fixed before the runs):** Compare head against a variant with a grep-every-caller sentence in debug Step 3, 5 runs each. If the variant passes 5/5 and head fails 2 or more, add the sentence and confirm with head,work. If head passes 8 of 8, D1 is dropped.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.127 | 29 |
| work | 1 | pass | 0.110 | 24 |
| head | 2 | pass | 0.115 | 25 |
| work | 2 | pass | 0.104 | 21 |
| head | 3 | pass | 0.123 | 26 |
| work | 3 | pass | 0.150 | 31 |

**Tally:** head 3/3  work 3/3  — total $0.73

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3 of 3, work 3 of 3: no difference between the committed plugin and the working tree (0.45.0: the Step 0 key stop removed from four skills, a pointer to `agent-judge.md` at each validator call, the reworded `plans:` sentence in eleven skills). Read from the tallies and the oracle lines; no transcript was read, since no run failed. n=3 per arm, one fixture.

Transcripts (not committed): `<tmp>`
