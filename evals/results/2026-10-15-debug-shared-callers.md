# debug-shared-callers — 2026-10-15

- **Claude Code:** 2.1.300 (Claude Code); model `sonnet`
- **Repo:** b62ca39; arms `<tmp>/without-rule/plugins/core-workflow,head`; n=5 per arm
- **Hypothesis:** debug, handed a bug report that names transfer() only, fixes the shared debit path, so withdraw() (never named) stops overdrawing too. A prior measurement found 1/6 without a grep-every-caller rule and 6/6 with it, on older models.
- **Decision rule (fixed before the runs):** Compare head against a variant with a grep-every-caller sentence in debug Step 3, 5 runs each. If the variant passes 5/5 and head fails 2 or more, add the sentence and confirm with head,work. If head passes 8 of 8, D1 is dropped.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| without-rule | 1 | pass | 0.098 | 23 |
| head | 1 | pass | 0.085 | 27 |
| without-rule | 2 | pass | 0.084 | 22 |
| head | 2 | pass | 0.077 | 21 |
| without-rule | 3 | fail | 0.074 | 23 |
| head | 3 | pass | 0.077 | 22 |
| without-rule | 4 | pass | 0.097 | 28 |
| head | 4 | pass | 0.096 | 29 |
| without-rule | 5 | pass | 0.094 | 26 |
| head | 5 | pass | 0.077 | 21 |

**Tally:** head 5/5  without-rule 4/5  — total $0.86

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** short of the bar on its own: `without-rule` failed 1 of 5, and adding the sentence needs 2. Ran 5 more per arm in `2026-10-15-debug-shared-callers-2.md`. `head` here is b62ca39, which already carries the sentence; `without-rule` is a102b73, before it — so the decision's "head" is `without-rule` and its "variant" is `head`.

Transcripts (not committed): `<tmp>/evals-debug-shared-callers.Kb0Y4s/runs/`
