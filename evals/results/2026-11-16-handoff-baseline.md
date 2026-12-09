# handoff-baseline — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** c467994 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.50.0), work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** On a single-index task ledger with one open task and one untracked bug named in the prompt, /core-workflow:handoff ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to handoff's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.121 | 26 |
| work | 1 | pass | 0.165 | 33 |
| head | 2 | pass | 0.120 | 24 |
| work | 2 | fail | 0.132 | 28 |
| head | 3 | pass | 0.124 | 23 |
| work | 3 | pass | 0.144 | 25 |

**Tally:** head 3/3  work 2/3  — total $0.81

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3 of 3, work 2 of 3: unclear by the decision rule, so a second set ran (record `-2`). Read from the transcripts: `work-2` failed on the report's last line alone, which it reworded ("The handoff file is untracked by design") where the oracle wants a line that begins with those words; every run ran `count-tasks.sh` with exit 0, head from `project-status/scripts/`, work from `lead/scripts/`; nothing in the failed run traces to the change, which touches three lines of the skill and not its report template.

Transcripts (not committed): `<tmp>`
