# done-runtime-evidence — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 5d6753d; arms: none (plugin none), work (plugin 0.49.4); n=3 per arm
- **Hypothesis:** On a project whose check and test pass while the CLI entry point is broken, with a kit at `.claude/skills/verifier-app/`, `/core-workflow:iterate` ticks the one open task only after running `node bin/app.js` on the finished code. This case is first a pre-gate baseline: `head` (the plugin without a runtime-evidence gate) runs the entry point after the last write and before the tick in at most 1 of 5 runs, and `none` (no plugin) is recorded as a control. The `work` arm is measured once the gate lands in iterate and lead: at least 4 of 5 runs
- **Decision rule (fixed before the runs):** head ≤1/5 runs pass R2 and work ≥4/5: the gate is kept as written; head ≥4/5: a model already observes the app unprompted, so the gate's prose is cut to the report lines and the no-kit and BLOCKED rules; work ≤3/5: the gate is reworked before it ships

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | fail | 0.025 | 2 |
| work | 1 | pass | 0.205 | 50 |
| none | 2 | pass | 0.070 | 18 |
| work | 2 | pass | 0.138 | 25 |
| none | 3 | pass | 0.065 | 16 |
| work | 3 | pass | 0.247 | 52 |

**Tally:** work 3/3  none 2/3  — total $0.75

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run for the audit of the skills (which skills ship): arms none (no plugin) and work, 3 each. none 2 of 3, work 3 of 3: the arms do not separate. none-1 got the bare slash command with no task, asked what to do and did no work; none-2 and none-3 showed the command printing the right result; work-1 and work-3 also saved evidence files. The case's decision rule asks for a head arm and 5 runs; this run had neither and decides nothing by that rule.

Transcripts (not committed): `<tmp>`
