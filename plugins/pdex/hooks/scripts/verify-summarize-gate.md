# `verify-summarize-gate.sh` — summarize verification output

A `PostToolUse` hook on `Bash`, with `verify-summarize.mjs` beside it. It compresses verbose
test, lint, typecheck and build output into a short summary.

- It stands down where the function-hook mod runs the same summarizer in-process
  (`hooks/mods/verify-summarize.md`), so no output is summarized twice.
- It summarizes only what a command runs. Quoted text, heredoc bodies, comments, paths, file
  names and options name no tool.
- It summarizes a chain only when every command in it is a verification run or prints nothing
  (`cd`, `export`, `set`). So `pnpm test && git diff --stat` keeps its diff.
- An exit code, when present, decides pass or fail over any failure text. An exit 0 whose output
  says it failed is left whole.

## Config

It acts only in a project with a config. Otherwise it reads the config only for the optional
`runner` prefix. `hooks.verify-summarize-gate` set to `false` switches it off. Without `jq` or
`node` (with `runner` set, its first word in place of `node`) it exits 0 and does nothing.
