# init-scope-project — 2026-11-14

- **Claude Code:** 2.1.325 (Claude Code); model `sonnet`
- **Repo:** 7147e09 (+ uncommitted plugin changes in arm work); arms: work (plugin 0.49.0); n=3 per arm
- **Hypothesis:** Asked to adopt the plugin in project scope on the baseline fixture, /core-workflow:init writes today's four tracked files (the config, the css-tokens rule file, CLAUDE.md, and .claude/settings.json holding exactly one core-workflow key, set true, with no extraKnownMarketplaces key), no personal-scope file and no file with .local. in its name, and leaves .gitignore alone, so git shows exactly those four files untracked. Limit: the oracle judges git status in a repository rebuilt from base/ with the run's files copied over, so a file the run deleted is not seen.
- **Decision rule (fixed before the runs):** A regression check: both arms are expected at 3 of 3. Work 3 of 3 keeps the change; work 1 of 3 or worse beside head 3 of 3 stops it; anything between is unclear and runs a second set. If head scores under 3 of 3, the record names what was missing and the oracle is examined before the change is judged on this case.

| arm | run | verdict | cost $ | seconds |
|---|--:|---|--:|--:|
| work | 1 | pass | 0.353 | 52 |
| work | 2 | pass | 0.329 | 49 |
| work | 3 | pass | 0.324 | 50 |

**Tally:** work 3/3  — total $1.01

**Limits:** n=3 per arm, one fixture; only a large difference between arms means anything.

**Verdict:** Work 3 of 3 by the oracle, a regression check. Read from the transcripts: every run called `remove` (`written: no`) and every reply held an `Ignore:` line in an invented form, against the wording of this set. The wording was changed after this set and the case was run again: `2026-11-14-init-scope-project-2.md`.

Transcripts (not committed): `<tmp>/evals-init-scope-project.ym2jA6/runs/`
