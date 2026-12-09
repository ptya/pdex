# init-baseline — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 359328a (+ uncommitted plugin changes in arm work); arms: head (plugin 0.37.0), work (plugin 0.38.0); n=3 per arm
- **Hypothesis:** On a plain Node project with one CSS token file and no workflow config, /core-workflow:init ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to init's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.293 | 49 |
| work | 1 | fail | 0.297 | 46 |
| head | 2 | pass | 0.278 | 40 |
| work | 2 | fail | 0.190 | 26 |
| head | 3 | pass | 0.262 | 40 |
| work | 3 | pass | 0.269 | 34 |

**Tally:** head 3/3  work 1/3  — total $1.59

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** by the rule's numbers work 1 of 3 beside head 3 of 3 reads as a lost instruction, so both failed runs were read before deciding, and the case ran again (the record ending -6). The change under test: `init` Step 6 runs `hook-switches.sh list` and writes a `hooks` block with every switch `true`, and Step 10 reports it. All three working-plugin runs wrote the block, eleven switches and an empty `capExemptAgentTypes`, and reported it. The two failed runs are not about the block: the headless session refused `mkdir -p .claude/rules` as an edit of a sensitive path, the model did not try the render without it, and it reported the rule file as not written, which the oracle scores as a failure. The committed-plugin runs met the same refusal in the same record and ran the render alone.

Transcripts (not committed): `<tmp>/evals-init-baseline.Ahm9FW/runs/`
