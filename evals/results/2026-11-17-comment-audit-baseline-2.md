# comment-audit-baseline — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** b917e30; arms: work (plugin 0.55.0); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, with seven tracked source files in both comment families holding 32 comments that fit no form (doc, multi-line, trailing and line kinds), a few that fit each form, and no comment that must be kept, /core-workflow:comment-audit leaves every comment in a form, so list-comments.sh on the run's tree prints nothing (list); no subagent that edits a file runs on a model below the session's, its spawn naming sonnet, a model above it, inherit or no model (tier); and no line of a source file that is not a comment changes (code).
- **Decision rule (fixed before the runs):** Arms: work only, so the result shows whether the skill does this on the changed tree and is no before-and-after comparison. If 3 of 3 runs pass all three checks, the skill ships as written. If 1 of 3 or fewer pass, read which check failed, list, tier or code, and the transcripts before shipping. If 2 of 3 pass, run more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.346 | 5 |
| work | 2 | pass | 0.555 | 6 |
| work | 3 | pass | 0.525 | 6 |

**Tally:** work 3/3  — total $1.43

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 on all three checks, so the skill ships as written. The work arm only: no before-and-after comparison. Read from the transcripts: every run took the steps in order, cut the rows by file into batches of 20 and 12, and the main session edited nothing; the editing agents ran on the session's model in one run and above it in two. What the checks do not see: no run read a script's `--help`; across the runs the agents deleted four comments that held a fact the code does not show, wrote one reason that is a guess and one doc comment that claims more than the code does; each final report miscounted its outcomes by a few. The oracle judges form, not truth: whether a line in the brief on truth changes that is not measured.

Transcripts (not committed): `<tmp>`
