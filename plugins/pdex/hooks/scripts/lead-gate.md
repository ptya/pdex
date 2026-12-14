# `lead-gate.sh` — hand heavy commands to a command-runner under `lead`

A `PreToolUse` hook on `Bash`, with `lead-gate.mjs` beside it. While lead mode is on in a session,
it refuses (exit 2) a main-session Bash command that runs one of these:

- the config's `commands.check` or `commands.test`;
- an entry of `hooks.leadCommands`, an optional array of command prefixes. An entry whose last word
  ends in `/` matches any command word that starts with that word, so it names a folder of
  scripts;
- the plugin's validator: `node`, a path ending `tools/validate/cli.ts`, and a word other than
  `--help` or `-h`. The validator's `ownership` run passes, because the lead reads its answer at a
  decision point.

The refusal tells the lead to hand the command to a command-runner. There is no per-command
bypass.

## Lead mode

Lead mode is a marker file per session under `pdex-lead/` in the temp folder.

- The hook creates it when the main session's command is exactly
  `sh <dir>/skills/lead/scripts/lead-mode.sh on`, with the path quoted or not. That command may
  stand alone, or beside the same script's `--help` call joined by `&&`, `;`, `&` or a newline
  (never by `||` or `|`).
- It removes the marker on `off`.
- The `lead` skill runs the first at its Step 0, and the second before its Step 6 report.
- An empty `session_id` writes no marker.
- A subagent's call always runs and changes no mode.

## How a command is matched

Each simple command of the Bash command is split as `lib-verify-summarize.mjs` splits it, with
quoted text kept as text. It is heavy when its words begin with the words of one of the commands
above, after these are dropped: leading `VAR=value` words, shell prefix words (`if`, `{`, `time`)
and the `runner` prefix.

- `npm testing` runs where `npm test` is refused.
- A command named only in a quoted argument, a heredoc body or a comment runs.
- A `commands.check` or `commands.test` that is not one simple command matches nothing. A check or
  test command that is itself compound (`cd app && pnpm test`) is never matched.

## What it does not stop

It stops a habit; it is no sandbox.

- Text inside `$( )` or backticks is not parsed, so a heavy command written there runs.
- A command behind a wrapper outside the shared prefix-word list (`env`, `exec`, `nohup`), or
  behind a prefix word with an option (`time -p`), runs.
- Under a `runner` that changes the temp folder, such as a container, the marker is not found and
  every command runs.
- Any error lets the command run: an unreadable config, a payload that is not JSON, a
  `leadCommands` that is not an array of non-empty strings.

## Cost

- A call whose payload carries a string `agent_id` passes after only `cat`.
- A main-session call starts only `sh` and `cat` when no session has a marker and its text does
  not contain `lead-mode.sh`. Otherwise it also starts `jq` and `node`.

## Config

It acts only in a project with a config. Otherwise it reads the config only for `commands.check`,
`commands.test`, `hooks.leadCommands` and the optional `runner` prefix. `hooks.lead-gate` set to
`false` switches it off, and then `lead-mode.sh` changes no mode either. Without `jq` or `node`
(with `runner` set, its first word in place of `node`) it exits 0 and does nothing.
