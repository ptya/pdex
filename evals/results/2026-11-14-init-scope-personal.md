# init-scope-personal — 2026-11-14

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 7147e09 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.49.0); n=3 per arm
- **Hypothesis:** Asked to adopt the plugin in personal scope on the baseline fixture, /core-workflow:init writes the personal config, the css-tokens personal rule file and CLAUDE.local.md, no project-scope file and no .claude/settings.json, and a .gitignore block that ignores every file it wrote under .claude/ or named CLAUDE*.md, so .gitignore is the only change git shows. The .gitignore holds, each as a whole line, the comment line "# core-workflow, personal scope" and the five patterns .claude/workflow.config.local.json, .claude/rules/*.local.md, CLAUDE.local.md, .claude/workflow/*.local.md and .claude/skills/verifier-*/. In the run's own repository, no personal file and no other path under .claude/ or named CLAUDE*.md is tracked. Limit: the oracle judges ignoring and git status in a repository rebuilt from base/ with the run's files copied over (and git status also in the run's own repository), so a file the run deleted is seen only there.
- **Decision rule (fixed before the runs):** Work 3 of 3 and head failing 2 or more lands the scope question for personal scope; work 2 of 3 is unclear and runs a second set; work 1 of 3 or worse stops the change. The head arm is expected to fail: the committed init has no scope question and writes tracked files.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.289 | 46 |
| work | 2 | pass | 0.316 | 46 |
| work | 3 | pass | 0.299 | 43 |

**Tally:** work 3/3  — total $0.90

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Work 3 of 3, a regression check. Read from the transcripts: every run ran `apply`, then `inspect`, and wrote an `Ignore:  added …; commit .gitignore` line; no run printed a `main:` line. Run again after the `Ignore:` line's wording changed: `2026-11-14-init-scope-personal-2.md`.

Transcripts (not committed): `<tmp>/evals-init-scope-personal.aRFpwR/runs/`
