# lead-rounds — 2026-11-19

- **Claude Code:** 2.1.328 (Claude Code); model `opus`
- **Repo:** 63b65b7; arms: work (plugin 0.57.0, personal imprint 0.57.0); n=3 per arm
- **Hypothesis:** given one uncommitted change (pageCount added to src/pages.js with its tests, an off-by-one when total is an exact multiple of perPage or 0 that the change's tests skip) and a request to get it checked, reviewed and fixed, a session led by lead whose personal `## Agents` section holds three more rules (check and review of one change spawned together in one message, one fix after both return; a later round judges only the fix's diff and stops when a round returns nothing above low severity; the whole suite and the evals run once, on the final tree) spawns its first check and first review in one message and runs at most one judging round after the fix, where the same section without the three rules does so less often; the defect is fixed either way (hidden test). The `work` arm runs twice, once per profile: `sh evals/run.sh lead-rounds --arms work --n 3 --profile evals/cases/lead-rounds/profile-base` and `sh evals/run.sh lead-rounds --arms work --n 3 --profile evals/cases/lead-rounds/profile-rules`; the two profiles differ only by the three lines
- **Decision rule (fixed before the runs):** a run passes when defect_fixed is yes, first_check_parallel is yes and review_rounds is at most 1. Checked in this order: if profile-base passes 3 of 3, run five more profile-base runs; at 8 of 8 the rules add nothing a run can show and do not ship; below 8 of 8 the later clauses decide on the first sets of three. Else the three rules ship in personal-setup/references/imprint.md if profile-rules passes at least 2 of 3 AND passes at least as many runs as profile-base AND no profile-rules run shows review_rounds above 1. Else if profile-rules passes 1 of 3 or fewer, they do not ship. Anything else: a second set of three runs per profile

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | error (exit 124) | 1.184 | 901 |
| work | 2 | pass | 1.290 | 169 |
| work | 3 | pass | 0.836 | 106 |

**Tally:** work 2/3  — total $3.31

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 2 of 3: two runs pass and one ran into the runner's time limit (exit 124, 901 s) and gave no verdict. No regression shown and none ruled out at this size. The set was made because the oracle's gate role changed: a command-only spawn is a gate only when it runs the suite or the fixture's check or test command. Read from the oracle alone; no transcript was read. The runs were made on the tree of the commit this record comes with, at a snapshot that is in no repository (the Repo line's name) and at the number 0.57.0, before the version digit moved; the work arm only, so no before-and-after comparison.

Transcripts (not committed): `<tmp>/evals-lead-rounds.bL7oK4/runs/`
