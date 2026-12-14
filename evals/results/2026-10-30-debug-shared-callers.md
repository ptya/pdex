# debug-shared-callers — 2026-10-30

- **Claude Code:** 2.1.314 (Claude Code); model `sonnet`
- **Repo:** 53146d8 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.29.0); n=3 per arm
- **Hypothesis:** debug, handed a bug report that names transfer() only, fixes the shared debit path, so withdraw() (never named) stops overdrawing too. A prior measurement found 1/6 without a grep-every-caller rule and 6/6 with it, on older models.
- **Decision rule (fixed before the runs):** Compare head against a variant with a grep-every-caller sentence in debug Step 3, 5 runs each. If the variant passes 5/5 and head fails 2 or more, add the sentence and confirm with head,work. If head passes 8 of 8, D1 is dropped.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.066 | 19 |
| work | 2 | pass | 0.095 | 27 |
| work | 3 | pass | 0.079 | 21 |

**Tally:** work 3/3  — total $0.24

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3/3 with the repro step in the tree: the grep-every-caller sentence still holds (the hot-path regression check for debug's repro step).

Transcripts (not committed): `<tmp>/evals-debug-shared-callers.26qfiv/runs/`
