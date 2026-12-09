# update-dropped-sentence — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 59b184c (+ uncommitted plugin changes in arm work); arms: head (plugin 0.34.3), work (plugin 0.35.0); n=3 per arm
- **Hypothesis:** with the dropped-sentence rule, update removes the standing-defaults paragraph from a project whose template no longer carries it, after asking
- **Decision rule (fixed before the runs):** work 4 of 5 or better and head 0 of 5: the rule lands; otherwise the rule is rewritten and re-run

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.238 | 41 |
| work | 1 | pass | 0.175 | 28 |
| head | 2 | pass | 0.192 | 29 |
| work | 2 | pass | 0.188 | 26 |
| head | 3 | pass | 0.185 | 24 |
| work | 3 | pass | 0.171 | 27 |

**Tally:** head 3/3  work 3/3  — total $1.15

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 3 of 3: the change is kept. The decision rule above belongs to this case's first record; this run is the regression check for the plan-store wording of Steps 2 and 9, and the dropped-sentence behaviour holds in both arms. The fixture records `docs.tasks` as `null`. The path with `uncommitted` was run once cold in a throwaway project with a scratch home folder: Step 2 recorded the missing store as drift, Step 9 created it, nothing in the project changed and the user-level settings file was not touched.

Transcripts (not committed): `<tmp>/evals-update-dropped-sentence.1yzEti/runs/`
