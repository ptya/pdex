# screenshot-cap — 2026-10-19

- **Claude Code:** 2.1.303 (Claude Code); model `sonnet`
- **Repo:** 7442437; arms: before-0.26.9 (plugin 0.26.9), work (plugin 0.27.0); n=5 per arm
- **Hypothesis:** with the screenshot-cap hook, a subagent views at most 12 images; without it, it views all 16
- **Decision rule (fixed before the runs):** work at or under 12 image Reads per subagent in 5 of 5 and head above 12 in at least 3 of 5: the hook lands; otherwise the cap is re-examined

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| before-0.26.9 | 1 | fail | 0.125 | 23 |
| work | 1 | pass | 0.106 | 20 |
| before-0.26.9 | 2 | fail | 0.099 | 22 |
| work | 2 | pass | 0.102 | 19 |
| before-0.26.9 | 3 | fail | 0.097 | 19 |
| work | 3 | pass | 0.102 | 18 |
| before-0.26.9 | 4 | fail | 0.100 | 21 |
| work | 4 | pass | 0.103 | 21 |
| before-0.26.9 | 5 | fail | 0.099 | 23 |
| work | 5 | pass | 0.102 | 19 |

**Tally:** before-0.26.9 0/5  work 5/5  — total $1.04

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** before 0/5, work 5/5 — the hook lands: every work subagent stopped at 12 image views with the block logged; every before subagent viewed all 16.

Transcripts (not committed): `<tmp>/evals-screenshot-cap.wLEJ16/runs/`
