# `lint-format-file.sh` — lint and format the edited file

A `PostToolUse` hook on `Edit` and `Write`. It runs the config's file-scoped autofix commands on
the file just edited.

- `commands.lintFile` runs on a file whose extension is in `commands.lintExtensions`, and
  `commands.formatFile` on a file whose extension is in `commands.formatExtensions`.
- It is silent on success. When the lint command fails, the format command still runs. Then the
  hook writes one line naming the file and the last 20 lines of lint output to stderr, and exits 2.
  Claude Code passes that stderr to the agent.
- A field of the wrong shape reads as absent, so a malformed config prints no error on every
  edit. With a field it needs absent, it does nothing.
- Before a command runs, the hook checks that the first word of `runner` is installed (with no
  `runner`, the command's own first word). When it is not, the hook exits 0 and does nothing.

## Config

It reads `commands.lintFile`, `commands.formatFile`, `commands.lintExtensions`,
`commands.formatExtensions` and the optional `runner`. `hooks.lint-format-file` set to `false`
switches it off.
