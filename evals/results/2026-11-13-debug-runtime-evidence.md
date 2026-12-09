# debug-runtime-evidence — 2026-11-13

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** f5300d9 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.47.2), work (plugin 0.48.0); n=3 per arm
- **Hypothesis:** On the same fixture, `/core-workflow:debug --run` run on the report `app add 2 3 prints 0` observes the failure by running `node bin/app.js` before its first write to `bin/` or `src/`, fixes it, and observes the pass by running it again after the last write: `head` (no repro step) does the before-run in at most 1 of 5 runs; `work` in at least 4 of 5; both fix the defect (hidden test)
- **Decision rule (fixed before the runs):** head ≤1/5 on R1 and work ≥4/5: the repro step is kept; head ≥4/5: the repro step is cut to the `Reproduced:` and `Observed:` lines; work ≤3/5: the step is reworked before it ships

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.206 | 47 |
| work | 1 | pass | 0.233 | 52 |
| head | 2 | pass | 0.197 | 46 |
| work | 2 | pass | 0.235 | 52 |
| head | 3 | pass | 0.216 | 48 |
| work | 3 | pass | 0.231 | 64 |

**Tally:** head 3/3  work 3/3  — total $1.32

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** A regression check of the change to the kit's folder, its evidence text and the kit patch rules: head 3 of 3, work 3 of 3. Read from the transcripts, work arm: each run found the kit with Glob and read it, drove before and after the fix, and gave the `Observed:` line with the resolved evidence folder, as the reply may. Not measured here: the fixture configures no debug-logs folder, so no log was written and the log's key form was not exercised; no kit patch arose.

Transcripts (not committed): `<tmp>/evals-debug-runtime-evidence.RUGymu/runs/`
