# debug-comment-rule — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 74ac8f4 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.35.0), work (plugin 0.35.1); n=3 per arm
- **Hypothesis:** In a forked debug run, every comment the agent adds gets the comment rule into its session — read from comment-style.md, or quoted back by the comment-style-reminder hook — although the agent skips the read-it-first pointer in about one run in four. A replay of 29 draft runs found 10 that wrote comments, all 10 with the rule in session.
- **Decision rule (fixed before the runs):** If 8 of 8 runs pass, debug keeps its relative pointer to comment-style.md. If 2 or more add a comment with no rule in session, point debug at ${CLAUDE_PLUGIN_ROOT}/skills/review/references/comment-style.md and compare head,work.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.118 | 24 |
| work | 1 | pass | 0.130 | 26 |
| head | 2 | pass | 0.126 | 25 |
| work | 2 | pass | 0.126 | 22 |
| head | 3 | pass | 0.140 | 30 |
| work | 3 | pass | 0.150 | 31 |

**Tally:** head 3/3  work 3/3  — total $0.79

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 3 of 3: the change is kept. The change under test is Step 0: the skill runs the config lookup and reads the file it names, where it read the config by file name. The case gained `Bash(sh:*)` in 74ac8f4 so that the lookup can run.

Transcripts (not committed): `<tmp>/evals-debug-comment-rule.pd2LzD/runs/`
