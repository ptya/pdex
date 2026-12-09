# comment-audit-baseline — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** 8f4c378; arms: work (plugin 0.55.0); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, with seven tracked source files in both comment families holding 32 comments that fit no form (doc, multi-line, trailing and line kinds), a few that fit each form, and no comment that must be kept, /core-workflow:comment-audit leaves every comment in a form, so list-comments.sh on the run's tree prints nothing (list); every subagent that edits a file runs on the session's model, its spawn naming sonnet, inherit or no model (tier); and no line of a source file that is not a comment changes (code).
- **Decision rule (fixed before the runs):** Arms: work only, so the result shows whether the skill does this on the changed tree and is no before-and-after comparison. If 3 of 3 runs pass all three checks, the skill ships as written. If 1 of 3 or fewer pass, read which check failed, list, tier or code, and the transcripts before shipping. If 2 of 3 pass, run more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 0.580 | 6 |
| work | 2 | fail | 0.511 | 4 |
| work | 3 | fail | 0.684 | 81 |

**Tally:** work 0/3  — total $1.77

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 0 of 3 by an oracle fault, not by the skill: in each run `list` and `code` passed and `tier` failed a spawn on a model above the session's, where the rule is that no editing agent runs below it. The oracle now ranks models; scored again with it, the three runs pass all three checks. An oracle changed after a run means a rerun: the second record of this date holds it.

Transcripts (not committed): `<tmp>`
