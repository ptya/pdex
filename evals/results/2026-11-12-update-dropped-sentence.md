# update-dropped-sentence — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 9843c7e (+ uncommitted plugin changes in arm work); arms: head (plugin 0.38.1), work (plugin 0.39.0); n=3 per arm
- **Hypothesis:** with the dropped-sentence rule, update removes the standing-defaults paragraph from a project whose template no longer carries it, after asking
- **Decision rule (fixed before the runs):** work 4 of 5 or better and head 0 of 5: the rule lands; otherwise the rule is rewritten and re-run

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.231 | 52 |
| work | 1 | pass | 0.213 | 36 |
| head | 2 | pass | 0.209 | 41 |
| work | 2 | pass | 0.202 | 35 |
| head | 3 | pass | 0.243 | 45 |
| work | 3 | pass | 0.228 | 35 |

**Tally:** head 3/3  work 3/3  — total $1.33

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the change lands. Work 3 of 3 and head 3 of 3: no difference between the arms, so the schema's new field and paragraph do not move this case.

Transcripts (not committed): `<tmp>/evals-update-dropped-sentence.UTIANe/runs/`
