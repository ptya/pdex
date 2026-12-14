# `no-workflow-messages.sh` — no message to a workflow's agent

A `PreToolUse` hook on `SendMessage`, with `no-workflow-messages.mjs` beside it. It blocks a
`SendMessage` to an agent a workflow spawned, since the message resumes a copy next to the
workflow's own check and re-fix.

- An agent counts as workflow-spawned when `<session>/subagents/workflows/*/agent-<to>.jsonl`
  exists.
- The `to` forms `a123`, `a123 [434fb6]`, `agent-a123` and ` A123 ` all name the same agent.

## Config

It acts only in a project with a config. Otherwise it reads the config only for the optional
`runner` prefix. `hooks.no-workflow-messages` set to `false` switches it off. Without `jq` or
`node` (with `runner` set, its first word in place of `node`) it exits 0 and does nothing.
