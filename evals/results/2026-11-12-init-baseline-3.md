# init-baseline — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 9d832ab (+ uncommitted plugin changes in arm work); arms: head (plugin 0.41.0), work (plugin 0.42.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.291 | 48 |
| work | 1 | pass | 0.245 | 31 |
| head | 2 | pass | 0.266 | 42 |
| work | 2 | pass | 0.254 | 32 |
| head | 3 | pass | 0.284 | 47 |
| work | 3 | pass | 0.252 | 36 |

**Tally:** head 3/3  work 3/3  — total $1.59

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** no regression; the new switch reaches a project's config with no change to `init`'s text. Head 3 of 3, work 3 of 3. Every work run wrote a `hooks` block holding the eleven earlier switches and `lead-gate`, each `true`, with `capExemptAgentTypes` as an empty list; every head run wrote the eleven. No run wrote `leadCommands`, which `init` never asks about.

Transcripts (not committed): `<tmp>/evals-init-baseline.uoFfMw/runs/`
