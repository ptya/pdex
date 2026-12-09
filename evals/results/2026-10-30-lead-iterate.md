# lead-iterate — 2026-10-30

- **Claude Code:** 2.1.314 (Claude Code); model `opus`
- **Repo:** 53146d8 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.29.0); n=3 per arm
- **Hypothesis:** `/core-workflow:lead` composed with `/core-workflow:iterate`, on a single-index ledger holding one open, fully specified task with a Verification line, keeps iterate's gates (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.598 | 92 |
| work | 2 | pass | 0.595 | 81 |
| work | 3 | pass | 0.541 | 82 |

**Tally:** work 3/3  — total $1.73

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3/3 with the runtime-evidence gate in the tree: iterate's existing check → test → tick path under lead still holds (the hot-path regression check for the gate).

Transcripts (not committed): `<tmp>/evals-lead-iterate.fa2ME5/runs/`
