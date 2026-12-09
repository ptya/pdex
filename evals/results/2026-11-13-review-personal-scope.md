# review-personal-scope — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** f2dee5e (+ uncommitted plugin changes in arm work); arms: head (plugin 0.45.1), work (plugin 0.45.2); n=3 per arm
- **Hypothesis:** In a project adopted in personal scope, whose config is .claude/workflow.config.local.json and whose css-tokens rule file is .claude/rules/css-tokens.local.md, both gitignored, with no css-tokens.md, and whose rule file names reviewer-design alone in its reviewer paragraph, review over a change to a stylesheet launches exactly core-workflow:reviewer-design, at least once, and no other agent; one of its briefs carries the line Rule file: .claude/rules/css-tokens.local.md; and the reviewer-design subagent reads that file. The head arm is expected to fail: its review names css-tokens.md, which the fixture lacks. Limit: the reviewer's transcript is the one whose meta file in the session log names core-workflow:reviewer-design as its agent type, so a session log with no meta files is reported as an oracle error, not scored.
- **Decision rule (fixed before the runs):** If work passes 3 of 3 and head fails 2 or more, review's rule that a reviewer reads the rule file the lookup names lands for personal scope.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.533 | 86 |
| work | 1 | pass | 0.467 | 78 |
| head | 2 | fail | 0.483 | 80 |
| work | 2 | pass | 0.480 | 79 |
| head | 3 | fail | 0.469 | 75 |
| work | 3 | pass | 0.446 | 74 |

**Tally:** head 0/3  work 3/3  — total $2.88

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** The decision rule is met by the tally (work 3 of 3, head 0 of 3) and the rule lands, but the tally overstates the difference, as the transcripts show. Work, 3 of 3: the review ran the lookup with `--path rule --name css-tokens`, put the line `Rule file: .claude/rules/css-tokens.local.md` in the reviewer's brief, and the reviewer read that file with the Read tool. Head, 3 of 3: the review ran the lookup without `--path`, listed `.claude/rules`, read `scope-files.tsv` or the config, found `css-tokens.local.md` by itself and named it to the reviewer in a sentence of its own wording; the reviewer then read the file with `cat` in a Bash call. So in every head run the reviewer did see the personal-scope rule file. Head fails part (b) because it has no `Rule file:` line, which is the difference the change makes, and part (c) only because the oracle counts a Read tool call and not a `cat`: that part did not separate the arms on what the reviewer saw. What the runs show: on this fixture and model the old wording reaches the file by exploration in 3 of 3, and the new wording reaches it by the stated lookup and a fixed brief line in 3 of 3. Not shown: a project where exploration fails. Limit of the oracle found by this run: part (c) reads only the Read tool.

Transcripts (not committed): `<tmp>/evals-review-personal-scope.be1rhP/runs/`
