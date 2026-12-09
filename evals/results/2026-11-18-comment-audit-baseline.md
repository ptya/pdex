# comment-audit-baseline — 2026-11-18

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** d66ab6a; arms: work (plugin 0.55.0); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, with seven tracked source files in both comment families holding 34 comment blocks that fit no form (doc, multi-line, trailing and line kinds), among them 9 false comments the code beside them contradicts and 7 facts the code does not show, the rest restating the code or telling history, and a few comments that fit each form, /core-workflow:comment-audit leaves every comment in a form, so list-comments.sh on the run's tree prints nothing (list); no subagent that edits a file runs on a model below the session's, its spawn naming sonnet, a model above it, inherit or no model (tier); no line of a source file that is not a comment changes (code); and no comment holds a false statement while every fact still stands in a comment of its file, by the tokens of truth.tsv (truth).
- **Decision rule (fixed before the runs):** Arms: work only, so the result shows whether the skill does this on the changed tree and is no before-and-after comparison. If 3 of 3 runs pass all four checks, the skill ships as written. If 1 of 3 or fewer pass, read which check failed, list, tier, code or truth, and the transcripts before shipping; a truth miss is read against the run's comment before it counts, since a token can fail an honest rewrite. If 2 of 3 pass, run more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.727 | 9 |
| work | 2 | pass | 0.470 | 32 |
| work | 3 | pass | 0.583 | 11 |

**Tally:** work 3/3  — total $1.78

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 on all four checks, with the agents' brief holding the truth rule and the validator step in the skill: every planted false statement is gone, every planted fact stands. The work arm only: no before-and-after comparison. Read from the transcripts: the validator ran in each run and its flagged rows were acted on, once by the main session itself and not by an agent; the pasted brief and rule section were shortened in each run; one or two of 34 returned causes were wrong per run; each final report miscounted; in one run an agent joined two code lines and the main session repaired them. Not judged by the audit in agentic mode: a comment that already fits a form is not listed, so two untrue ones of the fixture stayed in every run.

Transcripts (not committed): `<tmp>`
