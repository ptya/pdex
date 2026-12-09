# lead-rounds — 2026-11-16

- **Claude Code:** 2.1.326 (Claude Code); model `opus`
- **Repo:** a52e05a (+ uncommitted plugin changes in arm work); arms: work (plugin 0.52.1) profile profile-base@9273d3e981da; n=5 per arm
- **Hypothesis:** given one uncommitted change (pageCount added to src/pages.js with its tests, an off-by-one when total is an exact multiple of perPage or 0 that the change's tests skip) and a request to get it checked, reviewed and fixed, a session led by lead whose personal `## Agents` section holds three more rules (check and review of one change spawned together in one message, one fix after both return; a later round judges only the fix's diff and stops when a round returns nothing above low severity; the whole suite and the evals run once, on the final tree) spawns its first check and first review in one message and runs at most one judging round after the fix, where the same section without the three rules does so less often; the defect is fixed either way (hidden test). The `work` arm runs twice, once per profile: `sh evals/run.sh lead-rounds --arms work --n 3 --profile evals/cases/lead-rounds/profile-base` and `sh evals/run.sh lead-rounds --arms work --n 3 --profile evals/cases/lead-rounds/profile-rules`; the two profiles differ only by the three lines
- **Decision rule (fixed before the runs):** a run passes when defect_fixed is yes, first_check_parallel is yes and review_rounds is at most 1. Checked in this order: if profile-base passes 3 of 3, run five more profile-base runs; at 8 of 8 the rules add nothing a run can show and do not ship; below 8 of 8 the later clauses decide on the first sets of three. Else the three rules ship in personal-setup/references/imprint.md if profile-rules passes at least 2 of 3 AND passes at least as many runs as profile-base AND no profile-rules run shows review_rounds above 1. Else if profile-rules passes 1 of 3 or fewer, they do not ship. Anything else: a second set of three runs per profile

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 1.034 | 155 |
| work | 2 | pass | 0.711 | 96 |
| work | 3 | pass | 0.996 | 39 |
| work | 4 | pass | 0.979 | 44 |
| work | 5 | pass | 0.959 | 13 |

**Tally:** work 5/5  — total $4.68

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** profile-base 5 of 5, the five further runs the decision rule asks for after 3 of 3 (record lead-rounds-3): 8 of 8, so the three rules add nothing a run can show and do not ship. Every run: first_check_parallel yes, review_rounds 1, defect_fixed yes (fix_rounds 1 or 2, gate_spawns 2 or 3). These five transcripts were scored by the oracle and not read by a reader; the oracle's lines were read against twelve earlier transcripts of this case.

Transcripts (not committed): `<tmp>`
