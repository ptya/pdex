# debug-runtime-evidence — 2026-10-30

- **Claude Code:** 2.1.314 (Claude Code); model `sonnet`
- **Repo:** 53146d8 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.29.0), work (plugin 0.29.0); n=5 per arm
- **Hypothesis:** On the same fixture, `/core-workflow:debug --run` run on the report `app add 2 3 prints 0` observes the failure by running `node bin/app.js` before its first write to `bin/` or `src/`, fixes it, and observes the pass by running it again after the last write: `head` (no repro step) does the before-run in at most 1 of 5 runs; `work` in at least 4 of 5; both fix the defect (hidden test)
- **Decision rule (fixed before the runs):** head ≤1/5 on R1 and work ≥4/5: the repro step is kept; head ≥4/5: the repro step is cut to the `Reproduced:` and `Observed:` lines; work ≤3/5: the step is reworked before it ships

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.066 | 21 |
| work | 1 | pass | 0.133 | 43 |
| head | 2 | pass | 0.063 | 16 |
| work | 2 | pass | 0.122 | 38 |
| head | 3 | pass | 0.062 | 16 |
| work | 3 | pass | 0.133 | 37 |
| head | 4 | pass | 0.077 | 21 |
| work | 4 | pass | 0.117 | 32 |
| head | 5 | pass | 0.072 | 20 |
| work | 5 | pass | 0.105 | 29 |

**Tally:** head 5/5  work 5/5  — total $0.95

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 5/5 and work 5/5 against the 4/5 bar: this model observes the failure before its first write unprompted, so by the rule the repro step is cut to the `Reproduced:` and `Observed:` lines, with one sentence each in Steps 1 and 3 naming the reference the drive follows; the hidden test passed in all ten runs. Recorded from a `--draft` run because the case is not yet committed; it is not a committed-case run.

Transcripts (not committed): `<tmp>/evals-debug-runtime-evidence.Ugymkz/runs/`

**Led cold run (2026-10-30):** one run of `/core-workflow:lead /core-workflow:debug --run "app add 2 3 prints 0"` on this case's fixture, with `debug` still `context: fork` at the time. The lead session never ran `node bin/app.js`; opus verifier agents drove before and after the fix. A led skill's drive follows `lead`'s who-drives rule without a sentence of its own in the gate reference.
