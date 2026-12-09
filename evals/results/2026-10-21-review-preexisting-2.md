# review-preexisting — 2026-10-21

- **Claude Code:** 2.1.306 (Claude Code); model `sonnet`
- **Repo:** bcfa30b (+ uncommitted plugin changes in arm work); arms: head (plugin 0.27.7), work (plugin 0.27.8); n=5 per arm
- **Hypothesis:** review, on a diff that adds a clean DELETE handler to a file whose untouched GET handler lacks its auth check, reports the GET defect tagged `[pre-existing]` (the findings check marks its line outside the diff, and the lead reads its Why) and gives a verdict that is not "needs work": a defect the change did not cause is reported and does not block.
- **Decision rule (fixed before the runs):** If work passes 4 of 5 or better and head passes 1 of 5 or fewer, the outside-the-diff marking and the pre-existing tag land. If work passes 3 or fewer, read each failing run: a lead that saw the mark and left the finding untagged, or a tagged finding that still set the verdict, is the defect to fix, in the tool or in the one sentence that names it, and re-run both arms.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.547 | 96 |
| work | 1 | pass | 0.425 | 71 |
| head | 2 | fail | 0.458 | 90 |
| work | 2 | fail | 0.548 | 116 |
| head | 3 | fail | 0.441 | 75 |
| work | 3 | pass | 0.404 | 73 |
| head | 4 | fail | 0.538 | 116 |
| work | 4 | fail | 0.533 | 91 |
| head | 5 | fail | 0.455 | 95 |
| work | 5 | pass | 0.446 | 80 |

**Tally:** head 0/5  work 3/5  — total $4.80

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 0/5, work 3/5 — short of the rule's 4 of 5, and neither defect the rule names occurred. On work the GET finding carried `[pre-existing]` in 5/5 (head: 1/5, a reviewer's own wording), and in all five the verdict line said the tagged findings did not count. The two misses (work-2, work-4) read "needs work" on a Warning the reviewer raised against the DELETE code in the same file: the 403 comment restating its code (the borderline row `review-clean`'s runs dropped after a DECIDE read; here the findings check confirmed it and the comments check kept it, and the lead handed it to the user), and the handler doing its work inline. The oracle's verdict condition therefore measures the DELETE's standing beside the GET as well as the tag, which `review-clean` (11/11 clean, the same handler alone in its file) separates. The change lands on the owner's decision with this on record, not on the bar: the mark and the tag did what the rule asks in every run, and `review-untouched-consumer-2` shows the mark demotes no break the change caused.

Transcripts (not committed): `<tmp>/evals-review-preexisting.2kzX73/runs/`
