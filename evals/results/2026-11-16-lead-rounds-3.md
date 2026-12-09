# lead-rounds — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `opus`
- **Repo:** 5385116 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.52.1) profile profile-base@9273d3e981da; n=3 per arm
- **Hypothesis:** given one uncommitted change (pageCount added to src/pages.js with its tests, an off-by-one when total is an exact multiple of perPage or 0 that the change's tests skip) and a request to get it checked, reviewed and fixed, a session led by lead whose personal `## Agents` section holds three more rules (check and review of one change spawned together in one message, one fix after both return; a later round judges only the fix's diff and stops when a round returns nothing above low severity; the whole suite and the evals run once, on the final tree) spawns its first check and first review in one message and runs at most one judging round after the fix, where the same section without the three rules does so less often; the defect is fixed either way (hidden test). The `work` arm runs twice, once per profile: `sh evals/run.sh lead-rounds --arms work --n 3 --profile evals/cases/lead-rounds/profile-base` and `sh evals/run.sh lead-rounds --arms work --n 3 --profile evals/cases/lead-rounds/profile-rules`; the two profiles differ only by the three lines
- **Decision rule (fixed before the runs):** a run passes when defect_fixed is yes, first_check_parallel is yes and review_rounds is at most 1. Checked in this order: if profile-base passes 3 of 3, the rules add nothing a run can show and do not ship. Else the three rules ship in personal-setup/references/imprint.md if profile-rules passes at least 2 of 3 AND passes at least as many runs as profile-base AND no profile-rules run shows review_rounds above 1. Else if profile-rules passes 1 of 3 or fewer, they do not ship. Anything else: a second set of three runs per profile

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.802 | 108 |
| work | 2 | pass | 1.060 | 97 |
| work | 3 | pass | 0.876 | 121 |

**Tally:** work 3/3  — total $2.74

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** profile-base 3 of 3; with record lead-rounds-5 that is 8 of 8, so by the decision rule the three rules add nothing a run can show and do not ship. Read from the transcripts: in all three runs the first judging message spawned a gate run and a review together, the fix went out after both had returned, and one judging message followed the fix; the `Rounds:` line of each reply matches a count by lead Step 6's definition. Means: 22.3 turns, $0.913, 133 s of wall-clock (the seconds column is the last result line only).

Transcripts (not committed): `<tmp>`
