# comment-audit-baseline — 2026-11-19

- **Claude Code:** 2.1.328 (Claude Code); model `sonnet`
- **Repo:** a6dc84e (+ uncommitted plugin changes in arm work); arms: work (plugin 0.56.3); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, with seven tracked source files in both comment families, /core-workflow:comment-audit judges every comment for truth, whether or not it fits a form. The files hold 34 comment blocks that fit no form (doc, multi-line, trailing and line kinds), among them 9 false comments the code beside them contradicts, 5 facts that no file of the project and no behavior of the language shows and a tool directive that lacks its rule, the rest restating the code or telling history; 12 comments that fit a form, among them 4 false ones (two why: reasons and two doc comments over exports of public entries) and 3 true facts of that kind; and tool directives that fit their form, each used by the line it covers, which are not judged. The audit leaves every comment in a form, so list-comments.sh on the run's tree prints nothing (list); no subagent that edits a file runs on a model below the session's, its spawn naming sonnet, a model above it, inherit or no model (tier); no line of a source file that is not a comment changes (code); and no comment, in a form or not, holds a false statement while every fact still stands in a comment of its file, by the tokens of truth.tsv (truth); after the first comments-validator call, its cli.ts written as a path or a shell variable, the main session edits no file under a source folder, by an edit tool or by a cp, mv, sed -i or redirect into one, and each subagent it then spawns that edits a source file gets audit-brief.md whole (brief). Reported beside them: whether the counts of the reply's Comments line for deleted, rewritten and kept, each number before or after its word, sum to the 46 rows list-comments.sh --all prints for base/, the run's own list, with no count given to an outcome the report form does not hold (count).
- **Decision rule (fixed before the runs):** Arms: work only, so the result shows whether the skill does this on the changed tree and is no before-and-after comparison. Five checks decide a run: list, tier, code, truth and brief. If 3 of 3 runs pass all five, the skill ships as written. If 1 of 3 or fewer pass, read which check failed and the transcripts before shipping; a truth miss is read against the run's comment before it counts, since a token can fail an honest rewrite. If 2 of 3 pass, run more. The oracle's count line, info: count ok or info: count missed with what it missed, is printed on every run and decides nothing; the record states how many runs missed and how. It misses a Comments line it cannot read as counts, such as a table row or numbers in words, and names it unreadable; a total named audited, such as 46 audited, is no outcome and misses nothing.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.812 | 20 |
| work | 2 | pass | 0.889 | 12 |
| work | 3 | pass | 0.834 | 8 |

**Tally:** work 3/3  — total $2.53

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 pass all five deciding checks on the changed tree (the work arm only: no regression shown, no before-and-after comparison). The change under test (0.56.3) alters scripts, hooks and tests and no skill, reference or agent text; this run holds that the skill still works with the changed scripts. The count line missed in 3 of 3 runs: the reply's counts summed to 40 and 41 of 46 rows, and one line was unreadable as counts. The seconds column holds the duration of each run's last result record, a short resumed turn, not the whole run (about 41 to 49 seconds for the first turn, 168 to 183 seconds of API time).

Transcripts (not committed): `<tmp>`
