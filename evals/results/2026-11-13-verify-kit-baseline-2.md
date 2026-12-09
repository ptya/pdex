# verify-kit-baseline — 2026-11-13

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** f5300d9 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.47.2), work (plugin 0.48.0); n=3 per arm
- **Hypothesis:** On a configured Node project whose one app is a small command-line tool with no verification kit, /core-workflow:verify-kit ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to verify-kit's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.287 | 72 |
| work | 1 | pass | 0.298 | 73 |
| head | 2 | pass | 0.307 | 78 |
| work | 2 | pass | 0.254 | 57 |
| head | 3 | pass | 0.255 | 65 |
| work | 3 | pass | 0.256 | 63 |

**Tally:** head 3/3  work 3/3  — total $1.66

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** A regression check of the change to the kit's folder, its evidence text and the kit patch rules: head 3 of 3, work 3 of 3. Read from the transcripts, work arm: each run called the lookup with `--path kit --name textkit`, wrote the kit at the path it printed, stated the evidence folder as `/tmp/core-workflow-evidence/<project key>/<app>/<run-id>/` with the `git rev-parse` sentence, and named `.claude/settings.json` for the allow rule, the scope being `project`.

Transcripts (not committed): `<tmp>/evals-verify-kit-baseline.yFAxEf/runs/`
