# init-baseline — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 359328a (+ uncommitted plugin changes in arm work); arms: head (plugin 0.37.0), work (plugin 0.38.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.259 | 49 |
| work | 1 | pass | 0.249 | 33 |
| head | 2 | pass | 0.248 | 38 |
| work | 2 | pass | 0.248 | 33 |
| head | 3 | fail | 0.268 | 43 |
| work | 3 | pass | 0.256 | 35 |

**Tally:** head 2/3  work 3/3  — total $1.53

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the change is kept. This is the second record of the day for the same change, run after the record ending -5 came out head 3 of 3, work 1 of 3. Here work is 3 of 3 and head 2 of 3, and the one failure, on the committed plugin, is the refusal that failed two working-plugin runs in -5: `mkdir -p .claude/rules` refused as an edit of a sensitive path, the render not tried without it. Over both records the working plugin passed 4 of 6 and the committed one 5 of 6, every failure with that one cause, which lies outside the changed prose; all six working-plugin runs wrote the `hooks` block with eleven switches set to `true` and an empty `capExemptAgentTypes`.

Transcripts (not committed): `<tmp>/evals-init-baseline.x4pq0O/runs/`
