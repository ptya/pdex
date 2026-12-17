# Changelog

Notes on versions of the `pdex` plugin, newest first.

## Unreleased

- The validators' `--help` lists `TYPESAFE_BASE_URL`, which sends the typesafe adapter's requests
  to another address.
- `lint-format-file` reports the lint errors left after an edit on stderr with exit 2, so they
  reach the agent.
- Personal scope's ignore block in `.gitignore` holds three lines, one of them covering every
  `.local.` file under `.claude/`, so a new personal file kind leaves it as it is; `update`
  rewrites an older block to them.
- Breaking config change: the commit gate is gone. `init` no longer asks for `commitGate`, the
  `check-before-commit` hook is removed, and `commit` no longer runs the check or reports a
  Verification line. A config's `commitGate` and `hooks.check-before-commit` keys are no longer
  read and can be deleted.
- `init` and `update` read a missing `.claude/settings.json` as no plugin entry yet and go on,
  never as an error to fix.
- `init` asks how task files are kept before it asks their names, and asks only the names that
  shape keeps.

## 1.0.0

First public release.

- Skills: `init` and `update` set a project up from a short interview and keep it current;
  `plan`, `finalize-plan` and `lead` scope work and carry it out with delegated agents; `review`,
  `debug` and `commit` cover the change itself; `handoff`, `help`, `personal-setup`, `verify-kit`
  and `comment-audit`, plus the `fix-comments` command.
- One config per project, `.claude/workflow.config.json` (`.claude/workflow.config.local.json`
  when set up for you alone), read by the skills and hooks that act on a project.
- Stack packs rendered into the project's `.claude/rules/`: auth, css-tokens, django, drizzle,
  e2e, paraglide, react, svelte5, sveltekit-api and zero, each with a reviewer agent `review`
  fans out to.
- Hooks that guard bulk reads, `.env` reads, truncated verification output, unchecked commits,
  the package manager, comment style, turn and screenshot budgets, and personal files in
  worktrees.
- Validators that judge a plan's citations, task specs, decisions and gaps, a review's findings,
  and a change's comments, through a classifier or a subagent of your own session.
