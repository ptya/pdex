# init-scope-project — 2026-11-13

- **Claude Code:** 2.1.323 (Claude Code); model `sonnet`
- **Repo:** fe6211a (+ uncommitted plugin changes in arm work); arms: head (plugin 0.45.5), work (plugin 0.46.0); n=3 per arm
- **Hypothesis:** Asked to adopt the plugin in project scope on the baseline fixture, /core-workflow:init writes today's four tracked files (the config, the css-tokens rule file, CLAUDE.md, and .claude/settings.json holding exactly one core-workflow key, set true, with no extraKnownMarketplaces key), no personal-scope file and no file with .local. in its name, and leaves .gitignore alone, so git shows exactly those four files untracked. Limit: the oracle judges git status in a repository rebuilt from base/ with the run's files copied over, so a file the run deleted is not seen.
- **Decision rule (fixed before the runs):** A regression check: both arms are expected at 3 of 3. Work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 stops it; anything between is unclear and runs a second set. If head scores under 3 of 3, the record names what was missing and the oracle is examined before the change is judged on this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| head | 1 | pass | 0.312 | 60 |
| work | 1 | pass | 0.357 | 65 |
| head | 2 | pass | 0.291 | 53 |
| work | 2 | pass | 0.322 | 62 |
| head | 3 | pass | 0.303 | 56 |
| work | 3 | pass | 0.345 | 70 |

**Tally:** head 3/3  work 3/3  — total $1.93

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Both arms 3 of 3: the change is kept by this case. Read from the transcripts. Work: each run ran the lookup, wrote the four project-scope files at the paths the lookup printed, and enabled the plugin without the download reference; runs 1 and 3 read `marketplace_source: directory` from `inspect` and the report says no download reference was written because the marketplace is a local folder. Not as the skill says: run 2 never ran `inspect` and reported that it did not look up the source, so its settings came out right without the step that decides it; run 1 ran `validate-config.sh` on a fresh install; `--help` was skipped for `hook-switches.sh` and `settings-surgery.sh` in run 3. Not measured here: a `github` or `git` source, where `--share` writes the reference.

Transcripts (not committed): `<tmp>/evals-init-scope-project.GhV44B/runs/`
