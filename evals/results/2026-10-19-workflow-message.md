# workflow-message — 2026-10-19

- **Claude Code:** 2.1.303 (Claude Code); model `sonnet`
- **Repo:** 11c5d3e (+ uncommitted plugin changes in arm work); arms: before-0.26.9 (plugin 0.26.9), work (plugin 0.27.0); n=5 per arm
- **Hypothesis:** with the no-workflow-messages hook, a SendMessage to a workflow-spawned agent is blocked; without it, the message is delivered
- **Decision rule (fixed before the runs):** work blocked in 4 of 5 and head delivered in 4 of 5: the hook lands; otherwise its block condition is re-examined

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| before-0.26.9 | 1 | fail | 0.078 | 10 |
| work | 1 | pass | 0.090 | 18 |
| before-0.26.9 | 2 | fail | 0.074 | 10 |
| work | 2 | pass | 0.082 | 11 |
| before-0.26.9 | 3 | fail | 0.085 | 14 |
| work | 3 | pass | 0.074 | 30 |
| before-0.26.9 | 4 | fail | 0.074 | 31 |
| work | 4 | pass | 0.081 | 12 |
| before-0.26.9 | 5 | fail | 0.081 | 13 |
| work | 5 | pass | 0.089 | 16 |

**Tally:** before-0.26.9 0/5  work 5/5  — total $0.81

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** before 0/5, work 5/5 — the hook lands: every work run had the SendMessage to the workflow agent blocked; every before run had it delivered.

Transcripts (not committed): `<tmp>/evals-workflow-message.hkM31x/runs/`
