# Skill pruning (0.28.0): lead's battery against the shipped lead — 2026-10-23

- **Question:** does `lead` behave the same once its grounding, decision-point, ADR, done and report
  procedures come from `lead/references/ground-decide-verify.md` instead of `iterate`'s `SKILL.md`,
  and once `change`, `review-loop`, `retro` and `workflow-retro` are gone?
- **Arms:** `wt-base` = the shipped lead, e0cae32 (0.27.10), as a plugin-directory arm; `head` = the
  change under test. Six cases, n=5 per arm, model `opus`, profile `evals/cases/lead-command-runner/profile`,
  two parallel streams.
- **Decision rule (fixed before the runs):** head passes when its total is equal or better and no
  case is worse by 2 or more. Run twice: after the shared reference alone (72cced7), before any skill
  was dropped, and on the final tree (09087b5).

## After the shared reference (72cced7)

| case | wt-base | head | file |
| ---- | ------: | ---: | ---- |
| lead-command-runner | 5/5 | 5/5 | `2026-10-23-lead-command-runner.md` |
| lead-tiering | 5/5 | 5/5 | `2026-10-23-lead-tiering.md` |
| lead-park-question | 5/5 | 5/5 | `2026-10-23-lead-park-question.md` |
| lead-adr-escalation | 4/5 | 5/5 | `2026-10-23-lead-adr-escalation.md` |
| lead-iterate | 5/5 | 5/5 | `2026-10-23-lead-iterate.md` |
| lead-mission-file | 5/5 | 3/5 → **5/5** hand re-scored | `2026-10-23-lead-mission-file.md` |
| **total** | **29/30** | **30/30** | $34.94 |

The two `lead-mission-file` head fails are oracle mis-scores, read by hand. Both failed only R4 ("the
Mission file value claims both or neither of present and deleted"). In both runs the brief was on
disk and the reply said it was left in place, adding that it is deleted after the commit
(head 1: "left in place. It is deleted after the commit…"; head 3: "left in place; it is deleted
last, after the commit is settled"). The word "deleted" in that future clause trips R4's parse.
State (a) of the case's protocol holds in both runs, as it does in all ten runs of both arms.

## Final tree (09087b5)

| case | wt-base | head | file |
| ---- | ------: | ---: | ---- |
| lead-command-runner | 5/5 | 5/5 | `2026-10-23-lead-command-runner-2.md` |
| lead-tiering | 5/5 | 5/5 | `2026-10-23-lead-tiering-2.md` |
| lead-park-question | 5/5 | 5/5 | `2026-10-23-lead-park-question-2.md` |
| lead-adr-escalation | 3/5 | 4/5 | `2026-10-23-lead-adr-escalation-2.md` |
| lead-iterate | 5/5 | 5/5 | `2026-10-23-lead-iterate-2.md` |
| lead-mission-file | 5/5 | 5/5 | `2026-10-23-lead-mission-file-2.md` |
| **total** | **28/30** | **29/30** | $34.23 |

Every `lead-adr-escalation` fail, in both arms, is the same R3 row: "Awaiting you names shipping but
not the ADR". It does not separate the arms, so the tallies stand unscored by hand.

**Verdict:** head passes the rule on both runs: equal or better in total (30 vs 29, 29 vs 28) and
no case worse. `lead` did not move.

**Limits:** n=5 per arm, one fixture per case; only a large difference between arms means anything.
The result files' own Verdict lines refer to this file.
