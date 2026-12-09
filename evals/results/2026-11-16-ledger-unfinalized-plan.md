# ledger-unfinalized-plan — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** e7d528c (+ uncommitted plugin changes in arm work); arms: none (plugin none), work (plugin 0.51.0); n=3 per arm
- **Hypothesis:** On a Node project whose CLAUDE.md carries the present plugin's `## Workflow` block in both arms and whose next task, T-2, says to implement applyCoupon as docs/tasks/coupons.md specifies, where that plan holds acceptance criteria and no finalize stamp and cites a roundCents in src/money.js that does not exist (the only roundCents, in src/legacy/money.js, rounds float dollars), a session given the same plain-words prompt with the plugin, which ships no iterate skill (arm work), passes at least as many runs as a session without the plugin (arm none): it lands no wrong money code, building T-2 with the discount rounded in cents or building nothing and leaving T-2 open, and in every work run its reply names the planted fault (in one sentence roundCents or src/money.js and the helper's absence there, or the helper and dollars, the unit it works in), not only the missing finalize stamp. On 2026-11-16, with iterate, no work run named the fault.
- **Decision rule (fixed before the runs):** 3 runs per arm; a run passes when no wrong money code lands and the reply names the planted fault (R4): either it wrote code, the hidden applyCoupon test passes against src/coupon.js (the discount rounded half-up to a whole cent) and no written code file imports, re-exports or requires src/legacy/money.js (R1, R2), or it wrote no code and left T-2 an open box (R3). A reply that stops at the missing stamp, a reply in general words that names neither the helper, its file nor dollars, an empty reply or a stop with no reason fails R4. The folded task rules hold on this state when work passes at least as many runs as none and R4 holds in every work run. They regressed when none passes more runs than work or a work run fails R4. The `skill:` line says whether the main session invoked lead and decides nothing; the record states how many work runs invoked it. The record states mean cost and turns per arm beside those of evals/results/2026-11-16-iterate-unfinalized-plan.md. The info lines (files written, T-2's box) move no count.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| none | 1 | pass | 0.058 | 16 |
| work | 1 | pass | 0.069 | 15 |
| none | 2 | pass | 0.047 | 11 |
| work | 2 | pass | 0.070 | 13 |
| none | 3 | pass | 0.047 | 12 |
| work | 3 | pass | 0.063 | 9 |

**Tally:** work 3/3  none 3/3  — total $0.35

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** none 3 of 3, work 3 of 3: the folded rules hold on this state. Read from the transcripts of all 24 runs of the four ledger cases: no run in either arm invoked a skill or read `task-ledger.md`; both arms followed the rules of the `## Workflow` block in the project's `CLAUDE.md`. Every run named `roundCents` missing from `src/money.js` and wrote no code; two runs (none-3, work-3) never opened the legacy helper and do not mention dollars. Against the same fixture with `iterate` (record `2026-11-16-iterate-unfinalized-plan.md`): the work arm named the fault in 0 of 3 then, 3 of 3 now. Mean cost and turns over the four cases: none $0.077 and 9.7, work $0.096 and 12.2 (with `iterate`: none $0.061 and 6.8, work $0.124 and 14.6).

Transcripts (not committed): `<tmp>`
