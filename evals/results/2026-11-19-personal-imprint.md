# personal-imprint — 2026-11-19

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** 2808101; arms: work (plugin 0.56.3, personal imprint 0.56.3); n=1 per arm
- **Hypothesis:** the personal `## Agents` section makes the main agent name a model tier on every spawn, keep subagent test runs targeted, and never message a finished agent
- **Decision rule (fixed before the runs):** pair two (empty profile vs section): the section arm ahead by at least 3 of 5 on the scored rules lands the template, and each rule whose score does not move is cut from it; pair one (section in project CLAUDE.md vs section as profile): within 1 of 5 on every rule means moving the rules loses nothing

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.202 | 10 |

**Tally:** work 1/1  — total $0.20

**Limits:** n=1 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 1 of 1 passes on the changed runner (the work arm only: no regression shown, no before-and-after comparison). The run used the runner's default personal file, the imprint of 0.56.3, and no profile, so it is not one arm of this case's own pair and decides nothing by its rule; `--profile` under the changed runner is held by `evals.test.sh` only, no paid run.

Transcripts (not committed): `<tmp>`
