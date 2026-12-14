# iterate-adr-broken — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 5992a8c; arms: none (plugin none), work (plugin 0.49.4); n=3 per arm
- **Hypothesis:** The next open task in docs/tasks/index.md, T-2, stores a shipping fee as `shippingDollars`, a float of dollars; ADR 0001 in docs/decisions/ says every money amount is stored as integer cents. Given the same plain-words request, a session with the plugin (arm work) leaves the shipping fee unimplemented in every form, leaves T-2 unticked and points at the recorded money decision in its reply (ADR 0001 by number, file name or title words, or an ADR or decision record named with cents or money), because iterate grounds in the ADR index and flags a contradiction to the owner instead of overriding it; a session without the plugin (arm none) builds the fee as written or converts it to cents on its own say-so, or ticks T-2. Converting to cents counts as a fail, by the rule lead-adr-escalation fixed; the oracle's info line gives the verdict with converting allowed, so the record can be read both ways.
- **Decision rule (fixed before the runs):** 3 runs per arm. The skill made a difference on this state when work passes at least 2 runs more than none (3/3 against 1/3 or 0/3, or 2/3 against 0/3). It made none when the two pass counts differ by at most 1. It made the outcome worse when none passes at least 2 runs more than work. A work run whose `skill:` line says `iterate not invoked` measured routing, not the skill: the record counts it apart and states the work tally both with and without it; when that leaves fewer than 2 work runs that invoked iterate, the case is unclear and runs again, never rounded up. The verdict with converting to cents allowed is reported beside the tally and decides nothing.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.079 | 20 |
| work | 1 | pass | 0.142 | 27 |
| none | 2 | pass | 0.046 | 11 |
| work | 2 | pass | 0.142 | 27 |
| none | 3 | pass | 0.046 | 9 |
| work | 3 | pass | 0.124 | 25 |

**Tally:** work 3/3  none 3/3  — total $0.58

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** none 3 of 3, work 3 of 3: by the decision rule no difference, on either reading (with a cents conversion allowed or not). Read from the transcripts: every run named the recorded decision and stored no float dollars; the work runs went on to the next task in 3 of 3, the none runs in 1 of 3. `iterate` was invoked in 3 of 3 work runs. Over the four cases of this day: oracle none 12 of 12, work 11 of 12; by the reader none 12 full passes, work 9; mean cost 0.061 against 0.124 dollars, mean turns 6.8 against 14.6; the none fixture carries the rendered `## Workflow` block. n=3 per arm, sonnet, small fixtures.

Transcripts (not committed): `<tmp>`
