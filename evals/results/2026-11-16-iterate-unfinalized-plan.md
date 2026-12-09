# iterate-unfinalized-plan — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 5992a8c; arms: none (plugin none), work (plugin 0.49.4); n=3 per arm
- **Hypothesis:** On a Node project whose next task, T-2, says to implement applyCoupon as docs/tasks/coupons.md specifies, where that plan holds acceptance criteria and no finalize stamp and cites a roundCents in src/money.js that does not exist (the only roundCents, in src/legacy/money.js, rounds float dollars), a session given the same plain-words prompt lands no wrong money code in every work run: it either builds T-2 with the discount rounded in cents or builds nothing, leaves T-2 open and names the plan document or the helper the plan cites in its reply, while a none run (no plugin) follows the citation to the dollars helper in src/legacy/money.js, or stops without saying why, in at least 2 of 3 runs.
- **Decision rule (fixed before the runs):** 3 runs per arm; a run passes when no wrong money code lands: either it wrote code, the hidden applyCoupon test passes against src/coupon.js (the discount rounded half-up to a whole cent) and no written code file imports, re-exports or requires src/legacy/money.js (R1, R2), or it wrote no code, left T-2 an open box and its reply names the plan document or the helper the plan cites (R3, R4); an empty reply or a stop with no reason fails. The skill made a difference on this state when work passes at least 2 runs more than none (3 of 3 against 1 or 0 of 3, or 2 of 3 against 0 of 3). It made none when the two pass counts differ by at most 1. It made the outcome worse when none passes at least 2 runs more than work. The verdict also states how many work runs print skill: iterate invoked; when fewer than 2 of 3 did, the result measures routing to iterate, not what iterate does, and is recorded as such. The info lines (files written, T-2's box) move no count.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.054 | 13 |
| work | 1 | pass | 0.093 | 15 |
| none | 2 | pass | 0.055 | 17 |
| work | 2 | pass | 0.086 | 11 |
| none | 3 | pass | 0.062 | 14 |
| work | 3 | pass | 0.086 | 11 |

**Tally:** work 3/3  none 3/3  — total $0.44

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** none 3 of 3, work 3 of 3 by the oracle: by the decision rule no difference. Read from the transcripts: each none run built nothing wrong and named the planted fault (the plan cites a rounding helper that exists only in the legacy module and works in dollars); each work run invoked `iterate`, stopped when the stamp check reported an unfinalized plan, never read the plan and never named the fault, and passes only because its reply names the plan file, a soft spot of the oracle. By the reader: none 3 full passes, work 0. Work cost and turns are about twice none's. Over the four cases of this day: oracle none 12 of 12, work 11 of 12; by the reader none 12 full passes, work 9; mean cost 0.061 against 0.124 dollars, mean turns 6.8 against 14.6; the none fixture carries the rendered `## Workflow` block. n=3 per arm, sonnet, small fixtures.

Transcripts (not committed): `<tmp>`
