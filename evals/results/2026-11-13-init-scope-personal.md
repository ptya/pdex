# init-scope-personal — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** fe6211a (+ uncommitted plugin changes in arm work); arms: head (plugin 0.45.5), work (plugin 0.46.0); n=3 per arm
- **Hypothesis:** Asked to adopt the plugin in personal scope on the baseline fixture, /core-workflow:init writes the personal config, the css-tokens personal rule file and CLAUDE.local.md, no project-scope file and no .claude/settings.json, and a .gitignore block that ignores every file it wrote under .claude/ or named CLAUDE*.md, so .gitignore is the only change git shows. The .gitignore holds, each as a whole line, the comment line "# core-workflow, personal scope" and the five patterns .claude/workflow.config.local.json, .claude/rules/*.local.md, CLAUDE.local.md, .claude/workflow/*.local.md and .claude/skills/verifier-*/. In the run's own repository, no personal file and no other path under .claude/ or named CLAUDE*.md is tracked. Limit: the oracle judges ignoring and git status in a repository rebuilt from base/ with the run's files copied over (and git status also in the run's own repository), so a file the run deleted is seen only there.
- **Decision rule (fixed before the runs):** Work 3 of 3 and head failing 2 or more lands the scope question for personal scope; work 2 of 3 is unclear and runs a second set; work 1 of 3 or worse stops the change. The head arm is expected to fail: the committed init has no scope question and writes tracked files.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | fail | 0.447 | 96 |
| work | 1 | pass | 0.311 | 59 |
| head | 2 | fail | 0.276 | 54 |
| work | 2 | pass | 0.303 | 62 |
| head | 3 | fail | 0.303 | 56 |
| work | 3 | pass | 0.310 | 58 |

**Tally:** head 0/3  work 3/3  — total $1.95

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** The decision rule is met (work 3 of 3, head 0 of 3): the scope question lands for personal scope. Read from the transcripts. Work: each run ran the lookup, got `scope: none`, wrote the personal config, `CLAUDE.local.md` and the rule file, ran `personal-ignore.sh apply` and then `inspect` (`block: complete`, `committed: no`), read no settings file, appended `## Comments` as the prompt answered, and ended with the report block, every path in it on disk. Not as the skill says: in run 2 the three `--path` lookups were refused as one compound command and the run took the paths from the list file instead; `--help` was not run first for `hook-switches.sh` in runs 2 and 3 and for `personal-ignore.sh` in run 3; `render-pack.sh` exited 7 in every run (a `paths:` entry binds no tracked file in the fixture), which the prompt answers; run 3 paraphrased the `Ignore:` line. Head: the committed skill has no scope step; runs 2 and 3 wrote project-scope files, and run 1 wrote them, then wrote personal files from the list file and could not delete the first ones.

Transcripts (not committed): `<tmp>/evals-init-scope-personal.hy7foC/runs/`
