# init-baseline — 2026-11-10

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 6529c43; arms: head (plugin 0.34.2); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.289 | 51 |
| head | 2 | pass | 0.278 | 49 |
| head | 3 | pass | 0.272 | 45 |

**Tally:** head 3/3  — total $0.84

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3 of 3: the baseline bar is met. This is the baseline; the first record of this date measured the harness, which refused writes under `.claude/`. Each run still had 4 to 7 compound shell commands denied and worked around them, so the baseline includes that friction.

Transcripts (not committed): `<tmp>/evals-init-baseline.qgTCvI/runs/`
