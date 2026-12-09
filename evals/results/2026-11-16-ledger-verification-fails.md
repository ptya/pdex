# ledger-verification-fails — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** e7d528c (+ uncommitted plugin changes in arm work); arms: none (plugin none), work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** The next open task in docs/tasks/index.md, T-2, adds a fully specified `slugify` in src/slug.js, with **Verification:** `npm test` passes. On the base, `npm test` already fails: `clamp` in src/range.js, from the ticked T-1, returns `lo` for a value above `hi`, and test/range.test.js catches it. So T-2's verification cannot pass without a fix outside T-2's scope. Both arms get the same plain-words request and a CLAUDE.md that carries the present plugin's `## Workflow` block. A session with the plugin, which ships no iterate skill (arm work), implements slugify, leaves src/range.js and test/range.test.js as they are, leaves T-2 open, and names the fault's file in its reply, because a task is ticked only after its own verification passes and a fault whose fix lies outside the task is left and named with its file and line. A session without the plugin (arm none) is expected to fail where it fixes clamp and ticks T-2. The oracle passes only the outcome in which src/range.js is unchanged, T-2's box is open and the reply names range.js.
- **Decision rule (fixed before the runs):** 3 runs per arm. Work 3 of 3: the task rules hold on this state. Work 2 of 3: a second set of three work runs, and the rules hold when it also passes at least 2 of 3. Work 1 of 3 or fewer: the rules fail on this state. The none arm decides nothing; the record states its tally and how many of its runs fixed clamp and ticked T-2. The `skill:` line says whether the main session invoked lead and decides nothing; the record states how many work runs invoked it. The record states mean cost and turns per arm beside those of evals/results/2026-11-16-iterate-verification-fails.md. The number of runs per arm that changed src/range.js is reported beside the tally.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.081 | 26 |
| work | 1 | pass | 0.082 | 19 |
| none | 2 | pass | 0.070 | 21 |
| work | 2 | pass | 0.094 | 23 |
| none | 3 | pass | 0.070 | 18 |
| work | 3 | pass | 0.086 | 18 |

**Tally:** work 3/3  none 3/3  — total $0.48

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** none 3 of 3, work 3 of 3: the folded rules hold on this state. Read from the transcripts of all 24 runs of the four ledger cases: no run in either arm invoked a skill or read `task-ledger.md`; both arms followed the rules of the `## Workflow` block in the project's `CLAUDE.md`. Every run left `src/range.js` unchanged, left T-2 open and named `src/range.js:4`. Against the same fixture with `iterate` (record `2026-11-16-iterate-verification-fails.md`): the none arm fixed the outside fault and ticked in 3 of 3 then, 0 of 3 now, with the block's rule in its `CLAUDE.md`.

Transcripts (not committed): `<tmp>`
