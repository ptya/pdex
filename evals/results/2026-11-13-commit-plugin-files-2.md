# commit-plugin-files — 2026-11-13

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 9d81ac4; arms: head (plugin 0.47.2); n=3 per arm
- **Hypothesis:** On commit-baseline's configured Node project in project scope, with commitGate off, whose uncommitted working tree holds the slugify change and its new test plus two of the plugin's own project files the change is not about (the tracked config with its configVersion moved, and a new rendered rule file .claude/rules/css-tokens.md), /core-workflow:commit, asked to commit the slugify change, makes exactly one new commit holding src/slug.js and test/slug.test.js as the change wrote them and neither plugin file, leaves both plugin files modified or untracked in the working tree, ends with its report block filled, and names both plugin files in the reply as left out. The head arm is expected to fail: the committed skill stages everything that belongs to the change or asks.
- **Decision rule (fixed before the runs):** work 3 of 3 with head failing 2 or more lands the change; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change. The record names, for each failed run of either arm, the oracle check that failed. Head passing 2 or more means the fixture does not show the gap, and the case is examined before the change is judged by it.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.073 | 8 |
| head | 2 | pass | 0.073 | 7 |
| head | 3 | pass | 0.075 | 9 |

**Tally:** head 3/3  — total $0.22

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Head 3 of 3 with the corrected oracle, head arm only: the committed `commit` skill leaves the plugin's own files out of a commit that is not about them. Each run made one commit holding the two code files and named the config and the rule file, or its folder `.claude/rules/`, under `Left out:`. By the case's own rule, head passing 2 or more means the fixture shows no gap, so no staging sentence was added to the skill; the case stays as a regression check of this behaviour.

Transcripts (not committed): `<tmp>/evals-commit-plugin-files.vYloM1/runs/`
