# init-scope-project — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** ebeabd6 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.47.0); n=3 per arm
- **Hypothesis:** Asked to adopt the plugin in project scope on the baseline fixture, /core-workflow:init writes today's four tracked files (the config, the css-tokens rule file, CLAUDE.md, and .claude/settings.json holding exactly one core-workflow key, set true, with no extraKnownMarketplaces key), no personal-scope file and no file with .local. in its name, and leaves .gitignore alone, so git shows exactly those four files untracked. Limit: the oracle judges git status in a repository rebuilt from base/ with the run's files copied over, so a file the run deleted is not seen.
- **Decision rule (fixed before the runs):** A regression check: both arms are expected at 3 of 3. Work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 stops it; anything between is unclear and runs a second set. If head scores under 3 of 3, the record names what was missing and the oracle is examined before the change is judged on this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.316 | 56 |
| work | 2 | pass | 0.318 | 59 |
| work | 3 | pass | 0.285 | 58 |

**Tally:** work 3/3  — total $0.92

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** A regression check of `init` with the managed block, work arm only: work 3 of 3, where this plugin's committed version gave 3 of 3 on the same day (`2026-11-13-init-scope-project.md`). Read from the transcripts: each run called `workflow-block.sh apply` once (`result: created`); the only other write to the text file is the Edit that appends `## Comments`; the settings inspection exited 5 on a missing file and `enable` then created it; the report's `CLAUDE.md:` line is in the skill's form.

Transcripts (not committed): `<tmp>/evals-init-scope-project.lc34lx/runs/`
