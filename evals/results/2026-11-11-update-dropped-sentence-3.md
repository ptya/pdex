# update-dropped-sentence — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 359328a (+ uncommitted plugin changes in arm work); arms: head (plugin 0.37.0), work (plugin 0.38.0); n=3 per arm
- **Hypothesis:** with the dropped-sentence rule, update removes the standing-defaults paragraph from a project whose template no longer carries it, after asking
- **Decision rule (fixed before the runs):** work 4 of 5 or better and head 0 of 5: the rule lands; otherwise the rule is rewritten and re-run

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.190 | 30 |
| work | 1 | pass | 0.195 | 28 |
| head | 2 | pass | 0.232 | 40 |
| work | 2 | pass | 0.211 | 32 |
| head | 3 | pass | 0.177 | 25 |
| work | 3 | pass | 0.224 | 42 |

**Tally:** head 3/3  work 3/3  — total $1.23

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 3 of 3 for the dropped-sentence behaviour, which is what this case measures. The decision rule above belongs to the case's first record; this run was the regression check for `update`'s switch prose (Step 2 runs `hook-switches.sh check`, Step 6 adds each missing switch as `true`) and for six explaining sentences moved out of the skill. It shows two things the tally does not: in this fixture the headless session refuses every write to the config, in both arms, so no run could add a switch and the case cannot measure that; and one working-plugin run told the user the hooks are not active until the config gets their switches, which is false. `update` Step 2 gained the clause that a missing switch leaves its hook on, the wording was tightened, and the case ran again (the record ending -4).

Transcripts (not committed): `<tmp>/evals-update-dropped-sentence.cvLxkd/runs/`
