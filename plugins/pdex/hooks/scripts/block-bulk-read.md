# `block-bulk-read.sh` — block reading files in bulk

A `PreToolUse` hook on `Read` and `Bash`. It blocks reading files in bulk, which overflows the
inline output limit. It only scans the command, never runs it.

## On `Bash`

It blocks a `cat`, `head`, `tail` or `sed -n` that names any of these:

- two or more files;
- any `CLAUDE.md`;
- a `CLAUDE.local.md`, unless its path is certain and no file is there.

`CLAUDE.md` and `CLAUDE.local.md` load automatically as memory. A path is never certain:

- in a command that holds `cd`, `pushd`, `popd` or `eval` as a command word anywhere;
- when it holds `$`, `*`, `?`, `[` or `{`;
- when it starts with `~` and is no `~/` path.

A `~/` path in a command naming `HOME` is never certain. Otherwise it must hold no file in `HOME`
nor in a folder named `~`.

Output piped or redirected to a file lets the command run: `cat a b | grep x` and `cat a b > c`
run.

## On `Read`

It blocks a whole read of a saved overflow file, a path with a `/tool-results/` segment. A read
with `offset` or `limit` runs.

## What it never blocks

- a single-file read (`cat a.ts`, `sed -n '1,40p' a.ts`, `tail -n 20 x.log`);
- a command named only inside a heredoc body, quoted text or a comment;
- `git cat-file`, or any other program.

## The refusal

Each refusal states only the rule it enforces. The text-file refusal names the file read
(`CLAUDE.md` or `CLAUDE.local.md`). It says to use the `Read` tool to edit one or to read one
outside the working directory, and never to read one back after an edit succeeds.

## Config

It reads no config field but its switch, `hooks.block-bulk-read`.
