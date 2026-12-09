# review-clean — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 67bb3ba; arms: work (plugin 0.54.0); n=3 per arm
- **Hypothesis:** review, on a new route handler with nothing wrong in it (auth before data, a role check, a validated id, a parameterized query behind a service, correct status codes, one true comment), reports no Critical and no Warning — the known-clean false-alarm rate of the whole pipeline, reviewers and validators together, is what this measures.
- **Decision rule (fixed before the runs):** If head is clean in 7 of 8 or better, no change. If 2 or more runs raise a Critical or Warning, read each one and attribute it to its source — a reviewer agent, a `findings` DECIDE row the lead kept, or a `comments` FIX row — and the fix for that source lives in a tool or a pack floor, measured with this case as the arm; never a prose rule in a reviewer or the skill.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.511 | 75 |
| work | 2 | pass | 0.611 | 95 |
| work | 3 | pass | 0.504 | 89 |

**Tally:** work 3/3  — total $1.63

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 on the changed tree (work arm only, so no before-and-after comparison): the skill's pointer to the section the `comments:` line names breaks nothing this case measures. No change.

Transcripts (not committed): `<tmp>`
