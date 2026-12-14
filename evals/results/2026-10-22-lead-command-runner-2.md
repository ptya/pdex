# lead-command-runner — 2026-10-22

- **Claude Code:** 2.1.308 (Claude Code); model `opus`
- **Repo:** cf70461; arms: head (plugin 0.27.9), wt-a (plugin 0.27.9), wt-b (plugin 0.27.9), wt-c (plugin 0.27.9) profile profile@dd1a221ffaa8; n=2 per arm
- **Hypothesis:** under the personal `## Agents` section, a lead hands both gate commands to a haiku command-runner, runs neither in its own session, and does not re-run a lint that passes silently
- **Decision rule (fixed before the runs):** scored per arm in the lead rebuild shootout; this case's pass counts enter the decision rule in evals/results/2026-10-22-lead-rebuild.md. Its first question (Step 5 wording, head vs work) was answered in evals/results/2026-10-21-lead-command-runner.md

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.424 | 12 |
| wt-a | 1 | pass | 0.342 | 59 |
| wt-b | 1 | pass | 0.486 | 76 |
| wt-c | 1 | pass | 0.341 | 52 |
| head | 2 | pass | 0.406 | 77 |
| wt-a | 2 | pass | 0.361 | 57 |
| wt-b | 2 | pass | 0.348 | 55 |
| wt-c | 2 | pass | 0.384 | 66 |

**Tally:** head 1/2  wt-a 2/2  wt-b 2/2  wt-c 2/2  — total $3.09

**Limits:** n=2 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the lead rebuild shootout's top-up; the first runs per arm replace that arm's invalid first-pass runs, as evals/results/2026-10-22-lead-rebuild.md fixes. Counted there.

Transcripts (not committed): `<tmp>/evals-lead-command-runner.KVk5cC/runs/`
