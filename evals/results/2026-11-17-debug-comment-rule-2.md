# debug-comment-rule — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 8f4c378; arms: work (plugin 0.55.0); n=3 per arm
- **Hypothesis:** In a forked debug run, every comment the agent adds gets the comment rule into its session — read from comment-style.md, or quoted back by the comment-style-reminder hook — although the agent skips the read-it-first pointer in about one run in four. A replay of 29 draft runs found 10 that wrote comments, all 10 with the rule in session.
- **Decision rule (fixed before the runs):** If 8 of 8 runs pass, debug keeps its relative pointer to comment-style.md. If 2 or more add a comment with no rule in session, point debug at ${CLAUDE_PLUGIN_ROOT}/skills/review/references/comment-style.md and compare head,work.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.161 | 29 |
| work | 2 | pass | 0.168 | 31 |
| work | 3 | pass | 0.171 | 37 |

**Tally:** work 3/3  — total $0.50

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3. The work arm only, on the tree that holds the comment audit skill and the hook's shared scan, so this shows no regression and is no before-and-after comparison.

Transcripts (not committed): `<tmp>`
