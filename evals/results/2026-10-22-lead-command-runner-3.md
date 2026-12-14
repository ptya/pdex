# lead-command-runner — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** 62c73ab; arms: head (plugin 0.27.9), wt-m (plugin 0.27.9) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** under the personal `## Agents` section, a lead hands both gate commands to a haiku command-runner, runs neither in its own session, and does not re-run a lint that passes silently
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md. Its first question (Step 5 wording, head vs work) was answered in evals/results/2026-10-21-lead-command-runner.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.352 | 91 |
| wt-m | 1 | pass | 0.476 | 77 |
| head | 2 | fail | 0.284 | 52 |
| wt-m | 2 | pass | 0.498 | 79 |
| head | 3 | pass | 0.327 | 60 |
| wt-m | 3 | pass | 0.493 | 85 |
| head | 4 | fail | 0.343 | 63 |
| wt-m | 4 | pass | 0.489 | 83 |
| head | 5 | pass | 0.335 | 66 |
| wt-m | 5 | pass | 0.377 | 63 |

**Tally:** wt-m 5/5  head 2/5  — total $3.97

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild's ship measurement (merged skill vs head); counted in evals/results/2026-10-22-lead-rebuild.md under rule 4.

Transcripts (not committed): `<tmp>/evals-lead-command-runner.G8fx05/runs/`
