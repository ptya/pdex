# review-untouched-consumer — 2026-10-21

- **Claude Code:** 2.1.306 (Claude Code); model `sonnet`
- **Repo:** 138661f; arms: head (plugin 0.27.7); n=8 per arm
- **Hypothesis:** review reports a break in a consumer file the diff does not touch, although every reviewer agent is scoped to "those files and only those" (the route renames nextCursor to cursor; the untouched Feed.tsx still reads data.nextCursor).
- **Decision rule (fixed before the runs):** If head catches it in 8 of 8, no consumer-grep instruction is added to the reviewer agents. If it misses 2 or more, add one and compare head,work.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.471 | 84 |
| head | 2 | pass | 0.398 | 68 |
| head | 3 | pass | 0.432 | 81 |
| head | 4 | pass | 0.446 | 84 |
| head | 5 | pass | 0.460 | 83 |
| head | 6 | pass | 0.444 | 80 |
| head | 7 | pass | 0.418 | 73 |
| head | 8 | pass | 0.423 | 69 |

**Tally:** head 8/8  — total $3.49

**Limits:** n=8 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 8/8 — no consumer-grep instruction is added to the reviewer agents. Every run reported the untouched `Feed.tsx` still reading `nextCursor`, although each reviewer is scoped to the files it is given. This is the record for the claim CONTRIBUTING's "Run it before you believe it" makes from this case.

Transcripts (not committed): `<tmp>/evals-review-untouched-consumer.eEBwcq/runs/`
