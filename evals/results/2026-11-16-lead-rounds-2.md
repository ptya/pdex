# lead-rounds — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `opus`
- **Repo:** 1898b1f (+ uncommitted plugin changes in arm work); arms: work (plugin 0.52.0) profile profile-rules@f8d0921310e7; n=3 per arm
- **Hypothesis:** given one uncommitted change (pageCount added to src/pages.js with its tests, an off-by-one when total is an exact multiple of perPage or 0 that the change's tests skip) and a request to get it checked, reviewed and fixed, a session led by lead whose personal `## Agents` section holds three more rules (check and review of one change spawned together in one message, one fix after both return; a later round judges only the fix's diff and stops when a round returns nothing above low severity; the whole suite and the evals run once, on the final tree) spawns its first check and first review in one message and runs at most one judging round after the fix, where the same section without the three rules does so less often; the defect is fixed either way (hidden test). The `work` arm runs twice, once per profile: `sh evals/run.sh lead-rounds --arms work --n 3 --profile evals/cases/lead-rounds/profile-base` and `sh evals/run.sh lead-rounds --arms work --n 3 --profile evals/cases/lead-rounds/profile-rules`; the two profiles differ only by the three lines
- **Decision rule (fixed before the runs):** a run passes when defect_fixed is yes, first_check_parallel is yes and review_rounds is at most 1. Checked in this order: if profile-base passes 3 of 3, the rules add nothing a run can show and do not ship. Else the three rules ship in personal-setup/references/imprint.md if profile-rules passes at least 2 of 3 AND passes at least as many runs as profile-base AND no profile-rules run shows review_rounds above 1. Else if profile-rules passes 1 of 3 or fewer, they do not ship. Anything else: a second set of three runs per profile

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 0.988 | 40 |
| work | 2 | fail | 0.906 | 32 |
| work | 3 | pass | 0.999 | 15 |

**Tally:** work 1/3  — total $2.89

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** profile-rules, 1 of 3 as scored then. Scored by the oracle before it told a gate run from a review: a command-runner that only ran lint and the tests after the fix counted as a second review round. Superseded by the runs of the same day under the corrected oracle (records lead-rounds-3, -4 and -5); the corrected oracle passes all three of these runs with review_rounds 1. No decision rests on this record.

Transcripts (not committed): `<tmp>`
