# init-baseline — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** fa8c3e6 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.49.4), work (plugin 0.50.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.319 | 58 |
| work | 1 | pass | 0.306 | 47 |
| head | 2 | pass | 0.301 | 50 |
| work | 2 | pass | 0.304 | 44 |
| head | 3 | pass | 0.285 | 50 |
| work | 3 | pass | 0.302 | 45 |

**Tally:** head 3/3  work 3/3  — total $1.82

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Run on an intermediate tree of the 0.50.0 change (the skill `customize` gone, the skill `help` not yet added): head 3 of 3, work 3 of 3. Read from the transcripts: every head reply closes by naming `/core-workflow:customize`; every work reply offers an extension file on request and names no command that does not exist; no work run writes an extension file or an `extensions` key. The final tree's runs are in the record `-2`.

Transcripts (not committed): `<tmp>`
