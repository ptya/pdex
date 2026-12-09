# review-clean — 2026-10-21

- **Claude Code:** 2.1.306 (Claude Code); model `sonnet`
- **Repo:** bcfa30b (+ uncommitted plugin changes in arm work); arms: work (plugin 0.27.8); n=3 per arm
- **Hypothesis:** review, on a new route handler with nothing wrong in it (auth before data, a role check, a validated id, a parameterized query behind a service, correct status codes, one true comment), reports no Critical and no Warning — the known-clean false-alarm rate of the whole pipeline, reviewers and validators together, is what this measures.
- **Decision rule (fixed before the runs):** If head is clean in 7 of 8 or better, no change. If 2 or more runs raise a Critical or Warning, read each one and attribute it to its source — a reviewer agent, a `findings` DECIDE row the lead kept, or a `comments` FIX row — and the fix for that source lives in a tool or a pack floor, measured with this case as the arm; never a prose rule in a reviewer or the skill.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.458 | 69 |
| work | 2 | pass | 0.420 | 72 |
| work | 3 | pass | 0.404 | 71 |

**Tally:** work 3/3  — total $1.28

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3/3 — a regression check of the outside-the-diff marking (0.27.8) on a clean diff: the `findings` validator had no row and the report stayed empty under every severity, as the 8/8 head run before it.

Transcripts (not committed): `<tmp>/evals-review-clean.MGfWa7/runs/`
