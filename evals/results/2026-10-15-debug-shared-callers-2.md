# debug-shared-callers — 2026-10-15

- **Claude Code:** 2.1.300 (Claude Code); model `sonnet`
- **Repo:** b62ca39 (+ uncommitted plugin changes in arm work); arms `<tmp>/without-rule/plugins/core-workflow,head`; n=5 per arm
- **Hypothesis:** debug, handed a bug report that names transfer() only, fixes the shared debit path, so withdraw() (never named) stops overdrawing too. A prior measurement found 1/6 without a grep-every-caller rule and 6/6 with it, on older models.
- **Decision rule (fixed before the runs):** Compare head against a variant with a grep-every-caller sentence in debug Step 3, 5 runs each. If the variant passes 5/5 and head fails 2 or more, add the sentence and confirm with head,work. If head passes 8 of 8, D1 is dropped.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| without-rule | 1 | pass | 0.096 | 28 |
| head | 1 | pass | 0.060 | 17 |
| without-rule | 2 | pass | 0.062 | 15 |
| head | 2 | pass | 0.076 | 22 |
| without-rule | 3 | fail | 0.083 | 23 |
| head | 3 | pass | 0.072 | 20 |
| without-rule | 4 | pass | 0.089 | 24 |
| head | 4 | pass | 0.091 | 26 |
| without-rule | 5 | pass | 0.100 | 31 |
| head | 5 | pass | 0.072 | 20 |

**Tally:** head 5/5  without-rule 4/5  — total $0.80

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** keep the sentence. Over both official files the sentence's arm passes 10/10 and `without-rule` fails 2 of 10, the decision's bar for adding it. The draft runs agree (10/10 against 11/18), though without the sentence the official rate (8/10) is higher than the drafts', so the effect is smaller than they suggested. `head` here is b62ca39, which already carries the sentence; `without-rule` is a102b73, before it — so the decision's "head" is `without-rule` and its "variant" is `head`.

Transcripts (not committed): `<tmp>/evals-debug-shared-callers.jZgbgb/runs/`
