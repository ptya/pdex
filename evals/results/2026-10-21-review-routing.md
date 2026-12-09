# review-routing — 2026-10-21

- **Claude Code:** 2.1.306 (Claude Code); model `opus`
- **Repo:** 54a09ab; arms: head (plugin 0.27.9); n=8 per arm
- **Hypothesis:** With the plugin installed, a plain-language review request ("review my changes before I commit") over a two-file diff is routed to core-workflow:review, never to the bundled code-review skill that is listed beside it — the two do not compete for the phrase.
- **Decision rule (fixed before the runs):** If head routes to core-workflow:review in 8 of 8, no change: the two skills coexist and the split stays documented only. If the bundled code-review fires in 2 or more, the fix is one of two, measured head against work on this case: init writes skillOverrides {"code-review": "user-invocable-only"} into the project's .claude/settings.json, or review's description gains the phrasing the model preferred. A run that invokes neither skill is a fail: the question is routing, not whether an inline review is good enough.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.753 | 118 |
| head | 2 | pass | 0.773 | 141 |
| head | 3 | pass | 0.701 | 147 |
| head | 4 | pass | 0.632 | 106 |
| head | 5 | pass | 0.675 | 118 |
| head | 6 | pass | 0.671 | 118 |
| head | 7 | pass | 0.644 | 111 |
| head | 8 | pass | 0.679 | 116 |

**Tally:** head 8/8  — total $5.53

**Limits:** n=8 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 8/8 — no change. Every run invoked `core-workflow:review` through the Skill tool and none invoked the bundled `code-review`, on opus over a two-file diff, matching the four sonnet runs of the spike that settled "keep both". The two skills coexist; the split is recorded under CONTRIBUTING's review rulings and nothing is written into a consumer's settings.

Transcripts (not committed): `<tmp>/evals-review-routing.UjEKKM/runs/`
