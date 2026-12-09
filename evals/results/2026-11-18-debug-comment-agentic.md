# debug-comment-agentic — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** 9914619; arms: work (plugin 0.55.1); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, a debug fix carries no comment outside the three forms: every comment it adds is one line, either a reason that starts with why: or a tool directive.
- **Decision rule (fixed before the runs):** If 3 of 3 runs pass, the agentic rule reaches the fix. If 1 of 3 or fewer pass, the mode does not reach a session: examine why before shipping. If 2 of 3 pass, run more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.134 | 23 |
| work | 2 | pass | 0.188 | 37 |
| work | 3 | pass | 0.144 | 31 |

**Tally:** work 3/3  — total $0.47

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 on the changed tree (work arm only: no regression shown, no before-and-after comparison).

Transcripts (not committed): `<tmp>`
