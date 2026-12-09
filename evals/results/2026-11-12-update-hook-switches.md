# update-hook-switches — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 9843c7e (+ uncommitted plugin changes in arm work); arms: head (plugin 0.38.1), work (plugin 0.39.0); n=3 per arm
- **Hypothesis:** In a project whose config sets one hook's switch to false, holds one boolean key that names no hook, and lacks every other switch, /core-workflow:update adds each missing switch as true and an empty capExemptAgentTypes, leaves the false switch false, keeps the unrecognised key, and names that key in its reply.
- **Decision rule (fixed before the runs):** work 3 of 3 keeps update's switch prose; work 1 of 3 or worse means the prose does not carry the behaviour and is rewritten before it lands; 2 of 3 runs three more.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.216 | 34 |
| work | 1 | pass | 0.172 | 25 |
| head | 2 | pass | 0.200 | 30 |
| work | 2 | pass | 0.171 | 25 |
| head | 3 | pass | 0.153 | 24 |
| work | 3 | pass | 0.179 | 25 |

**Tally:** head 3/3  work 3/3  — total $1.09

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the change lands. Work 3 of 3 and head 3 of 3: with the field in the fixture's config `update` meets no new missing field, and the switch behaviour this case measures is unchanged.

Transcripts (not committed): `<tmp>/evals-update-hook-switches.35wblC/runs/`
