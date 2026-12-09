# init-baseline — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** ad380e1 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.35.1), work (plugin 0.36.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.230 | 39 |
| work | 1 | pass | 0.238 | 32 |
| head | 2 | pass | 0.282 | 47 |
| work | 2 | pass | 0.229 | 29 |
| head | 3 | pass | 0.240 | 41 |
| work | 3 | pass | 0.251 | 32 |

**Tally:** head 3/3  work 3/3  — total $1.47

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 3 of 3: the change is kept. The change under test is in a reference `init` reads, `config-schema.md`: a fourth optional top-level key, `hooks`, which `init` never writes or asks about. These runs show the added paragraph does not make `init` write or ask about the key on a first run.

Transcripts (not committed): `<tmp>/evals-init-baseline.xpMqJv/runs/`
