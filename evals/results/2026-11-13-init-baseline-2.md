# init-baseline — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** ebeabd6 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.47.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.264 | 45 |
| work | 2 | pass | 0.315 | 62 |
| work | 3 | pass | 0.309 | 55 |

**Tally:** work 3/3  — total $0.89

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** A regression check of `init` with the managed block, work arm only: work 3 of 3, where this plugin's committed version gave 3 of 3 on the same day (`2026-11-13-init-baseline.md`). Read from the transcripts: each run called `workflow-block.sh apply` once (`result: created`) and made no other write to the text file. As in the earlier record, `## Comments` was not offered and no decline was recorded: the prompt carries no answer for it and nobody can be asked.

Transcripts (not committed): `<tmp>/evals-init-baseline.irTdlX/runs/`
