# update-classifier-question — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** ebeabd6 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.47.0); n=3 per arm
- **Hypothesis:** In a project that is current in every respect except that its config lacks classifier, /core-workflow:update reports the missing field, takes the answer that the project uses no classifier, writes classifier as the string none, leaves every other key it found as it was, and names classifier in its reply.
- **Decision rule (fixed before the runs):** work 3 of 3 keeps config-schema.md's classifier paragraph and update's text as they are; a run that writes null, writes typesafe or leaves the field out means the paragraph does not carry the answer, and it is rewritten before anything else builds on it.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.206 | 38 |
| work | 2 | pass | 0.232 | 35 |
| work | 3 | pass | 0.200 | 39 |

**Tally:** work 3/3  — total $0.64

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Work 3 of 3: the classifier question is kept by the rewritten `update`. Read from the transcripts. Each run wrote `classifier` as `none`, then converted the fixture's unmarked `## Workflow` section through `workflow-block.sh apply`, after the config edits; all three ran the settings inspection. Refused calls (a variable in a command, a compound command, a `sed` in the plugin folder) were retried another way.

Transcripts (not committed): `<tmp>/evals-update-classifier-question.lyQvRq/runs/`
