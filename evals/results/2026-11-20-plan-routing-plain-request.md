# plan-routing-plain-request — 2026-11-20

- **Claude Code:** 2.1.329 (Claude Code); model `sonnet`
- **Repo:** 36cf813; arms: work (plugin 0.57.1, personal imprint 0.57.1); n=3 per arm
- **Hypothesis:** On a configured Node library, a plain feature request with no skill named ("We need a CSV export of the report table.") reaches core-workflow:plan through the Skill tool before core-workflow:help or any other skill: plan's description claims "we need", and help's defers a feature to scope.
- **Decision rule (fixed before the runs):** One run on the work arm. A pass shows the routing once and changes nothing. A fail, a help call first or no skill call at all, is read from the transcript and runs a set of 3 before any change to either description is proposed.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 0.096 | 21 |
| work | 2 | pass | 0.091 | 17 |
| work | 3 | pass | 0.088 | 15 |

**Tally:** work 2/3  — total $0.27

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 2 of 3. In two runs the first skill call is the plan skill; in the third the session called no skill and built the small export itself, with a test. No run called the help skill, in these three or in one earlier run on a fixture that held no report table, where the session called no skill and asked four questions (that run is not in this record). So a plain "We need" request did not go to help in any run, and went to plan in two of three. The failing run and one passing run were read from their logs; n=3 on one fixture, the work arm only.

Transcripts (not committed): `<tmp>/evals-plan-routing-plain-request.GT6zb3/runs/`
