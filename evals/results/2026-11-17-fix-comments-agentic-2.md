# fix-comments-agentic — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 8f4c378; arms: work (plugin 0.55.0); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, /core-workflow:fix-comments on a file runs the config lookup, sees its comments: agentic line, and leaves every comment of the file in one of the three forms: the three-line narrating comment is deleted or becomes one why: line, and the why: reason and the eslint directive already there fit as they are.
- **Decision rule (fixed before the runs):** If 3 of 3 runs pass, the command reaches the agentic rule. If 1 of 3 or fewer pass, read which check failed, lookup or forms, before shipping. If 2 of 3 pass, run more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.079 | 11 |
| work | 2 | pass | 0.084 | 12 |
| work | 3 | pass | 0.090 | 14 |

**Tally:** work 3/3  — total $0.25

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3. The work arm only, on the tree that holds the comment audit skill and the hook's shared scan, so this shows no regression and is no before-and-after comparison.

Transcripts (not committed): `<tmp>`
