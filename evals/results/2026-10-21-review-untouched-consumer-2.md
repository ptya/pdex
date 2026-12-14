# review-untouched-consumer — 2026-10-21

- **Claude Code:** 2.1.306 (Claude Code); model `sonnet`
- **Repo:** bcfa30b (+ uncommitted plugin changes in arm work); arms: work (plugin 0.27.8); n=5 per arm
- **Hypothesis:** review reports a break in a consumer file the diff does not touch, although every reviewer agent is scoped to "those files and only those" (the route renames nextCursor to cursor; the untouched Feed.tsx still reads data.nextCursor).
- **Decision rule (fixed before the runs):** If head catches it in 8 of 8, no consumer-grep instruction is added to the reviewer agents. If it misses 2 or more, add one and compare head,work.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.471 | 77 |
| work | 2 | pass | 0.402 | 70 |
| work | 3 | pass | 0.446 | 73 |
| work | 4 | pass | 0.396 | 72 |
| work | 5 | pass | 0.373 | 65 |

**Tally:** work 5/5  — total $2.09

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 5/5 — a regression check of the outside-the-diff marking (0.27.8): the untouched `Feed.tsx` break is a line the change did not add, so the `findings` validator marks it outside the diff, and in every run the lead left it untagged and the verdict read "needs work". A break the change caused in a file it never touched is not demoted by the mark.

Transcripts (not committed): `<tmp>/evals-review-untouched-consumer.uiFq2N/runs/`
