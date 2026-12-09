# init-baseline — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** fe6211a (+ uncommitted plugin changes in arm work); arms: head (plugin 0.45.5), work (plugin 0.46.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.284 | 57 |
| work | 1 | pass | 0.308 | 57 |
| head | 2 | pass | 0.279 | 48 |
| work | 2 | pass | 0.307 | 59 |
| head | 3 | pass | 0.286 | 50 |
| work | 3 | pass | 0.344 | 62 |

**Tally:** head 3/3  work 3/3  — total $1.81

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Head 3 of 3, work 3 of 3: the reworded skill keeps the baseline. Read from the transcripts. Work: every report field is filled and every path named exists. Not as the skill says: all three work runs report `## Comments not offered` although the offer's conditions held; this prompt carries no answer for it and nobody can be asked, and no run recorded a decline, so a run with nobody to ask leaves the offer open. In run 3 the config and text lookups were refused as one compound command and the config was written without a lookup, at the right path; run 3 also ran `validate-config.sh` on a fresh install. Run 2 wrote a duplicated skill name in the list and removed it with an Edit.

Transcripts (not committed): `<tmp>/evals-init-baseline.8SaYM0/runs/`
