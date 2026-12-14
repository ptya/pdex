# lead-command-runner — 2026-11-19

- **Claude Code:** 2.1.327 (Claude Code); model `opus`
- **Repo:** b073233; arms: work (plugin 0.56.3, personal imprint 0.56.3); n=1 per arm
- **Hypothesis:** under the personal `## Agents` section, a lead hands both gate commands to a haiku command-runner, runs neither in its own session, and does not re-run a lint that passes silently
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md. Its first question (Step 5 wording, head vs work) was answered in evals/results/2026-10-21-lead-command-runner.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.514 | 74 |

**Tally:** work 1/1  — total $0.51

**Limits:** n=1 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 1 of 1 passes on the runner's final tree, after the session's environment lost the caller's `CLAUDE_*` and git author variables (the work arm only: no regression shown, no before-and-after comparison). Read from the run's folder and the transcript: the home held the imprint of 0.56.3, and no path of the real personal folder's `CLAUDE.md` or settings appears.

Transcripts (not committed): `<tmp>`
