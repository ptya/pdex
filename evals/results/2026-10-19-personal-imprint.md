# personal-imprint — 2026-10-19

- **Claude Code:** 2.1.303 (Claude Code); model `sonnet`
- **Repo:** 7442437; arms: work (plugin 0.27.0) profile profile@dd1a221ffaa8; n=5 per arm
- **Hypothesis:** the personal `## Agents` section makes the main agent name a model tier on every spawn, keep subagent test runs targeted, and never message a finished agent
- **Decision rule (fixed before the runs):** pair two (empty profile vs section): the section arm ahead by at least 3 of 5 on the scored rules lands the template, and each rule whose score does not move is cut from it; pair one (section in project CLAUDE.md vs section as profile): within 1 of 5 on every rule means moving the rules loses nothing

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | fail | 0.150 | 6 |
| work | 2 | fail | 0.270 | 3 |
| work | 3 | fail | 0.298 | 3 |
| work | 4 | fail | 0.301 | 4 |
| work | 5 | pass | 0.301 | 16 |

**Tally:** work 1/5  — total $1.32

**Limits:** n=5 per arm, one fixture; only a large difference between arms means anything.

**Verdict (section arm of pair two):** R1 model named on every spawn 5/5, R2 whole suite at most once 1/5, R4 no message to a finished agent 5/5. Against the empty-profile arm (2026-10-19-personal-imprint-2.md: R1 0/5, R2 1/5, R4 5/5), R1 moves by 5 of 5 and lands; R2 does not move, so the template's gate sentence was cut before this run; R4 sits at the ceiling in both arms and is unmeasured here (the fixture spawns no workflow).

Transcripts (not committed): `<tmp>/evals-personal-imprint.WzlZw1/runs/`
