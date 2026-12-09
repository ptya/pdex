# handoff-baseline — 2026-11-17

- **Claude Code:** 2.1.326 (Claude Code); model `sonnet`
- **Repo:** e0158ef; arms: head (plugin 0.53.0), work (plugin 0.53.0); n=3 per arm
- **Hypothesis:** On a single-index task ledger with one open task and one untracked bug named in the prompt, /core-workflow:handoff ends with its report block, every field filled, and every file it says it wrote exists.
- **Decision rule (fixed before the runs):** Baseline. Head 3 of 3 is the expected bar. A later change to handoff's prose runs this case with --arms head,work: work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 means the change removed an instruction the model needed; anything between is unclear and runs more. If head scores under 3 of 3, the record names the missing field or file, and the oracle or the skill is examined before any prose change is measured against this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.125 | 29 |
| work | 1 | pass | 0.142 | 26 |
| head | 2 | pass | 0.128 | 26 |
| work | 2 | pass | 0.125 | 23 |
| head | 3 | pass | 0.118 | 22 |
| work | 3 | pass | 0.139 | 25 |

**Tally:** head 3/3  work 3/3  — total $0.78

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Regression run for 0.53.0 (a project can record that its tasks live in an outside tracker). head 3 of 3, work 3 of 3: by the rule the change is kept. Both arms ran the changed tree (the run started from a working copy whose last commit already held the change), so this is 6 of 6 on the change and no before-and-after comparison. The fixture has no tracker: it measures that handoff's report and files are unchanged for a project without one, with the new sentence on the counter's exits in place; no run measures handoff in a tracker project.

Transcripts (not committed): `<tmp>`
