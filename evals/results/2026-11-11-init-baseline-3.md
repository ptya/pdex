# init-baseline — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 8d71e4e (+ uncommitted plugin changes in arm work); arms: head (plugin 0.36.0), work (plugin 0.37.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.250 | 40 |
| work | 1 | pass | 0.232 | 32 |
| head | 2 | pass | 0.294 | 51 |
| work | 2 | pass | 0.217 | 31 |
| head | 3 | pass | 0.262 | 41 |
| work | 3 | fail | 0.245 | 33 |

**Tally:** head 3/3  work 2/3  — total $1.50

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** unclear by the rule above, so the case ran again (the record ending -4). Head 3 of 3, work 2 of 3. The change under test is one sentence near the top of `init`, which now says hooks find the config through the lookup, and the list of hook switches in `config-schema.md`. The failed run is not about either: the headless session refused one compound shell command, `mkdir -p .claude/rules && sh …/render-pack.sh …`, as an edit of a sensitive path, the model did not try another form, and it reported the rule file as not written, which the oracle scores as a failure. The same refusal is in this case's baseline, whose runs worked around it.

Transcripts (not committed): `<tmp>/evals-init-baseline.KhCvr4/runs/`
