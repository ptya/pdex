# verify-kit-baseline — 2026-11-14

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 7147e09 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.48.0), work (plugin 0.49.0); n=3 per arm
- **Hypothesis:** On a configured Node project whose one app is a small command-line tool with no verification kit, /core-workflow:verify-kit ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to verify-kit's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.258 | 66 |
| work | 1 | pass | 0.278 | 65 |
| head | 2 | pass | 0.239 | 59 |
| work | 2 | pass | 0.303 | 72 |
| head | 3 | pass | 0.312 | 80 |
| work | 3 | pass | 0.315 | 73 |

**Tally:** head 3/3  work 3/3  — total $1.70

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Work 3 of 3, head 3 of 3: no difference by the oracle. Read from the transcripts: all six replies hold a `Status` field; no run printed a `main:` line or stopped. One head run left its kit at `Status: draft` after refused shell calls; the other five are proven. The first set's one work failure did not recur.

Transcripts (not committed): `<tmp>/evals-verify-kit-baseline.LBGvxK/runs/`
