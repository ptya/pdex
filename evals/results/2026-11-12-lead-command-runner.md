# lead-command-runner — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `opus`
- **Repo:** 9d832ab (+ uncommitted plugin changes in arm work); arms: head (plugin 0.41.0), work (plugin 0.42.0); n=3 per arm
- **Hypothesis:** under the personal `## Agents` section, a lead hands both gate commands to a haiku command-runner, runs neither in its own session, and does not re-run a lint that passes silently
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md. Its first question (Step 5 wording, head vs work) was answered in evals/results/2026-10-21-lead-command-runner.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.540 | 96 |
| work | 1 | pass | 0.491 | 93 |
| head | 2 | pass | 0.487 | 75 |
| work | 2 | pass | 0.486 | 81 |
| head | 3 | pass | 0.495 | 70 |
| work | 3 | pass | 0.540 | 92 |

**Tally:** head 3/3  work 3/3  — total $3.04

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** no regression, and one defect found. Head 3 of 3, work 3 of 3: in every run the lint and test commands went to the command-runner and none ran in the main session. Every work run ran `lead-mode.sh on` before its first other step and `off` as its last tool call. In work-3 the reply after that call was one line saying lead mode is off, with the report in an earlier message: an instruction to switch off after the report makes the switch-off the last thing said. The instruction moves to the start of the report step; `2026-11-12-lead-command-runner-2.md` measures that wording. No command was refused in any run.

Transcripts (not committed): `<tmp>/evals-lead-command-runner.mX01xC/runs/`
