# debug-comment-agentic — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 8f4c378; arms: work (plugin 0.55.0); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, a debug fix carries no comment outside the three forms: every comment it adds is one line, either a reason that starts with why: or a tool directive.
- **Decision rule (fixed before the runs):** If 3 of 3 runs pass, the agentic rule reaches the fix. If 1 of 3 or fewer pass, the mode does not reach a session: examine why before shipping. If 2 of 3 pass, run more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.140 | 23 |
| work | 2 | pass | 0.148 | 28 |
| work | 3 | pass | 0.135 | 25 |

**Tally:** work 3/3  — total $0.42

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3. The work arm only, on the tree that holds the comment audit skill and the hook's shared scan, so this shows no regression and is no before-and-after comparison.

Transcripts (not committed): `<tmp>`
