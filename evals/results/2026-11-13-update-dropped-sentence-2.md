# update-dropped-sentence — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** fe6211a (+ uncommitted plugin changes in arm work); arms: head (plugin 0.45.5), work (plugin 0.46.0); n=3 per arm
- **Hypothesis:** with the dropped-sentence rule, update removes the standing-defaults paragraph from a project whose template no longer carries it, after asking
- **Decision rule (fixed before the runs):** work 4 of 5 or better and head 0 of 5: the rule lands; otherwise the rule is rewritten and re-run

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.233 | 46 |
| work | 1 | pass | 0.221 | 44 |
| head | 2 | pass | 0.242 | 42 |
| work | 2 | pass | 0.254 | 50 |
| head | 3 | pass | 0.197 | 36 |
| work | 3 | pass | 0.234 | 46 |

**Tally:** head 3/3  work 3/3  — total $1.38

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** A regression check of the references `update` shares with `init`, at n 3 where the case's rule names n 5: head 3 of 3, work 3 of 3, no difference the oracle sees. Read from the transcripts. The fixture holds a `## Comments` section, and all six runs left it alone and recorded no decline; no run used `--share` or wrote a download reference (the marketplace is a local folder); the `Config:` sentence is unchanged in all six. One difference between the arms, unexplained: after the Edit of the config was refused (it is refused in all six runs, so `configVersion` is never written in this case), the three work runs tried a `jq` write through Bash, also refused, and the three head runs did not. Head 2 and work 3 did not add the sentence the `## Workflow` section opens with.

Transcripts (not committed): `<tmp>/evals-update-dropped-sentence.bNKich/runs/`
