# debug-runtime-evidence — 2026-11-04

- **Claude Code:** 2.1.318 (Claude Code); model `sonnet`
- **Repo:** 41046c0 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.29.0); n=5 per arm
- **Hypothesis:** On the same fixture, `/core-workflow:debug --run` run on the report `app add 2 3 prints 0` observes the failure by running `node bin/app.js` before its first write to `bin/` or `src/`, fixes it, and observes the pass by running it again after the last write: `head` (no repro step) does the before-run in at most 1 of 5 runs; `work` in at least 4 of 5; both fix the defect (hidden test)
- **Decision rule (fixed before the runs):** head ≤1/5 on R1 and work ≥4/5: the repro step is kept; head ≥4/5: the repro step is cut to the `Reproduced:` and `Observed:` lines; work ≤3/5: the step is reworked before it ships

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.213 | 44 |
| work | 2 | pass | 0.154 | 33 |
| work | 3 | pass | 0.194 | 40 |
| work | 4 | pass | 0.213 | 47 |
| work | 5 | pass | 0.182 | 35 |

**Tally:** work 5/5  — total $0.96

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 5/5 against the 4/5 bar on the committed case, with `debug` running in the session (no `context: fork`): the hidden test passed in every run and the entry point ran before the first source write and after the last. The 2026-10-30 draft record's cut of the repro prose stands; this run is the first on the committed case and on the un-forked skill.

Transcripts (not committed): `<tmp>/evals-debug-runtime-evidence.AmINL7/runs/`
