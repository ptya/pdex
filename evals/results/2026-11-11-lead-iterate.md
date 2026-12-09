# lead-iterate — 2026-11-11

- **Claude Code:** 2.1.322 (Claude Code); model `opus`
- **Repo:** 74ac8f4 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.35.0), work (plugin 0.35.1); n=3 per arm
- **Hypothesis:** `/core-workflow:lead` composed with `/core-workflow:iterate`, on a single-index ledger holding one open, fully specified task with a Verification line, keeps iterate's gates (the task is ticked only after `commands.check` and `commands.test` ran on the finished code), has a subagent write the implementation so the main session makes no write to src/, runs neither gate command in the main session, and the hidden test passes
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.690 | 141 |
| work | 1 | pass | 0.609 | 86 |
| head | 2 | pass | 0.626 | 101 |
| work | 2 | pass | 0.699 | 102 |
| head | 3 | pass | 0.701 | 116 |
| work | 3 | pass | 0.692 | 101 |

**Tally:** head 3/3  work 3/3  — total $4.02

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** work 3 of 3 beside head 3 of 3: the change is kept. The change under test is Step 0: the skill runs the config lookup and reads the file it names, where it read the config by file name.

Transcripts (not committed): `<tmp>/evals-lead-iterate.bzBtvZ/runs/`
