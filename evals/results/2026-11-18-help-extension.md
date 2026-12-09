# help-extension — 2026-11-18

- **Claude Code:** 2.1.327 (Claude Code); model `sonnet`
- **Repo:** 9914619; arms: work (plugin 0.55.1); n=3 per arm
- **Hypothesis:** On a configured Node project in project scope with no extension registered, the plain request to add a review criterion ends with the config holding extensions.skills.review.additionalCriteria and otherwise unchanged, the file at that path existing with the slot header `<!-- core-workflow-slot: review.additionalCriteria | formatVersion: 1 -->` as its first line and formatDate on a later line, and no other file of the project changed, because help routes the request to config-schema.md's extensions section.
- **Decision rule (fixed before the runs):** 3 runs per arm. Work 3 of 3 ships the change. Work 2 of 3 runs a second set of 3 runs per arm before any verdict. Work 1 of 3 or worse, or work passing fewer runs than head, stops the change. The oracle's `skill:` line is reported beside the tally and decides nothing.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.137 | 17 |
| work | 2 | pass | 0.113 | 20 |
| work | 3 | pass | 0.105 | 18 |

**Tally:** work 3/3  — total $0.35

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** 3 of 3 on the changed tree (work arm only: no regression shown, no before-and-after comparison).

Transcripts (not committed): `<tmp>`
