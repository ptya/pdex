# review-clean — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 5992a8c (+ uncommitted plugin changes in arm work); arms: head (plugin 0.49.4), work (plugin 0.50.0); n=3 per arm
- **Hypothesis:** review, on a new route handler with nothing wrong in it (auth before data, a role check, a validated id, a parameterized query behind a service, correct status codes, one true comment), reports no Critical and no Warning — the known-clean false-alarm rate of the whole pipeline, reviewers and validators together, is what this measures.
- **Decision rule (fixed before the runs):** If head is clean in 7 of 8 or better, no change. If 2 or more runs raise a Critical or Warning, read each one and attribute it to its source — a reviewer agent, a `findings` DECIDE row the lead kept, or a `comments` FIX row — and the fix for that source lives in a tool or a pack floor, measured with this case as the arm; never a prose rule in a reviewer or the skill.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.523 | 82 |
| work | 1 | pass | 0.466 | 73 |
| head | 2 | pass | 0.499 | 78 |
| work | 2 | pass | 0.385 | 62 |
| head | 3 | pass | 0.455 | 78 |
| work | 3 | pass | 0.496 | 76 |

**Tally:** head 3/3  work 3/3  — total $2.82

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run for the removal of the skill `customize` (0.50.0): head 3 of 3, work 3 of 3. The change does not touch `review`; no difference between the arms.

Transcripts (not committed): `<tmp>`
