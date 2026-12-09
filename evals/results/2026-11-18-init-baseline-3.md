# init-baseline — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** e52884e (+ uncommitted plugin changes in arm work); arms: work (plugin 0.56.1); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.265 | 36 |
| work | 2 | pass | 0.294 | 44 |
| work | 3 | pass | 0.262 | 39 |

**Tally:** work 3/3  — total $0.82

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 pass on the changed tree (the work arm only: no regression shown, no before-and-after comparison). The change under test alters scripts, hooks and tests and no skill, reference or agent text; this run holds that the skill still works with the changed scripts.

Transcripts (not committed): `<tmp>`
