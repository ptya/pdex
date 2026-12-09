# lead-iterate — 2026-11-13

- **Claude Code:** 2.1.325 (Claude Code); model `opus`
- **Repo:** 9d81ac4 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.47.2), work (plugin 0.48.0); n=3 per arm
- **Hypothesis:** `/core-workflow:lead` composed with `/core-workflow:iterate`, on a single-index ledger holding one open, fully specified task with a Verification line, keeps iterate's gates (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.640 | 103 |
| work | 1 | pass | 0.757 | 129 |
| head | 2 | pass | 0.640 | 141 |
| work | 2 | pass | 0.769 | 122 |
| head | 3 | pass | 0.708 | 125 |
| work | 3 | pass | 0.764 | 122 |

**Tally:** head 3/3  work 3/3  — total $4.28

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** A regression check of `lead` after `runtime-evidence.md` changed: head 3 of 3, work 3 of 3, and no difference in behaviour between the arms. Read from the transcripts: every run read the reference; the fixture holds no kit, so each task ended `Observed: SKIP — none — no kit`; the runs looked for a kit with Glob or `ls` in both arms and none used Grep. Not exercised: no run started a verifier agent, so the brief's kit-to-patch and presence inputs were filled by no run, and no kit patch arose. Refused compound or variable-holding commands in every run were retried another way.

Transcripts (not committed): `<tmp>/evals-lead-iterate.izq5kb/runs/`
