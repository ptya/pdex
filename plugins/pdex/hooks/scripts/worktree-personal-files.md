# `worktree-personal-files.sh` — copy personal files into a worktree

A `SessionStart` and `SubagentStart` hook. In a linked git worktree of a repository adopted in
personal scope, it copies the personal files from the main checkout into the worktree, since a new
worktree holds only tracked files.

## Which files

The files are those of every line of `skills/init/scripts/scope-files.tsv` (or of the file
`PDEX_SCOPE_FILES` names) whose fourth field is `copy`:

- the personal path, with `<name>` as any name;
- for a path ending in `/`, every regular file below that folder.

A file git does not ignore in the main checkout, a tracked one included, is never copied. Neither
is a symbolic link.

## How it copies

- When any file is missing in the worktree or differs, every one is copied, through a temp file
  and a rename, keeping its mode and modification time. Otherwise nothing is written.
- A file that exists only in the worktree stays.
- The main checkout's version wins. An edit made to a copy inside a worktree lasts until the next
  session start or subagent start there.

## What it prints

- One stderr line per worktree file it replaced.
- One notice when a copy is not ignored in the worktree, because the branch has no committed
  `.gitignore` with the personal ignore block.
- On `SessionStart`, when it copied an instruction file (the kinds `text` and `rule`), one JSON
  object whose `additionalContext` holds each such file's path and content. The session loaded
  its instructions before the file was there.

## Config

It acts only when the config lookup for the payload's `cwd` reports personal scope and a `main:`
folder. `hooks.worktree-personal-files` set to `false` switches it off. It always exits 0. Without
`jq` or `git` it does nothing.
