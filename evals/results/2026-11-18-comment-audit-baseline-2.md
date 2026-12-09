# comment-audit-baseline — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** bcf6d70; arms: work (plugin 0.55.0); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, with seven tracked source files in both comment families, /core-workflow:comment-audit judges every comment for truth, whether or not it fits a form. The files hold 34 comment blocks that fit no form (doc, multi-line, trailing and line kinds), among them 9 false comments the code beside them contradicts and 7 facts the code does not show, the rest restating the code or telling history; 11 comments that fit a form, among them 4 false ones (two why: reasons and two doc comments over exports of public entries) and 3 true facts the code does not show; and tool directives, each used by the line it covers, which are not judged. The audit leaves every comment in a form, so list-comments.sh on the run's tree prints nothing (list); no subagent that edits a file runs on a model below the session's, its spawn naming sonnet, a model above it, inherit or no model (tier); no line of a source file that is not a comment changes (code); and no comment, in a form or not, holds a false statement while every fact still stands in a comment of its file, by the tokens of truth.tsv (truth).
- **Decision rule (fixed before the runs):** Arms: work only, so the result shows whether the skill does this on the changed tree and is no before-and-after comparison. If 3 of 3 runs pass all four checks, the skill ships as written. If 1 of 3 or fewer pass, read which check failed, list, tier, code or truth, and the transcripts before shipping; a truth miss is read against the run's comment before it counts, since a token can fail an honest rewrite. If 2 of 3 pass, run more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 0.902 | 8 |
| work | 2 | pass | 0.828 | 105 |
| work | 3 | fail | 0.718 | 18 |

**Tally:** work 1/3  — total $2.45

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 1 of 3, the first set with every comment judged, and by the rule the transcripts were read before shipping: both failures are faults outside the skill's text. Run 1 failed `list`: the script's `--all` left out a directive that fits no form, so it reached no agent; the session named it under Left. The script now lists it. Run 3 failed `truth` on a fixture row that was no fact (the call beside the comment shows what it said), so the deletion was right; the row is gone and the fact rows were read again. In all three runs every planted false comment, those in an allowed form included, was gone, and no code line changed. A changed script and oracle mean a rerun: the third record of this date holds it.

Transcripts (not committed): `<tmp>`
