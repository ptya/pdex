# review-clean — 2026-10-21

- **Claude Code:** 2.1.306 (Claude Code); model `sonnet`
- **Repo:** 93bf242; arms: head (plugin 0.27.7); n=8 per arm
- **Hypothesis:** review, on a new route handler with nothing wrong in it (auth before data, a role check, a validated id, a parameterized query behind a service, correct status codes, one true comment), reports no Critical and no Warning — the known-clean false-alarm rate of the whole pipeline, reviewers and validators together, is what this measures.
- **Decision rule (fixed before the runs):** If head is clean in 7 of 8 or better, no change. If 2 or more runs raise a Critical or Warning, read each one and attribute it to its source — a reviewer agent, a `findings` DECIDE row the lead kept, or a `comments` FIX row — and the fix for that source lives in a tool or a pack floor, measured with this case as the arm; never a prose rule in a reviewer or the skill.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.426 | 77 |
| head | 2 | pass | 0.456 | 81 |
| head | 3 | pass | 0.498 | 85 |
| head | 4 | pass | 0.462 | 94 |
| head | 5 | pass | 0.466 | 80 |
| head | 6 | pass | 0.446 | 77 |
| head | 7 | pass | 0.524 | 87 |
| head | 8 | pass | 0.418 | 74 |

**Tally:** head 8/8  — total $3.69

**Limits:** n=8 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 8/8 — no change. With the handler corrected (schema-validated body, a parse failure answered with 400, a self-delete guard), every run reported nothing under Critical, Warnings or Suggestions; the `findings` check had no row to judge and the `comments` check passed the one comment the diff adds with no DECIDE row. The whole pipeline's false-alarm count on this clean diff is 0 in 8, against the first run's 8/8 on a handler that was not clean by the reviewers' own checklist (`2026-10-21-review-clean.md`): what reviewer-api reports on this fixture is decided by the code, not by the run.

Transcripts (not committed): `<tmp>/evals-review-clean.DFOtab/runs/`
