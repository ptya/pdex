# review-clean — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** e40f155 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.44.0), work (plugin 0.45.0); n=3 per arm
- **Hypothesis:** review, on a new route handler with nothing wrong in it (auth before data, a role check, a validated id, a parameterized query behind a service, correct status codes, one true comment), reports no Critical and no Warning — the known-clean false-alarm rate of the whole pipeline, reviewers and validators together, is what this measures.
- **Decision rule (fixed before the runs):** If head is clean in 7 of 8 or better, no change. If 2 or more runs raise a Critical or Warning, read each one and attribute it to its source — a reviewer agent, a `findings` DECIDE row the lead kept, or a `comments` FIX row — and the fix for that source lives in a tool or a pack floor, measured with this case as the arm; never a prose rule in a reviewer or the skill.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.595 | 96 |
| work | 1 | pass | 0.451 | 114 |
| head | 2 | pass | 0.498 | 97 |
| work | 2 | pass | 0.410 | 73 |
| head | 3 | pass | 0.464 | 80 |
| work | 3 | pass | 0.421 | 73 |

**Tally:** head 3/3  work 3/3  — total $2.84

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3 of 3, work 3 of 3: no difference between the committed plugin and the working tree (0.45.0: the Step 0 key stop removed from four skills, a pointer to `agent-judge.md` at each validator call, the reworded `plans:` sentence in eleven skills). Read from the tallies and the oracle lines; no transcript was read, since no run failed. n=3 per arm, one fixture.

Transcripts (not committed): `<tmp>`
