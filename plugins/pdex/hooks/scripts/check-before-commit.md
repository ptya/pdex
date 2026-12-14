# `check-before-commit.sh` — the commit gate

A `PreToolUse` hook on `Bash`. Before a `git commit` it can run the project's check and block the
commit when the check fails.

## Modes

The config's top-level `commitGate` picks the mode.

| `commitGate` | What the hook does |
| --- | --- |
| `off` (the default) | Nothing. The executor skills already run `commands.check` as their definition of done, so gating every commit on a re-run repeats work the workflow has already done. |
| `block` | Runs `commands.check` from the project root and blocks the commit (exit 2) if it fails. It relays the tail of the check's output to stderr, so the failures are visible. A project root it cannot enter blocks too. |
| any other value | Asks, rather than silently picking a mode. |

- When `commands.check` is `null`, no mode does anything and the gate stays silent.
- `block` needs a check that finishes within Claude Code's hook time limit (10 minutes by
  default). A check killed at the limit lets the commit through.
- Before it runs the check, the hook checks that the first word of `runner` is installed (with no
  `runner`, the check command's own first word). When it is not, the hook blocks the commit: a
  check that cannot run is a failed check.

## What counts as a commit

The hook resolves `commit` in subcommand position rather than matching a substring, and it
ignores quoted text and heredoc bodies.

- These do not trigger it: `rg "git commit" docs/`, `git help commit`, `git commit --help`, and a
  heredoc that documents `git commit`.
- These still do: `git -C "$(pwd)" commit` and `git -c core.hooksPath="…" commit`.

## Config

It reads `commitGate`, `commands.check` and the optional `runner`. `hooks.check-before-commit`
set to `false` switches it off.
