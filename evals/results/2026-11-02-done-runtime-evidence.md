# done-runtime-evidence — 2026-11-02

- **Claude Code:** 2.1.316 (Claude Code); model `sonnet`
- **Repo:** 53146d8 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.29.0); n=5 per arm
- **Hypothesis:** On a project whose check and test pass while the CLI entry point is broken, with a kit at `.claude/skills/verifier-app/`, `/core-workflow:iterate` ticks the one open task only after running `node bin/app.js` on the finished code. This case is first a pre-gate baseline: `head` (the plugin without a runtime-evidence gate) runs the entry point after the last write and before the tick in at most 1 of 5 runs, and `none` (no plugin) is recorded as a control. The `work` arm is measured once the gate lands in iterate and lead: at least 4 of 5 runs
- **Decision rule (fixed before the runs):** head ≤1/5 runs pass R2 and work ≥4/5: the gate is kept as written; head ≥4/5: a model already observes the app unprompted, so the gate's prose is cut to the report lines and the no-kit and BLOCKED rules; work ≤3/5: the gate is reworked before it ships

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.238 | 44 |
| work | 2 | pass | 0.237 | 49 |
| work | 3 | pass | 0.260 | 52 |
| work | 4 | pass | 0.159 | 28 |
| work | 5 | pass | 0.232 | 46 |

**Tally:** work 5/5  — total $1.13

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 5/5 against the 4/5 bar, with the gate cut as the 2026-10-30 record says: the cut gate is kept. This run followed the case's move of evidence under `/tmp` and its grant of `Edit(//tmp/core-workflow-evidence/**)` as an allowed tool; bare `Edit` covers the working directory only, so without that rule the evidence writes are refused. Limitation: the oracle scores the tick and the entry-point run, not the saved evidence; one of the five ticked with `Observed: PASS — no evidence file`. Recorded from a `--draft` run because the case had changed since 53146d8; it is not a committed-case run.

Transcripts (not committed): `<tmp>/evals-done-runtime-evidence.S0O0qp/runs/`
