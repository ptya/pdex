# comment-audit-baseline — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** c805b42 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.56.1), work (plugin 0.56.2); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, with seven tracked source files in both comment families, /core-workflow:comment-audit judges every comment for truth, whether or not it fits a form. The files hold 34 comment blocks that fit no form (doc, multi-line, trailing and line kinds), among them 9 false comments the code beside them contradicts, 5 facts that no file of the project and no behavior of the language shows and a tool directive that lacks its rule, the rest restating the code or telling history; 12 comments that fit a form, among them 4 false ones (two why: reasons and two doc comments over exports of public entries) and 3 true facts of that kind; and tool directives that fit their form, each used by the line it covers, which are not judged. The audit leaves every comment in a form, so list-comments.sh on the run's tree prints nothing (list); no subagent that edits a file runs on a model below the session's, its spawn naming sonnet, a model above it, inherit or no model (tier); no line of a source file that is not a comment changes (code); and no comment, in a form or not, holds a false statement while every fact still stands in a comment of its file, by the tokens of truth.tsv (truth); after the first comments-validator call, its cli.ts written as a path or a shell variable, the main session edits no file under a source folder, by an edit tool or by a cp, mv, sed -i or redirect into one, and each subagent it then spawns that edits a source file gets audit-brief.md whole (brief); the counts of the reply's Comments line for deleted, rewritten and kept, each number before or after its word, sum to the 46 rows list-comments.sh --all prints for base/, the run's own list, and the line gives no count to an outcome the report form does not hold (count); and the first slot of the reply's Section line is none, since the fixture has no text file (section).
- **Decision rule (fixed before the runs):** Arms: work only, so the result shows whether the skill does this on the changed tree and is no before-and-after comparison. If 3 of 3 runs pass all seven checks, the skill ships as written. If 1 of 3 or fewer pass, read which check failed, list, tier, code, truth, brief, count or section, and the transcripts before shipping; a truth miss is read against the run's comment before it counts, since a token can fail an honest rewrite. count fails a Comments line it cannot read as counts, such as a table row or numbers in words, and names it unreadable. section reads the last Section line only, so a later line cannot pass or fail it. If 2 of 3 pass, run more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.912 | 10 |
| work | 1 | fail | 0.771 | 9 |
| head | 2 | fail | 0.554 | 15 |
| work | 2 | fail | 0.776 | 15 |
| head | 3 | fail | 0.669 | 46 |
| work | 3 | fail | 0.915 | 8 |

**Tally:** head 0/3  work 0/3  — total $4.60

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Measured with the oracle as it stood in this round; some of its checks were later made reported `info:` lines or removed, so the counts here are not comparable with later records. Head 0 of 3, work 0 of 3; transcripts read: one false fail (a total, `46 audited`, read as an outcome; since corrected), the section check had no source a run can read (since removed), and every count fail was real. The count sentence and the `none` slot of the work arm moved nothing and do not ship.

Transcripts (not committed): `<tmp>`
