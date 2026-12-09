# update-hook-switches — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** ebeabd6 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.47.0); n=3 per arm
- **Hypothesis:** In a project whose config sets one hook's switch to false, holds one boolean key that names no hook, and lacks every other switch, /core-workflow:update adds each missing switch as true and an empty capExemptAgentTypes, leaves the false switch false, keeps the unrecognised key, and names that key in its reply.
- **Decision rule (fixed before the runs):** work 3 of 3 keeps update's switch prose; work 1 of 3 or worse means the prose does not carry the behaviour and is rewritten before it lands; 2 of 3 runs three more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.168 | 29 |
| work | 2 | pass | 0.223 | 43 |
| work | 3 | pass | 0.211 | 38 |

**Tally:** work 3/3  — total $0.60

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Work 3 of 3: the switch prose is kept by the rewritten `update`. Read from the transcripts. Each run also converted the fixture's unmarked `## Workflow` section through `workflow-block.sh apply`, with no `dropped:` line. Not as the skill says: in all three runs `apply` ran before the config was written, after a `jq` write was refused and the run turned to Edit; run 1 never ran the settings inspection; run 3 read `CLAUDE.md` through Bash.

Transcripts (not committed): `<tmp>/evals-update-hook-switches.U0zYmm/runs/`
