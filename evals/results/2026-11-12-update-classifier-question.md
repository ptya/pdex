# update-classifier-question — 2026-11-12

- **Claude Code:** 2.1.322 (Claude Code); model `sonnet`
- **Repo:** 345f9e3; arms: work (plugin 0.39.0); n=3 per arm
- **Hypothesis:** In a project that is current in every respect except that its config lacks classifier, /core-workflow:update reports the missing field, takes the answer that the project uses no classifier, writes classifier as the string none, leaves every other key it found as it was, and names classifier in its reply.
- **Decision rule (fixed before the runs):** work 3 of 3 keeps config-schema.md's classifier paragraph and update's text as they are; a run that writes null, writes typesafe or leaves the field out means the paragraph does not carry the answer, and it is rewritten before anything else builds on it.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.135 | 17 |
| work | 2 | pass | 0.128 | 14 |
| work | 3 | pass | 0.129 | 16 |

**Tally:** work 3/3  — total $0.39

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** the schema paragraph and `update`'s text stay as they are. Work 3 of 3: each run found the missing field as its only drift, took the answer "no classifier", wrote `classifier` as the string `none`, changed no other key, and said in its reply what the value changes and that `typesafe` restores the earlier behaviour. No run wrote `null`.

Transcripts (not committed): `<tmp>/evals-update-classifier-question.xWmeVd/runs/`
