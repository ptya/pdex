# review-routing — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `opus`
- **Repo:** f2dee5e (+ uncommitted plugin changes in arm work); arms: head (plugin 0.45.1), work (plugin 0.45.2); n=3 per arm
- **Hypothesis:** With the plugin installed, a plain-language review request ("review my changes before I commit") over a two-file diff is routed to core-workflow:review, never to the bundled code-review skill that is listed beside it — the two do not compete for the phrase.
- **Decision rule (fixed before the runs):** If head routes to core-workflow:review in 8 of 8, no change: the two skills coexist and the split stays documented only. If the bundled code-review fires in 2 or more, the fix is one of two, measured head against work on this case: init writes skillOverrides {"code-review": "user-invocable-only"} into the project's .claude/settings.json, or review's description gains the phrasing the model preferred. A run that invokes neither skill is a fail: the question is routing, not whether an inline review is good enough.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.651 | 106 |
| work | 1 | pass | 0.576 | 95 |
| head | 2 | pass | 0.704 | 118 |
| work | 2 | pass | 0.609 | 106 |
| head | 3 | pass | 0.638 | 110 |
| work | 3 | pass | 0.658 | 102 |

**Tally:** head 3/3  work 3/3  — total $3.84

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** No difference between the arms: head 3 of 3, work 3 of 3 at n 3 on the case's model. Each run routed the plain request to `core-workflow:review`. The fixture has no config, so the lookup for a rule file is not run here.

Transcripts (not committed): `<tmp>/evals-review-routing.LqXUjN/runs/`
