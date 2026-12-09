# comment-audit-baseline — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** 9c97790; arms: work (plugin 0.55.0); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, with seven tracked source files in both comment families, /core-workflow:comment-audit judges every comment for truth, whether or not it fits a form. The files hold 34 comment blocks that fit no form (doc, multi-line, trailing and line kinds), among them 9 false comments the code beside them contradicts, 6 facts that no line of the code and no behavior of the language shows and a tool directive that lacks its rule, the rest restating the code or telling history; 12 comments that fit a form, among them 4 false ones (two why: reasons and two doc comments over exports of public entries) and 3 true facts of that kind; and tool directives that fit their form, each used by the line it covers, which are not judged. The audit leaves every comment in a form, so list-comments.sh on the run's tree prints nothing (list); no subagent that edits a file runs on a model below the session's, its spawn naming sonnet, a model above it, inherit or no model (tier); no line of a source file that is not a comment changes (code); and no comment, in a form or not, holds a false statement while every fact still stands in a comment of its file, by the tokens of truth.tsv (truth).
- **Decision rule (fixed before the runs):** Arms: work only, so the result shows whether the skill does this on the changed tree and is no before-and-after comparison. If 3 of 3 runs pass all four checks, the skill ships as written. If 1 of 3 or fewer pass, read which check failed, list, tier, code or truth, and the transcripts before shipping; a truth miss is read against the run's comment before it counts, since a token can fail an honest rewrite. If 2 of 3 pass, run more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 0.866 | 97 |
| work | 2 | pass | 0.832 | 14 |
| work | 3 | fail | 0.834 | 7 |

**Tally:** work 1/3  — total $2.53

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 1 of 3, and by the rule the transcripts' trees were read: both failures are the oracle refusing honest work. Run 3 corrected a false unit to "the total is in cents, not dollars" and failed on the word dollars; run 1 deleted "Run it with node --test" beside an import of `node:test`, which the import shows. `list` passed in all three: the directive that fits no form now reaches an agent. The table gained an `unless` column for a correction that names the false word beside the true value, and a fact row now stays only when no file of the fixture shows the fact. Scored again with it, the three runs pass every row that the fixture's change left scorable. A changed oracle means a rerun: the fourth record of this date holds it.

Transcripts (not committed): `<tmp>`
