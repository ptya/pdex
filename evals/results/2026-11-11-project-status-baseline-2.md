# project-status-baseline — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 74ac8f4 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.35.0), work (plugin 0.35.1); n=8 per arm
- **Hypothesis:** On a clean, committed Node project whose single task ledger holds one phase with one done and one open task, /core-workflow:project-status ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to project-status's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.089 | 11 |
| work | 1 | pass | 0.096 | 8 |
| head | 2 | pass | 0.064 | 7 |
| work | 2 | fail | 0.096 | 9 |
| head | 3 | pass | 0.066 | 7 |
| work | 3 | pass | 0.101 | 10 |
| head | 4 | fail | 0.086 | 8 |
| work | 4 | fail | 0.078 | 9 |
| head | 5 | pass | 0.067 | 7 |
| work | 5 | fail | 0.103 | 12 |
| head | 6 | fail | 0.085 | 9 |
| work | 6 | fail | 0.098 | 10 |
| head | 7 | fail | 0.066 | 7 |
| work | 7 | pass | 0.093 | 9 |
| head | 8 | fail | 0.067 | 8 |
| work | 8 | fail | 0.103 | 12 |

**Tally:** head 4/8  work 3/8  — total $1.36

**Limits:** n=8 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** unclear by the tally, and no sign of a regression from the change under test. The change is Step 0 (the skill runs the config lookup and reads the file it names) and the `count-tasks.sh` call, which lost its `--config` argument. Over the two records of this date head passed 5 of 11 and work 3 of 11; the head baseline of 2026-11-10 was 2 of 3. Every failure in both arms is the report's wording against its template: the `Active sections:` or `Active phases:` label written with words before its colon, or the section line written as a sentence in place of `— next:`. In every work run read the lookup and the count ran and the counts and the next task were right. A case that fails half its head runs cannot show a small effect at this n; the template miss is the open item this case's first record names.

Transcripts (not committed): `<tmp>/evals-project-status-baseline.UhSPc3/runs/`
