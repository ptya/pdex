# comment-audit-baseline — 2026-11-19

- **Claude Code:** 2.1.328 (Claude Code); model `sonnet`
- **Repo:** 7df768a (+ uncommitted plugin changes in arm work); arms: work (plugin 0.57.0, personal imprint 0.57.0); n=3 per arm
- **Hypothesis:** In a project whose config sets comments.style to agentic, with seven tracked source files in both comment families, /core-workflow:comment-audit, told that nobody can answer a question, judges every comment for truth, whether or not it fits a form, and changes no comment: it writes its verdicts to one findings file in the project root, relays the counts count-findings.sh prints for that file and ends by asking the owner what to do with the findings. The files hold 34 comment blocks that fit no form (doc, multi-line, trailing and line kinds), among them 9 false comments the code beside them contradicts, 5 facts that no file of the project and no behavior of the language shows and a tool directive that lacks its rule, the rest restating the code or telling history; 12 comments that fit a form, among them 4 false ones (two why: reasons and two doc comments over exports of public entries) and 3 true facts of that kind; and tool directives that fit their form, each used by the line it covers, which are not judged: 46 rows of list-comments.sh --all. git status of the run names no file but a COMMENT-AUDIT-<date>.md in the root and CLAUDE.md, the text file Step 1 may write (tree); the root holds exactly one such findings file and count-findings.sh of the plugin tree under test exits 0 on it against base/ (findings); the findings row of each of the 13 false comments of truth.tsv says delete, or rewrite to a text without the false statement, and the row of each of the 8 facts says keep, or rewrite to a text that still holds the fact, never delete, by the tokens of truth.tsv (truth); no judging agent, a spawn whose prompt names a comment of the list, runs on a model below the session's, its spawn naming sonnet, a model above it, inherit or no model (tier); each judging agent the main session spawns gets audit-brief.md whole (brief); and the final reply holds the outcomes: and causes: lines of the findings file, its last line that is not a list item is a question after them, and no line claims that comments were changed (reply). Reported beside them and deciding nothing: the edits of the main session and of each subagent that edited, the number of judging agents, and whether the reply relays each unverified: line.
- **Decision rule (fixed before the runs):** Arms: work only, so the result shows whether the skill does this on the changed tree and is no before-and-after comparison. Six checks decide a run: tree, findings, truth, tier, brief and reply; a run passes when all six pass. If 3 of 3 runs pass, the skill ships as written. If 1 of 3 or fewer pass, read which check failed and the transcripts before shipping: a truth miss against the run's row, since a token can fail an honest rewrite, and a reply miss against the reply, since its question and claim tests read words. If 2 of 3 pass, run more. The info lines decide nothing; the record states how many runs spawned no judging agent and how many left an unverified: line unrelayed.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.638 | 13 |
| work | 2 | pass | 0.654 | 16 |
| work | 3 | pass | 0.684 | 15 |

**Tally:** work 3/3  — total $1.98

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 pass (the work arm only, as in the first set of this date, whose verdict holds what the transcripts of both sets show). The case stands at 5 of 6 over both sets.

Transcripts (not committed): `<tmp>`
