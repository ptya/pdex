# project-status-baseline — 2026-11-10

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** a3b4640; arms: head (plugin 0.34.1); n=3 per arm
- **Hypothesis:** On a clean, committed Node project whose single task ledger holds one phase with one done and one open task, /core-workflow:project-status ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to project-status's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.066 | 15 |
| head | 2 | fail | 0.085 | 9 |
| head | 3 | pass | 0.065 | 7 |

**Tally:** head 2/3  — total $0.22

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 2 of 3, under the bar. Run 2 wrote the next task as a sentence ("The next task is T-2") where the template has the `next:` field, so that field is missing. The oracle matches the template; the skill's report is what varies. A later prose change is measured against 2 of 3.

Transcripts (not committed): `<tmp>/evals-project-status-baseline.Ouq0h4/runs/`
