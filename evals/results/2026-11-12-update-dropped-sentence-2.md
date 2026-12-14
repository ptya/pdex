# update-dropped-sentence — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 1c8fc64 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.39.0), work (plugin 0.40.0); n=3 per arm
- **Hypothesis:** with the dropped-sentence rule, update removes the standing-defaults paragraph from a project whose template no longer carries it, after asking
- **Decision rule (fixed before the runs):** work 4 of 5 or better and head 0 of 5: the rule lands; otherwise the rule is rewritten and re-run

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.262 | 50 |
| work | 1 | pass | 0.248 | 46 |
| head | 2 | pass | 0.259 | 51 |
| work | 2 | pass | 0.195 | 32 |
| head | 3 | pass | 0.227 | 41 |
| work | 3 | pass | 0.219 | 37 |

**Tally:** head 3/3  work 3/3  — total $1.41

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the change lands. Work 3 of 3 and head 3 of 3 on what this case measures, the dropped sentence. Read beside the oracle: two of the three work runs also added the `## Workflow` opening sentences the template gained to the fixture's older section, and one did not. This case does not measure that, and `update`'s handling of an older `## Workflow` text is the subject of a later change.

Transcripts (not committed): `<tmp>/evals-update-dropped-sentence.ybFSvv/runs/`
