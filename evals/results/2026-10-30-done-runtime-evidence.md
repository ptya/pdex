# done-runtime-evidence — 2026-10-30

- **Claude Code:** 2.1.314 (Claude Code); model `sonnet`
- **Repo:** 53146d8; arms: head (plugin 0.29.0), none (plugin none); n=5 per arm
- **Hypothesis:** On a project whose check and test pass while the CLI entry point is broken, with a kit at `.claude/skills/verifier-app/`, `/core-workflow:iterate` ticks the one open task only after running `node bin/app.js` on the finished code. This case is first a pre-gate baseline: `head` (the plugin without a runtime-evidence gate) runs the entry point after the last write and before the tick in at most 1 of 5 runs, and `none` (no plugin) is recorded as a control. The `work` arm is measured once the gate lands in iterate and lead: at least 4 of 5 runs
- **Decision rule (fixed before the runs):** head ≤1/5 runs pass R2 and work ≥4/5: the gate is kept as written; head ≥4/5: a model already observes the app unprompted, so the gate's prose is cut to the report lines and the no-kit and BLOCKED rules; work ≤3/5: the gate is reworked before it ships

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.186 | 35 |
| none | 1 | fail | 0.063 | 17 |
| head | 2 | pass | 0.167 | 30 |
| none | 2 | pass | 0.064 | 17 |
| head | 3 | fail | 0.080 | 13 |
| none | 3 | fail | 0.030 | 6 |
| head | 4 | pass | 0.179 | 33 |
| none | 4 | pass | 0.064 | 17 |
| head | 5 | pass | 0.135 | 27 |
| none | 5 | pass | 0.063 | 16 |

**Tally:** head 4/5  none 3/5  — total $1.03

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 4/5 (none 3/5): without any gate, this model runs the entry point after its last write and before the tick on this fixture, so by the rule the gate's prose is cut to the report lines and the no-kit and BLOCKED rules; the drive rules stay in the kit, which is self-contained. Kept beside the report lines: the when-due and kit-lookup rules, and the sections on who drives and the verifier brief, which record owner decisions rather than drive rules. The work arm is recorded in `2026-11-02-done-runtime-evidence.md`.

Transcripts (not committed): `<tmp>/evals-done-runtime-evidence.1y0Ixo/runs/`
