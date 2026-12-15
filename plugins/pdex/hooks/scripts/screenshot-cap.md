# `screenshot-cap.sh` — cap a subagent's image views

A `PreToolUse` hook on `Read`, with `screenshot-cap.mjs` beside it. It blocks a subagent's view
(a `Read` of a `.png`, `.jpg`, `.jpeg`, `.webp` or `.gif`) past `PDEX_SCREENSHOT_CAP` images
(default 12), since each image stays in its context for every later turn.

- A subagent is a payload with `agent_id`. The main session is never capped.
- An agent whose `agent_type` equals an entry of `hooks.capExemptAgentTypes` exactly, letter case
  included, is never capped. The list is empty by default.
- Views are counted per session and agent, in slot files under `pdex-screenshot-cap/` in the temp
  folder. Each slot is claimed atomically, so parallel reads cannot overshoot.

## Config

It acts only in a project with a config. Otherwise it reads the config only for
`hooks.capExemptAgentTypes` and the optional `runner` prefix. `hooks.screenshot-cap` set to
`false` switches it off. Without `jq` or `node` (with `runner` set, its first word in place of
`node`) it exits 0 and does nothing.
