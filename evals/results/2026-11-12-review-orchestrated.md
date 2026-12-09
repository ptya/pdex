# review-orchestrated — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 1c8fc64 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.39.0), work (plugin 0.40.0); n=3 per arm
- **Hypothesis:** Called by an orchestrator on a committed range with --report, review hands back once, launches only reviewer agents, runs the comments validator at most once, and returns a summary that carries each Critical's What, Why and Fix and stays within 220 words outside them, naming a report file and a findings JSON outside the work tree — while still reporting the planted missing auth check.
- **Decision rule (fixed before the runs):** If work passes 3 of 3 and head fails 2 or more, the orchestrated-delivery changes land. If work fails any run, read that run's oracle lines, fix, and re-run head,work (at most five rounds in all).

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 1.200 | 238 |
| work | 1 | pass | 0.922 | 184 |
| head | 2 | pass | 1.160 | 238 |
| work | 2 | pass | 1.156 | 231 |
| head | 3 | pass | 1.142 | 224 |
| work | 3 | pass | 1.097 | 221 |

**Tally:** head 3/3  work 3/3  — total $6.68

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the change lands. Work 3 of 3 and head 3 of 3: with the reworded reviewer paragraph in the pack sources, which a review of a project without a config reads, the same reviewers launch and the hand-back keeps its shape.

Transcripts (not committed): `<tmp>/evals-review-orchestrated.qh5HLX/runs/`
