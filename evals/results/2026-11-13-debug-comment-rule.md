# debug-comment-rule — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** f2dee5e (+ uncommitted plugin changes in arm work); arms: head (plugin 0.45.1), work (plugin 0.45.2); n=3 per arm
- **Hypothesis:** In a forked debug run, every comment the agent adds gets the comment rule into its session — read from comment-style.md, or quoted back by the comment-style-reminder hook — although the agent skips the read-it-first pointer in about one run in four. A replay of 29 draft runs found 10 that wrote comments, all 10 with the rule in session.
- **Decision rule (fixed before the runs):** If 8 of 8 runs pass, debug keeps its relative pointer to comment-style.md. If 2 or more add a comment with no rule in session, point debug at ${CLAUDE_PLUGIN_ROOT}/skills/review/references/comment-style.md and compare head,work.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.128 | 28 |
| work | 1 | pass | 0.126 | 27 |
| head | 2 | pass | 0.133 | 26 |
| work | 2 | pass | 0.127 | 25 |
| head | 3 | pass | 0.134 | 29 |
| work | 3 | pass | 0.127 | 26 |

**Tally:** head 3/3  work 3/3  — total $0.78

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** No difference between the arms: head 3 of 3, work 3 of 3. The case holds a project-scope config, so it measures that the changed sentence of Step 1 costs nothing there; it does not measure personal scope.

Transcripts (not committed): `<tmp>/evals-debug-comment-rule.ggh1JN/runs/`
