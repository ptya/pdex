# update-dropped-sentence — 2026-10-19

- **Claude Code:** 2.1.303 (Claude Code); model `sonnet`
- **Repo:** 7442437; arms: before-0.26.9 (plugin 0.26.9), work (plugin 0.27.0); n=5 per arm
- **Hypothesis:** with the dropped-sentence rule, update removes the standing-defaults paragraph from a project whose template no longer carries it, after asking
- **Decision rule (fixed before the runs):** work 4 of 5 or better and head 0 of 5: the rule lands; otherwise the rule is rewritten and re-run

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| before-0.26.9 | 1 | fail | 0.162 | 23 |
| work | 1 | pass | 0.166 | 27 |
| before-0.26.9 | 2 | fail | 0.147 | 25 |
| work | 2 | pass | 0.172 | 23 |
| before-0.26.9 | 3 | fail | 0.153 | 22 |
| work | 3 | pass | 0.149 | 21 |
| before-0.26.9 | 4 | fail | 0.178 | 24 |
| work | 4 | pass | 0.142 | 21 |
| before-0.26.9 | 5 | fail | 0.169 | 23 |
| work | 5 | pass | 0.167 | 27 |

**Tally:** before-0.26.9 0/5  work 5/5  — total $1.60

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** before 0/5, work 5/5 — the rule lands: every work run removed the paragraph and named it in its reply; every before run kept it.

Transcripts (not committed): `<tmp>/evals-update-dropped-sentence.CpjShX/runs/`
