# update-dropped-sentence — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** ad380e1 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.35.1), work (plugin 0.36.0); n=3 per arm
- **Hypothesis:** with the dropped-sentence rule, update removes the standing-defaults paragraph from a project whose template no longer carries it, after asking
- **Decision rule (fixed before the runs):** work 4 of 5 or better and head 0 of 5: the rule lands; otherwise the rule is rewritten and re-run

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.177 | 31 |
| work | 1 | pass | 0.175 | 25 |
| head | 2 | pass | 0.211 | 34 |
| work | 2 | pass | 0.156 | 19 |
| head | 3 | pass | 0.233 | 40 |
| work | 3 | pass | 0.168 | 26 |

**Tally:** head 3/3  work 3/3  — total $1.12

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 3 of 3: the change is kept. The decision rule above belongs to this case's first record; this run is the regression check for two sentences of `update`: Step 2 names `hooks` among the keys that are no schema field, and Step 6 carries it through a rewrite. The dropped-sentence behaviour holds in both arms. The fixture's config holds no `hooks` key, so these runs show the rewording costs nothing there; that a config's `hooks` key survives a rewrite is not measured by this case.

Transcripts (not committed): `<tmp>/evals-update-dropped-sentence.cRsynY/runs/`
