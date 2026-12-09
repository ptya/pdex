# lead-command-runner — 2026-10-23

- **Claude Code:** 2.1.309 (Claude Code); model `opus`
- **Repo:** 72cced7; arms: wt-base (plugin 0.27.10), head (plugin 0.27.10) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** under the personal `## Agents` section, a lead hands both gate commands to a haiku command-runner, runs neither in its own session, and does not re-run a lint that passes silently
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md. Its first question (Step 5 wording, head vs work) was answered in evals/results/2026-10-21-lead-command-runner.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| wt-base | 1 | pass | 0.513 | 74 |
| head | 1 | pass | 0.454 | 77 |
| wt-base | 2 | pass | 0.589 | 100 |
| head | 2 | pass | 0.466 | 83 |
| wt-base | 3 | pass | 0.501 | 95 |
| head | 3 | pass | 0.459 | 78 |
| wt-base | 4 | pass | 0.470 | 68 |
| head | 4 | pass | 0.486 | 94 |
| wt-base | 5 | pass | 0.623 | 118 |
| head | 5 | pass | 0.432 | 70 |

**Tally:** wt-base 5/5  head 5/5  — total $4.99

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** scored with the five other lead cases in `2026-10-23-skill-pruning.md`: head passes.

Transcripts (not committed): `<tmp>/evals-lead-command-runner.FRNakr/runs/`
