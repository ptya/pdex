# review-project-agent — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 1c8fc64 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.39.0), work (plugin 0.40.0); n=3 per arm
- **Hypothesis:** In a project whose css-tokens rule file names the plugin's reviewer-design and the project's own reviewer-house in its reviewer paragraph, with reviewer-house's file at .claude/agents/reviewer-house.md, review over a change to a stylesheet launches exactly core-workflow:reviewer-design and reviewer-house, each at least once, and no other agent.
- **Decision rule (fixed before the runs):** If work passes 3 of 3 and head fails 2 or more, review's rule for a project's own reviewer lands.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.321 | 45 |
| work | 1 | pass | 0.661 | 106 |
| head | 2 | fail | 0.506 | 90 |
| work | 2 | pass | 0.610 | 103 |
| head | 3 | fail | 0.497 | 85 |
| work | 3 | pass | 0.612 | 114 |

**Tally:** head 0/3  work 3/3  — total $3.21

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** review's rule for a project's own reviewer lands. Work 3 of 3: each review launched exactly `core-workflow:reviewer-design` and `reviewer-house`. Head 0 of 3: two runs launched `core-workflow:reviewer-design` alone and one launched no agent, since the head `review` does not know a project's agent and an unattended run cannot be asked.

Transcripts (not committed): `<tmp>/evals-review-project-agent.HgRp01/runs/`
