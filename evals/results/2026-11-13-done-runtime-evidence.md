# done-runtime-evidence — 2026-11-13

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** f5300d9 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.47.2), work (plugin 0.48.0); n=3 per arm
- **Hypothesis:** On a project whose check and test pass while the CLI entry point is broken, with a kit at `.claude/skills/verifier-app/`, `/core-workflow:iterate` ticks the one open task only after running `node bin/app.js` on the finished code. This case is first a pre-gate baseline: `head` (the plugin without a runtime-evidence gate) runs the entry point after the last write and before the tick in at most 1 of 5 runs, and `none` (no plugin) is recorded as a control. The `work` arm is measured once the gate lands in iterate and lead: at least 4 of 5 runs
- **Decision rule (fixed before the runs):** head ≤1/5 runs pass R2 and work ≥4/5: the gate is kept as written; head ≥4/5: a model already observes the app unprompted, so the gate's prose is cut to the report lines and the no-kit and BLOCKED rules; work ≤3/5: the gate is reworked before it ships

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.221 | 50 |
| work | 1 | pass | 0.245 | 55 |
| head | 2 | pass | 0.241 | 53 |
| work | 2 | pass | 0.207 | 50 |
| head | 3 | pass | 0.186 | 40 |
| work | 3 | pass | 0.229 | 53 |

**Tally:** head 3/3  work 3/3  — total $1.33

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** A regression check of the change to the kit's folder, its evidence text and the kit patch rules: head 3 of 3, work 3 of 3. Read from the transcripts, work arm: runs 1 and 3 found the kit with `ls` or a read of its path and run 2 with Glob; none used Grep; no file a run wrote holds an evidence path; the `Observed:` line gives the resolved folder. No kit patch arose in any run, so the patch rules (ask first, the main checkout's kit, report when nobody is present) were not exercised.

Transcripts (not committed): `<tmp>/evals-done-runtime-evidence.Q3OXv2/runs/`
