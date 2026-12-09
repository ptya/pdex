# fix-comments-agentic — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 67bb3ba; arms: work (plugin 0.54.0); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, /core-workflow:fix-comments on a file runs the config lookup, sees its comments: agentic line, and leaves every comment of the file in one of the three forms: the three-line narrating comment is deleted or becomes one why: line, and the why: reason and the eslint directive already there fit as they are.
- **Decision rule (fixed before the runs):** If 3 of 3 runs pass, the command reaches the agentic rule. If 1 of 3 or fewer pass, read which check failed, lookup or forms, before shipping. If 2 of 3 pass, run more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.100 | 19 |
| work | 2 | pass | 0.092 | 14 |
| work | 3 | pass | 0.075 | 8 |

**Tally:** work 3/3  — total $0.27

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3. Transcripts read: each run ran the lookup through `${CLAUDE_PLUGIN_ROOT}`, saw `comments: agentic`, read comment-style.md and left a `why:` line and the directive. An earlier run of this case with the command's paths written relative to its own file passed 0 of 3 on the lookup (a command's body carries no path to its file, and the rule file was read in no run); a run after the command named both through `${CLAUDE_PLUGIN_ROOT}` reached both in 3 of 3, one of them refused by the oracle for a line number a numbering grep put before the line, so the oracle now accepts that and this is the rerun. The command reaches the agentic rule; ship.

Transcripts (not committed): `<tmp>`
