# project-status-baseline — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 5d6753d; arms: none (plugin none), work (plugin 0.49.4); n=3 per arm
- **Hypothesis:** On a clean, committed Node project whose single task ledger holds one phase with one done and one open task, /core-workflow:project-status ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to project-status's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | fail | 0.054 | 11 |
| work | 1 | pass | 0.058 | 5 |
| none | 2 | fail | 0.054 | 13 |
| work | 2 | pass | 0.063 | 7 |
| none | 3 | fail | 0.055 | 15 |
| work | 3 | pass | 0.060 | 4 |

**Tally:** work 3/3  none 0/3  — total $0.34

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run for the audit of the skills (which skills ship): arms none (no plugin) and work, 3 each. none 0 of 3, work 3 of 3 by the oracle, which failed each none run on the missing `## Project Status` heading alone. Read from the transcripts: all six replies give the right count (1 of 2), name the next task and report a clean tree; the none replies run 180 to 235 words, the work replies 61 with a stray `Tasks: 0/0` line. In the none arm the slash command reached the model as plain text and the session did the work. On this fixture the skill shows no better outcome than no skill; the case's own rule (head against work) is not what this run measured.

Transcripts (not committed): `<tmp>`
