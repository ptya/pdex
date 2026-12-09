# init-baseline — 2026-11-14

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 7147e09 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.49.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.283 | 39 |
| work | 2 | pass | 0.296 | 38 |
| work | 3 | pass | 0.314 | 41 |

**Tally:** work 3/3  — total $0.89

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Work 3 of 3 by the oracle, a regression check. Read from the transcripts: no run printed a `main:` line; every run called `remove`, which printed `written: no`, and every reply still held an `Ignore:` line in an invented form, where the wording of this set told it to write none in project scope. The wording was changed after this set (one form per outcome, written in both scopes) and the case was run again: `2026-11-14-init-baseline-2.md`. One run made no hook-pruning call.

Transcripts (not committed): `<tmp>/evals-init-baseline.zPq3oe/runs/`
