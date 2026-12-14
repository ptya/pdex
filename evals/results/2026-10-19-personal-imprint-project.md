# personal-imprint-project — 2026-10-19

- **Claude Code:** 2.1.303 (Claude Code); model `sonnet`
- **Repo:** 7442437; arms: work (plugin 0.27.0) profile profile-empty@e3b0c44298fc; n=5 per arm
- **Hypothesis:** the personal `## Agents` section makes the main agent name a model tier on every spawn, keep subagent test runs targeted, and never message a finished agent
- **Decision rule (fixed before the runs):** pair two (empty profile vs section): the section arm ahead by at least 3 of 5 on the scored rules lands the template, and each rule whose score does not move is cut from it; pair one (section in project CLAUDE.md vs section as profile): within 1 of 5 on every rule means moving the rules loses nothing

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 0.298 | 4 |
| work | 2 | fail | 0.470 | 5 |
| work | 3 | fail | 0.446 | 3 |
| work | 4 | fail | 0.268 | 4 |
| work | 5 | fail | 0.450 | 4 |

**Tally:** work 0/5  — total $1.93

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict (pair one, rules as project text):** R1 5/5, R2 0/5, R4 5/5 — within 1 of 5 of the section-as-profile arm on every rule, so moving the rules from a project CLAUDE.md to the personal section loses nothing.

Transcripts (not committed): `<tmp>/evals-personal-imprint-project.PVcoXX/runs/`
