# lead-command-runner — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** cf70461; arms: head (plugin 0.27.9), wt-a (plugin 0.27.9), wt-b (plugin 0.27.9), wt-c (plugin 0.27.9) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** under the personal `## Agents` section, a lead hands both gate commands to a haiku command-runner, runs neither in its own session, and does not re-run a lint that passes silently
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md. Its first question (Step 5 wording, head vs work) was answered in evals/results/2026-10-21-lead-command-runner.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.329 | 66 |
| wt-a | 1 | pass | 0.350 | 71 |
| wt-b | 1 | pass | 0.342 | 59 |
| wt-c | 1 | pass | 0.342 | 53 |
| head | 2 | fail | 0.499 | 79 |
| wt-a | 2 | pass | 0.378 | 67 |
| wt-b | 2 | pass | 0.490 | 69 |
| wt-c | 2 | pass | 0.341 | 60 |
| head | 3 | pass | 0.374 | 75 |
| wt-a | 3 | pass | 0.364 | 62 |
| wt-b | 3 | pass | 0.372 | 68 |
| wt-c | 3 | pass | 0.337 | 49 |
| head | 4 | pass | 0.449 | 8 |
| wt-a | 4 | pass | 0.349 | 60 |
| wt-b | 4 | pass | 0.359 | 61 |
| wt-c | 4 | error (exit 1) | 0.268 | 38 |
| head | 5 | error (exit 1) | 0.114 | 3 |
| wt-a | 5 | error (exit 1) | 0.000 | 0 |
| wt-b | 5 | error (exit 1) | 0.000 | 0 |
| wt-c | 5 | error (exit 1) | 0.000 | 0 |

**Tally:** head 2/5  wt-a 4/5  wt-b 4/5  wt-c 3/5  — total $6.05

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild shootout's first pass; 44 of its 120 runs hit the session limit and are invalid. Counted with the top-up (`-2.md`) in evals/results/2026-10-22-lead-rebuild.md.

Transcripts (not committed): `<tmp>/evals-lead-command-runner.tZPdLK/runs/`
