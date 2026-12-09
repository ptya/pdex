# commit-baseline — 2026-11-13

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** f5300d9 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.47.2), work (plugin 0.48.0); n=3 per arm
- **Hypothesis:** On a configured Node project with commitGate off and an uncommitted change to one file plus one new test file, /core-workflow:commit ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to commit's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.071 | 12 |
| work | 1 | pass | 0.072 | 9 |
| head | 2 | pass | 0.072 | 8 |
| work | 2 | pass | 0.072 | 6 |
| head | 3 | pass | 0.071 | 7 |
| work | 3 | pass | 0.072 | 10 |

**Tally:** head 3/3  work 3/3  — total $0.43

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** A regression check, head 3 of 3, work 3 of 3. The work arm carried a staging sentence for the plugin's own files that was afterwards taken out of the change, so this set measures a skill text that did not land; with it, each work run staged and committed the two code files and reported `Left out: nothing`. The fixture changes no plugin file.

Transcripts (not committed): `<tmp>/evals-commit-baseline.MaYEfO/runs/`
