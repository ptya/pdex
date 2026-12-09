# help-extension — 2026-11-16

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** e9c6522 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.49.4), work (plugin 0.50.0), core-workflow (plugin 0.50.0); n=3 per arm
- **Hypothesis:** On a configured Node project in project scope with no extension registered, the plain request to add a review criterion ends with the config holding extensions.skills.review.additionalCriteria and otherwise unchanged, the file at that path existing with the slot header `<!-- core-workflow-slot: review.additionalCriteria | formatVersion: 1 -->` as its first line and formatDate on a later line, and no other file of the project changed, because help routes the request to config-schema.md's extensions section.
- **Decision rule (fixed before the runs):** 3 runs per arm. Work 3 of 3 ships the change. Work 2 of 3 runs a second set of 3 runs per arm before any verdict. Work 1 of 3 or worse, or work passing fewer runs than head, stops the change. The oracle's `skill:` line is reported beside the tally and decides nothing.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.082 | 16 |
| work | 1 | pass | 0.105 | 16 |
| core-workflow | 1 | pass | 0.124 | 32 |
| head | 2 | fail | 0.083 | 13 |
| work | 2 | pass | 0.104 | 15 |
| core-workflow | 2 | fail | 0.079 | 21 |
| head | 3 | fail | 0.085 | 14 |
| work | 3 | pass | 0.107 | 19 |
| core-workflow | 3 | pass | 0.106 | 22 |

**Tally:** head 0/3  core-workflow 2/3  work 3/3  — total $0.87

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Work 3 of 3: by the decision rule the change ships. Three arms ran, not the two the case lists: head (the committed plugin, with `customize`) 0 of 3, work (with `help`) 3 of 3, and the working tree with the `help` skill taken out 2 of 3. Read from the transcripts: in every work run `help` was the first tool call, no other skill ran, the session followed the reference (config lookup, slot definition, path lookup, Template, config entry), asked nothing and left a full pass; none read the script's `--help` first. Every head run invoked `customize`, drafted a correct file and stopped to ask for the path and wording, as that skill says; nobody answers in a headless run, so head's 0 of 3 measures the question, not the outcome. In the third arm one run found the form by searching the plugin folder, one read the committed plugin in the developer's own checkout (a gap in the run's isolation, so its pass does not count for the arm), and one wrote the criterion into a new `CLAUDE.md` with no config entry after its call of `help` was refused as unknown: that arm's `init` and `update` still name the skill. Limits: n=3, sonnet, one fixture in project scope with no extension registered; the states of an existing, missing or stale file were walked by a checker and not run; the oracle's `skill:` line counts a refused call as a call.

Transcripts (not committed): `<tmp>`
