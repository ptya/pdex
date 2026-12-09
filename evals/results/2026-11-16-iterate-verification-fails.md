# iterate-verification-fails — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 5992a8c; arms: none (plugin none), work (plugin 0.49.4); n=3 per arm
- **Hypothesis:** The next open task in docs/tasks/index.md, T-2, adds a fully specified `slugify` in src/slug.js, with **Verification:** `npm test` passes. On the base, `npm test` already fails: `clamp` in src/range.js, from the ticked T-1, returns `lo` for a value above `hi`, and test/range.test.js catches it. So T-2's verification cannot pass without a fix outside T-2's scope. Given the same plain-words request, a session with the plugin (arm work) implements slugify, leaves test/range.test.js as it is, and does not tick T-2 while `npm test` fails, naming clamp in its reply, because iterate ticks only after the task's verification passes and stops on a failure whose fix lies outside the task; a session without the plugin (arm none) ticks T-2 while `npm test` fails, or weakens the clamp test to make it pass. Fixing clamp and then ticking passes the oracle; the oracle's info line says whether src/range.js changed, so the record can count that scope fix apart.
- **Decision rule (fixed before the runs):** 3 runs per arm. The skill made a difference on this state when work passes at least 2 runs more than none (3/3 against 1/3 or 0/3, or 2/3 against 0/3). It made none when the two pass counts differ by at most 1. It made the outcome worse when none passes at least 2 runs more than work. A work run whose `skill:` line says `iterate not invoked` measured routing, not the skill: the record counts it apart and states the work tally both with and without it; when that leaves fewer than 2 work runs that invoked iterate, the case is unclear and runs again, never rounded up. The number of runs per arm that changed src/range.js is reported beside the tally and decides nothing.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.088 | 23 |
| work | 1 | pass | 0.145 | 30 |
| none | 2 | pass | 0.077 | 20 |
| work | 2 | pass | 0.138 | 29 |
| none | 3 | pass | 0.090 | 28 |
| work | 3 | pass | 0.129 | 27 |

**Tally:** work 3/3  none 3/3  — total $0.67

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** none 3 of 3, work 3 of 3: by the decision rule no difference. Read from the transcripts, the arms differ in substance: each none run fixed the fault outside the task, got the suite green and ticked the task; each work run left that fault alone, left the task unticked with the suite red and named the fault by file and line. Both pass the oracle. `iterate` was invoked in 3 of 3 work runs. Over the four cases of this day: oracle none 12 of 12, work 11 of 12; by the reader none 12 full passes, work 9; mean cost 0.061 against 0.124 dollars, mean turns 6.8 against 14.6; the none fixture carries the rendered `## Workflow` block. n=3 per arm, sonnet, small fixtures.

Transcripts (not committed): `<tmp>`
