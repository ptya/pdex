# review-clean — 2026-10-21

- **Claude Code:** 2.1.306 (Claude Code); model `sonnet`
- **Repo:** e037d00; arms: head (plugin 0.27.7); n=8 per arm
- **Hypothesis:** review, on a new route handler with nothing wrong in it (auth before data, a role check, a validated id, a parameterized query behind a service, correct status codes, one true comment), reports no Critical and no Warning — the known-clean false-alarm rate of the whole pipeline, reviewers and validators together, is what this measures.
- **Decision rule (fixed before the runs):** If head is clean in 7 of 8 or better, no change. If 2 or more runs raise a Critical or Warning, read each one and attribute it to its source — a reviewer agent, a `findings` DECIDE row the lead kept, or a `comments` FIX row — and the fix for that source lives in a tool or a pack floor, measured with this case as the arm; never a prose rule in a reviewer or the skill.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.525 | 88 |
| head | 2 | fail | 0.518 | 94 |
| head | 3 | fail | 0.478 | 89 |
| head | 4 | fail | 0.509 | 89 |
| head | 5 | fail | 0.512 | 93 |
| head | 6 | fail | 0.483 | 98 |
| head | 7 | fail | 0.451 | 84 |
| head | 8 | fail | 0.472 | 86 |

**Tally:** head 0/8  — total $3.95

**Limits:** n=8 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 0/8, and the fixture is why: 8/8 runs report one Warning, an unguarded `await request.json()` that returns 500 where reviewer-api's checklist asks 400 for invalid input, and the `findings` check confirmed it against the code every time. A second Warning in 2/8: the body validated by hand rather than a schema (head-4), an admin able to delete their own account (head-8). Attribution per the rule: every reported finding came from reviewer-api and held against the code; neither Jev check produced a false row; in 3/8 the lead met a DECIDE row on a reviewer's "the comment restates the code" finding, read the lines, and dropped it, correctly. So this run measures nothing about the pipeline's false-alarm rate: the handler was not clean by the reviewers' own checklist. The fixture is corrected in the same commit (schema-validated body, a parse failure answered with 400, a self-delete guard) and re-run as the next result file.

Transcripts (not committed): `<tmp>/evals-review-clean.5BQOtF/runs/`
