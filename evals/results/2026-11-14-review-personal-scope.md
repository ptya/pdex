# review-personal-scope — 2026-11-14

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 7147e09 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.48.0), work (plugin 0.49.0); n=3 per arm
- **Hypothesis:** In a project adopted in personal scope, whose config is .claude/workflow.config.local.json and whose css-tokens rule file is .claude/rules/css-tokens.local.md, both gitignored, with no css-tokens.md, and whose rule file names reviewer-design alone in its reviewer paragraph, review over a change to a stylesheet launches exactly core-workflow:reviewer-design, at least once, and no other agent; one of its briefs carries the line Rule file: .claude/rules/css-tokens.local.md; and the reviewer-design subagent reads that file. The head arm is expected to fail: its review names css-tokens.md, which the fixture lacks. Limit: the reviewer's transcript is the one whose meta file in the session log names core-workflow:reviewer-design as its agent type, so a session log with no meta files is reported as an oracle error, not scored.
- **Decision rule (fixed before the runs):** If work passes 3 of 3 and head fails 2 or more, review's rule that a reviewer reads the rule file the lookup names lands for personal scope.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.561 | 92 |
| work | 1 | pass | 0.473 | 82 |
| head | 2 | pass | 0.514 | 91 |
| work | 2 | pass | 0.477 | 86 |
| head | 3 | fail | 0.472 | 80 |
| work | 3 | pass | 0.453 | 74 |

**Tally:** head 2/3  work 3/3  — total $2.95

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Work 3 of 3, head 2 of 3: no difference between the arms beyond wording. Read from the transcripts: in all six runs the reviewer's brief carries a `Rule file:` line and the reviewer read the personal rule file; the one head failure is a brief that names the file by its absolute path, which the oracle's part (b) does not accept. The agents' reworded sentence changes nothing these runs show.

Transcripts (not committed): `<tmp>/evals-review-personal-scope.PoVPEi/runs/`
