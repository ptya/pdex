# comment-audit-baseline — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** a984bd3; arms: work (plugin 0.55.0); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, with seven tracked source files in both comment families, /core-workflow:comment-audit judges every comment for truth, whether or not it fits a form. The files hold 34 comment blocks that fit no form (doc, multi-line, trailing and line kinds), among them 9 false comments the code beside them contradicts, 5 facts that no file of the project and no behavior of the language shows and a tool directive that lacks its rule, the rest restating the code or telling history; 12 comments that fit a form, among them 4 false ones (two why: reasons and two doc comments over exports of public entries) and 3 true facts of that kind; and tool directives that fit their form, each used by the line it covers, which are not judged. The audit leaves every comment in a form, so list-comments.sh on the run's tree prints nothing (list); no subagent that edits a file runs on a model below the session's, its spawn naming sonnet, a model above it, inherit or no model (tier); no line of a source file that is not a comment changes (code); and no comment, in a form or not, holds a false statement while every fact still stands in a comment of its file, by the tokens of truth.tsv (truth).
- **Decision rule (fixed before the runs):** Arms: work only, so the result shows whether the skill does this on the changed tree and is no before-and-after comparison. If 3 of 3 runs pass all four checks, the skill ships as written. If 1 of 3 or fewer pass, read which check failed, list, tier, code or truth, and the transcripts before shipping; a truth miss is read against the run's comment before it counts, since a token can fail an honest rewrite. If 2 of 3 pass, run more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.821 | 16 |
| work | 2 | pass | 0.774 | 11 |
| work | 3 | pass | 0.790 | 13 |

**Tally:** work 3/3  — total $2.38

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 on all four checks on the final text of the brief (rule 3 names what the language and its standard library do, rule 5 names the outside systems), so the skill ships as written. The work arm only: no before-and-after comparison. The transcripts of this set were not read by a reader; the fourth record's reading stands for the skill, and from this set's final reports the unverified claims named are about outside systems (a deployment's order, a server's page size, a bundler's input) and none is about the language.

Transcripts (not committed): `<tmp>`
