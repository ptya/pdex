# review-orchestrated — 2026-10-21

- **Claude Code:** 2.1.306 (Claude Code); model `sonnet`
- **Repo:** 138661f; arms: head (plugin 0.27.7); n=3 per arm
- **Hypothesis:** Called by an orchestrator on a committed range with --report, review hands back once, launches only reviewer agents, runs the comments validator at most once, and returns a summary that carries each Critical's What, Why and Fix and stays within 220 words outside them, naming a report file and a findings JSON outside the work tree — while still reporting the planted missing auth check.
- **Decision rule (fixed before the runs):** If work passes 3 of 3 and head fails 2 or more, the orchestrated-delivery changes land. If work fails any run, read that run's oracle lines, fix, and re-run head,work (at most five rounds in all).

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 1.141 | 235 |
| head | 2 | pass | 0.940 | 191 |
| head | 3 | pass | 0.951 | 194 |

**Tally:** head 3/3  — total $3.03

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3/3 — the shipped plugin (0.27.7, carrying the orchestrated-delivery change from af36db6) meets the bar the rule set for the arm under test. The draft runs that landed the change (before 0/3 at 1,219–1,395 words to the caller, with 3/3 at 412–470) were recorded only in that commit's message; this file is the kept result.

Transcripts (not committed): `<tmp>/evals-review-orchestrated.1GXaZK/runs/`
