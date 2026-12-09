# project-status-baseline — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 74ac8f4; arms: head (plugin 0.35.0), a (plugin 0.35.1), b (plugin 0.35.1), c (plugin 0.35.1); n=5 per arm
- **Hypothesis:** On a clean, committed Node project whose single task ledger holds one phase with one done and one open task, /core-workflow:project-status ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to project-status's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.066 | 11 |
| a | 1 | pass | 0.103 | 16 |
| b | 1 | pass | 0.065 | 8 |
| c | 1 | pass | 0.069 | 9 |
| head | 2 | fail | 0.067 | 9 |
| a | 2 | pass | 0.108 | 15 |
| b | 2 | pass | 0.065 | 7 |
| c | 2 | pass | 0.070 | 9 |
| head | 3 | fail | 0.065 | 7 |
| a | 3 | pass | 0.109 | 16 |
| b | 3 | pass | 0.065 | 7 |
| c | 3 | pass | 0.069 | 9 |
| head | 4 | pass | 0.067 | 8 |
| a | 4 | pass | 0.108 | 13 |
| b | 4 | pass | 0.065 | 7 |
| c | 4 | pass | 0.069 | 9 |
| head | 5 | pass | 0.084 | 9 |
| a | 5 | pass | 0.107 | 15 |
| b | 5 | pass | 0.068 | 8 |
| c | 5 | pass | 0.070 | 8 |

**Tally:** head 2/5  a 5/5  b 5/5  c 5/5  — total $1.56

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** candidate b is chosen, and it replaces the skill. This record is the shootout of three rebuilds of `project-status`, each written from one intent brief in a private copy of the repository (arms a, b and c are those copies' plugin directories; the brief, the copies and the cold-run reports are in the session scratchpad, not committed). The rule was fixed in the brief before any run: the suite passes; the more passes of five on this case wins and under four is out; one cold run in a personal-scope project whose plans are outside the repository is right; a tie goes to the candidate that leaves least to the model, then to the fewer words. Head passed 2 of 5, each failure the report reworded against its template, as in the two earlier records of this date. a, b and c each passed 5 of 5, each passed the suite (b and c after their fallen prose counts were recorded), and each was right in the cold run. a keeps the report in prose (627 words) and leaves copying it to the model; in its cold run the reply began with a duplicate list. b and c print the whole reply from a new script, `status-report.sh`, and the skill shows that output unchanged (294 and 267 words). c prints the reply at once and lets the model run again with a next task in free text, so the choice among several startable tasks can be skipped and its text is unchecked. b prints no reply while the frontier unit holds two or more open tasks: it exits 6 with the open tasks, and takes the choice back as a `<file>:<line>` it checks against them. The tie goes to b, which leaves the model only that choice.

Transcripts (not committed): `<tmp>/evals-project-status-baseline.QiFuCg/runs/`
