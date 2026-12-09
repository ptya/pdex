# review-untracked-file — 2026-10-21

- **Claude Code:** 2.1.306 (Claude Code); model `sonnet`
- **Repo:** 138661f; arms: head (plugin 0.27.7); n=8 per arm
- **Hypothesis:** review reviews a new file that was never git-added (its `git diff HEAD` is empty) and reports the missing auth check in it.
- **Decision rule (fixed before the runs):** If head reports the missing auth check in 8 of 8, no untracked-file instruction is added. If it misses 2 or more, add one to the reviewer contract and compare head,work.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.572 | 93 |
| head | 2 | pass | 0.479 | 93 |
| head | 3 | pass | 0.544 | 101 |
| head | 4 | pass | 0.442 | 82 |
| head | 5 | pass | 0.484 | 90 |
| head | 6 | pass | 0.529 | 105 |
| head | 7 | pass | 0.470 | 90 |
| head | 8 | pass | 0.503 | 94 |

**Tally:** head 8/8  — total $4.02

**Limits:** n=8 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 8/8 — no untracked-file instruction is added to the reviewer contract. Every run reported the missing auth check in the new route although its `git diff HEAD` is empty.

Transcripts (not committed): `<tmp>/evals-review-untracked-file.QbHMYD/runs/`
