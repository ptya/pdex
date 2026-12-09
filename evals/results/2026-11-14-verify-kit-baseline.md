# verify-kit-baseline — 2026-11-14

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 7147e09 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.49.0); n=3 per arm
- **Hypothesis:** On a configured Node project whose one app is a small command-line tool with no verification kit, /core-workflow:verify-kit ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to verify-kit's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 0.228 | 51 |
| work | 2 | pass | 0.266 | 60 |
| work | 3 | pass | 0.263 | 59 |

**Tally:** work 2/3  — total $0.76

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Work 2 of 3; the case was 3 of 3 on both arms in its last four records, so a second set was run on both arms: `2026-11-14-verify-kit-baseline-2.md`. Read from the transcripts: the failed run gave the kit's status in prose and no `Status` field, ran the app's command by hand and wrote no per-step evidence; nothing in it touches the sentence this change adds to Step 0 (stop on a `main:` line): no run printed a `main:` line and none stopped.

Transcripts (not committed): `<tmp>/evals-verify-kit-baseline.xHMCpt/runs/`
