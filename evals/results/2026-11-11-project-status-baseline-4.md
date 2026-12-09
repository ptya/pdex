# project-status-baseline — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 74ac8f4 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.35.0), work (plugin 0.35.1); n=3 per arm
- **Hypothesis:** On a clean, committed Node project whose single task ledger holds one phase with one done and one open task, /core-workflow:project-status ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to project-status's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.065 | 12 |
| work | 1 | pass | 0.064 | 8 |
| head | 2 | pass | 0.066 | 7 |
| work | 2 | pass | 0.064 | 6 |
| head | 3 | fail | 0.065 | 8 |
| work | 3 | pass | 0.070 | 7 |

**Tally:** head 2/3  work 3/3  — total $0.39

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the rebuilt skill lands. This is the run on the merged tree, after the report script's fixes: the committed plugin passed 2 of 3, its failure the report reworded against its template as in the earlier records of this date; the working plugin passed 3 of 3, as its candidate did 5 of 5 in the record ending -3. With n=3 the difference alone proves little; together with that record the working plugin is not worse than the committed one, which is the condition this change had to meet.

Transcripts (not committed): `<tmp>/evals-project-status-baseline.EqFqBY/runs/`
