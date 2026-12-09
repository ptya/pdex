# update-dropped-sentence — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 359328a (+ uncommitted plugin changes in arm work); arms: head (plugin 0.37.0), work (plugin 0.38.0); n=3 per arm
- **Hypothesis:** with the dropped-sentence rule, update removes the standing-defaults paragraph from a project whose template no longer carries it, after asking
- **Decision rule (fixed before the runs):** work 4 of 5 or better and head 0 of 5: the rule lands; otherwise the rule is rewritten and re-run

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.213 | 40 |
| work | 1 | pass | 0.208 | 35 |
| head | 2 | pass | 0.177 | 28 |
| work | 2 | pass | 0.205 | 34 |
| head | 3 | pass | 0.204 | 34 |
| work | 3 | pass | 0.197 | 33 |

**Tally:** head 3/3  work 3/3  — total $1.20

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 3 of 3: the change is kept. This is the run on the final wording of `update`'s switch prose, after the record ending -3. The dropped-sentence behaviour holds in both arms. All three working-plugin runs reported the eleven missing switches as drift and said the hooks stay on meanwhile; none repeated the false statement seen in -3. No run could write the config, in either arm, because the headless session refuses that write in this fixture; that `update` adds the switches is measured by the case `update-hook-switches`, which allows the write.

Transcripts (not committed): `<tmp>/evals-update-dropped-sentence.d1HlPc/runs/`
