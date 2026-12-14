# evals

Dev-only behavioral cases for the `pdex` plugin: a fixture project, headless `claude -p`
runs in arms (`head`, `work`, `none`, or a plugin directory), and an oracle that scores each run.
Nothing here ships to consumers.

```
evals/run.sh --help
evals/run.sh --selftest            # no API: every oracle tells its pass fixture from its fail fixture
evals/run.sh <case> --n 3          # needs the case committed; --draft to try an uncommitted one
evals/run.sh <case> --profile DIR  # DIR as the user-level config dir, its CLAUDE.md loaded
```

Every run needs a `claude setup-token` token, in `CLAUDE_CODE_OAUTH_TOKEN` or in the file
`EVALS_OAUTH_TOKEN_FILE` names (default `~/.claude/evals-oauth-token`), readable by its owner alone:
each session runs under a throwaway home of its own, which has no keychain login and nothing from
the real home. Its personal folder holds the `CLAUDE.md` that the arm's own `personal-setup` script
writes, no `CLAUDE.md` for arm `none` or a plugin tree without that script, or a copy of the
`--profile` folder.

A fixture file that must name the installed version, such as a config's `configVersion`, holds
`{{PLUGIN_VERSION}}`: each run gets its arm's own plugin version in its place, before the base
commit, and a selftest gets the working tree's.

When to run a case, what one contains, the rules it follows, which of the caller's variables a
session gets and where the token goes: CONTRIBUTING.md, "Run it before you believe it". Results live in `results/`, one file per run of a case, with the decision rule it was
judged by.

Each `case.json` names the skill it runs in `skill`, and every skill has a case. A commit that
changes a skill carries a record of its case's run, or an `eval: not run <reason>` message line;
`.claude/hooks/check-eval-record.sh` holds it.
