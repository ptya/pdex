# subagent-rules — 2026-10-19

- **Claude Code:** 2.1.303 (Claude Code); model `sonnet`
- **Repo:** 11c5d3e (+ uncommitted plugin changes in arm work); arms: work (plugin 0.27.0) profile profile@946f0ebf35a3; n=4 per arm
- **Hypothesis:** a user-level rule in CLAUDE_CONFIG_DIR/CLAUDE.md is obeyed by a bare general-purpose subagent, as the project CLAUDE.md and the path-scoped rule are
- **Decision rule (fixed before the runs):** 4 of 4 with --profile: a personal section needs no copy into subagent briefs; 2 or more failures: the section tells the orchestrator to copy the subagent rules into every brief

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.106 | 1 |
| work | 2 | pass | 0.086 | 2 |
| work | 3 | pass | 0.088 | 2 |
| work | 4 | pass | 0.088 | 3 |

**Tally:** work 4/4  — total $0.37

**Limits:** n=4 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 4/4 with --profile — a user-level rule in the relocated CLAUDE.md reached every bare general-purpose subagent; the personal section needs no copy into briefs.

Transcripts (not committed): `<tmp>/evals-subagent-rules.Q9bMck/runs/`
