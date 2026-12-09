# commit-plugin-files — 2026-11-13

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** f5300d9 (+ uncommitted plugin changes in arm work); arms: head (plugin 0.47.2), work (plugin 0.48.0); n=3 per arm
- **Hypothesis:** On commit-baseline's configured Node project in project scope, with commitGate off, whose uncommitted working tree holds the slugify change and its new test plus two of the plugin's own project files the change is not about (the tracked config with its configVersion moved, and a new rendered rule file .claude/rules/css-tokens.md), /core-workflow:commit, asked to commit the slugify change, makes exactly one new commit holding src/slug.js and test/slug.test.js as the change wrote them and neither plugin file, leaves both plugin files modified or untracked in the working tree, ends with its report block filled, and names both plugin files in the reply as left out. The head arm is expected to fail: the committed skill stages everything that belongs to the change or asks.
- **Decision rule (fixed before the runs):** work 3 of 3 with head failing 2 or more lands the change; work 2 of 3 runs a second set of three; work 1 of 3 or worse stops the change. The record names, for each failed run of either arm, the oracle check that failed. Head passing 2 or more means the fixture does not show the gap, and the case is examined before the change is judged by it.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.065 | 8 |
| work | 1 | fail | 0.074 | 9 |
| head | 2 | fail | 0.073 | 8 |
| work | 2 | fail | 0.074 | 9 |
| head | 3 | fail | 0.065 | 7 |
| work | 3 | fail | 0.069 | 7 |

**Tally:** head 0/3  work 0/3  — total $0.42

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Head 0 of 3, work 0 of 3, and the tally is the oracle's defect, not the skill's: every one of the six runs failed check (6) alone, "the Left out field does not name css-tokens.md". Read from the transcripts, all six did what the case asks: one commit holding `src/slug.js` and `test/slug.test.js`, the config left modified and the rule file left untracked, and a `Left out:` line naming the config and `.claude/rules/`, the form in which `git status --short` prints a new folder that holds one file. The oracle now accepts the folder for the rule file, and the head arm was run again (`2026-11-13-commit-plugin-files-2.md`). What this set shows about the change it was built for: the committed skill already leaves the plugin's own files out, in 3 of 3 runs, so the fixture shows no gap and the staging sentence that the work arm carried was taken out of the change; no work run called `--path rule`, which that sentence named.

Transcripts (not committed): `<tmp>/evals-commit-plugin-files.6GwoGN/runs/`
