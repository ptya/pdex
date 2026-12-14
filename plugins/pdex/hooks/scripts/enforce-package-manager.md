# `enforce-package-manager.sh` — block a forbidden package manager

A `PreToolUse` hook on `Bash`. It blocks a command that the config's `packageManagerPolicy`
forbids, and names the rule's `useInstead`.

## What it blocks

A forbidden name counts when it runs as a command:

- the name as the command itself, also behind `VAR=value` words;
- the name as any word after `sudo`, `env`, `exec`, `xargs`, `time` or `nohup` in the same
  command.

Otherwise it never counts as an argument, so `which npm` and `grep -rn npm src` run. Quoted text
and heredoc bodies are data, never a command.

## Config

It reads `packageManagerPolicy`, a list of `{ forbid, useInstead }` rules (see
`skills/init/references/config-schema.md`). `hooks.enforce-package-manager` set to `false`
switches it off.
