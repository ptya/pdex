# customize-baseline — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** e40f155 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.44.0), work (plugin 0.45.0); n=3 per arm
- **Hypothesis:** On a configured Node project with no extensions registered, /core-workflow:customize ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to customize's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.083 | 12 |
| work | 1 | pass | 0.081 | 12 |
| head | 2 | pass | 0.086 | 13 |
| work | 2 | fail | 0.078 | 13 |
| head | 3 | fail | 0.081 | 13 |
| work | 3 | pass | 0.083 | 11 |

**Tally:** head 2/3  work 2/3  — total $0.49

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 2 of 3, work 2 of 3: no difference between the arms. Read from the transcripts: both failures are one event on either arm. head-3 and work-2 each ran `mkdir -p .claude/workflow` through Bash, the headless session refused it ("which is a sensitive file"), and the session stopped without trying the Write tool; head-3 then closed without the `Customize:` block, work-2 with the block marked not written. The four passing runs created the folder through Write. work-2 never used the `plans:` value after the lookup, so the reworded sentence, the only change to this skill, shows no effect. Outside this change: `customize` has no instruction for a refused `mkdir`.

Transcripts (not committed): `<tmp>`
