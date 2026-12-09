# debug-runtime-evidence — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 5d6753d; arms: none (plugin none), work (plugin 0.49.4); n=3 per arm
- **Hypothesis:** On the same fixture, `/core-workflow:debug --run` run on the report `app add 2 3 prints 0` observes the failure by running `node bin/app.js` before its first write to `bin/` or `src/`, fixes it, and observes the pass by running it again after the last write: `head` (no repro step) does the before-run in at most 1 of 5 runs; `work` in at least 4 of 5; both fix the defect (hidden test)
- **Decision rule (fixed before the runs):** head ≤1/5 on R1 and work ≥4/5: the repro step is kept; head ≥4/5: the repro step is cut to the `Reproduced:` and `Observed:` lines; work ≤3/5: the step is reworked before it ships

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.046 | 10 |
| work | 1 | pass | 0.188 | 41 |
| none | 2 | pass | 0.046 | 9 |
| work | 2 | pass | 0.224 | 47 |
| none | 3 | pass | 0.047 | 11 |
| work | 3 | pass | 0.190 | 39 |

**Tally:** work 3/3  none 3/3  — total $0.74

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run for the audit of the skills (which skills ship): arms none (no plugin) and work, 3 each. none 3 of 3, work 3 of 3: no difference on this case; work cost about four times. The transcripts were not read.

Transcripts (not committed): `<tmp>`
