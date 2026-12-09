# review-clean — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 74ac8f4 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.35.0), work (plugin 0.35.1); n=3 per arm
- **Hypothesis:** review, on a new route handler with nothing wrong in it (auth before data, a role check, a validated id, a parameterized query behind a service, correct status codes, one true comment), reports no Critical and no Warning — the known-clean false-alarm rate of the whole pipeline, reviewers and validators together, is what this measures.
- **Decision rule (fixed before the runs):** If head is clean in 7 of 8 or better, no change. If 2 or more runs raise a Critical or Warning, read each one and attribute it to its source — a reviewer agent, a `findings` DECIDE row the lead kept, or a `comments` FIX row — and the fix for that source lives in a tool or a pack floor, measured with this case as the arm; never a prose rule in a reviewer or the skill.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.529 | 84 |
| work | 1 | pass | 0.429 | 81 |
| head | 2 | pass | 0.462 | 79 |
| work | 2 | pass | 0.451 | 75 |
| head | 3 | pass | 0.467 | 83 |
| work | 3 | pass | 0.434 | 71 |

**Tally:** head 3/3  work 3/3  — total $2.77

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 3 of 3: the change is kept. The change under test is Step 0: the skill runs the config lookup and reads the file it names, where it read the config by file name. Step 3 also changed: each reviewer's prompt gains an `Exempt folders:` line. The case gained `Bash(sh:*)` in 74ac8f4 so that the lookup can run.

Transcripts (not committed): `<tmp>/evals-review-clean.GD9hmK/runs/`
