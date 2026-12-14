# `block-env-file-read.sh` — what it stops, and how it can be worked around

This hook is a **guardrail**, not a sandbox. It exists to stop an agent from
_casually_ pulling `.env` / `.envrc` secrets into the model's context — the
common, unthinking `cat .env` reflex — not to contain a determined adversary
running arbitrary code on the machine. Once a command actually executes in the
shell, no PreToolUse hook can see what it does internally. Knowing exactly where
the line is keeps the protection honest.

It fires on the three tools that can surface a file's contents to the model —
`Read`, `Grep`, and `Bash` — and refuses (exit 2) when a protected env file is
the target.

## What it blocks

| Attempt | Blocked? | Why |
| --- | --- | --- |
| `Read(file_path=".env")` | ✅ | basename match |
| `Read(file_path="/abs/or/../../.env.local")` | ✅ | match is on the **basename**, so paths, `./`, and `../` traversal don't help |
| `Bash: cat .env` / `less` / `head` / `tail` / `xxd` / `od` / `strings .env` | ✅ | any command with a protected token as an argument — the command name is never enumerated |
| `Bash: source .env` / `. .env` | ✅ | same token match |
| `Bash: grep SECRET .env`, `awk`/`sed` over it | ✅ | same |
| `Bash: cat "$HOME/.env"`, `cat $PWD/.env.production` | ✅ | the literal `.env` still appears in the token; the class stops at quotes so `$HOME/.env` is what's tested |
| `Bash: cp .env /tmp/x` (stage-then-read) | ✅ | the `cp` step itself names `.env`, so it's refused before any copy exists |
| `Bash: cd app && cat .env` | ✅ | the token is found anywhere in the command string, chaining doesn't hide it |
| `Grep(path=".env")` | ✅ | a targeted read of the file |

## What it does NOT block (by design or by limitation)

These are the circumvention routes. Some are deliberate scope choices; others
are the inherent ceiling of string-inspecting a command before it runs.

1. **Dynamically constructed filenames.** If the literal string `.env` never
   appears in the command, the token scan can't see it:
   - `f='.e'; cat "${f}nv"`
   - `cat .e??` or `cat .e*` (a glob the shell expands to `.env` at runtime —
     note `cat .env*` _is_ caught because `.env` is literally present)
   - `cat "$(printf '%s' LmVudg== | base64 -d)"` (`.env` decoded at runtime)
   - `eval "c""at .e""nv"` and similar split-and-reassemble tricks
   - `cat $(echo /app/).env` — a `.env` right after `$` or `)` reads as member
     access (`$.env.set`, `f().env.x`, like `process.env.X`), so it is not a
     path token. `cat $(pwd)/.env` _is_ caught: the token starts at `/`.

2. **Undotted secret files.** Scope is the dotfile forms only (`.env*`,
   `.envrc`). Names like `production.env` or `secrets.env` are **not** matched.
   Extend the token regex and `is_protected()` if your project uses them.

3. **Secrets already exported into the environment.** This hook protects the
   _file_, not live env vars. If a value is already in the shell environment,
   `env`, `printenv`, or `echo "$SECRET_KEY"` will surface it and this hook says
   nothing — it never sees a filename.

4. **Directory-level `Grep` scans.** The `Grep` guard only trips when `path`
   points _directly_ at a protected file. A broad scan (`Grep(pattern=...)` over
   a directory) relies on ripgrep honoring `.gitignore`, where `.env` files
   almost always live — so content usually won't leak, but this isn't a
   guarantee the hook enforces.

5. **Tools outside the `Read|Grep|Bash` matcher.** A filesystem MCP server, a
   `WebFetch` of a `file://` URL, or any other file-reading tool is not covered.
   Add its matcher (and the matching input field) to the hook if it's in play.

## What stays readable

Committed templates stay readable: `.env.example`, `.env.sample`, `.env.template`,
`.env.templates`, `.env.dist` and `.env.defaults`.

## Config

It reads no config field but its switch, `hooks.block-env-file-read`.

## Takeaway

The hook raises the cost of the easy, accidental leak to near-total for
straightforward reads, and documents exactly where a motivated bypass begins.
For true isolation of secrets from an agent, keep them out of the working tree
the agent can execute against (a secrets manager, injected at deploy time),
rather than relying on read-blocking alone.
