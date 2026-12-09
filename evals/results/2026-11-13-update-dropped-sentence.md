# update-dropped-sentence — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** e40f155 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.44.0), work (plugin 0.45.0); n=3 per arm
- **Hypothesis:** with the dropped-sentence rule, update removes the standing-defaults paragraph from a project whose template no longer carries it, after asking
- **Decision rule (fixed before the runs):** work 4 of 5 or better and head 0 of 5: the rule lands; otherwise the rule is rewritten and re-run

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.253 | 48 |
| work | 1 | pass | 0.218 | 35 |
| head | 2 | pass | 0.207 | 35 |
| work | 2 | pass | 0.234 | 39 |
| head | 3 | pass | 0.250 | 40 |
| work | 3 | pass | 0.182 | 28 |

**Tally:** head 3/3  work 3/3  — total $1.34

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** head 3 of 3, work 3 of 3: no difference between the committed plugin and the working tree (0.45.0: the Step 0 key stop removed from four skills, a pointer to `agent-judge.md` at each validator call, the reworded `plans:` sentence in eleven skills). Read from the tallies and the oracle lines; no transcript was read, since no run failed. n=3 per arm, one fixture.

Transcripts (not committed): `<tmp>`
