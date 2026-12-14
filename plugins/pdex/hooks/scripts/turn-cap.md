# `turn-cap.sh` — cap a subagent's tool calls

A `PreToolUse` hook on every tool, with `turn-cap.mjs` beside it. It blocks a subagent's tool
calls past `PDEX_TURN_CAP` (default 60), since a subagent's context grows with every turn.

- The variable counts only as a positive whole number. Any other set value prints one stderr line,
  and the cap is 60.
- Every call before the cap counts. The hand-back call (`SubagentHandback`) always runs and never
  counts: before the cap, at it and after it.

## Past the cap

- `Edit`, `Write` and `MultiEdit` still run for 5 more calls. Every other tool, and every tool once
  those 5 are used, is blocked. A blocked call spends none of the 5.
- The refusal is one stderr line. It says the cap is reached, to hand back now with what is done
  and what is left, that the hand-back still runs, how many `Edit` or `Write` calls are left, and
  the switch.

## The warning

The call that takes the cap minus 10 (the 51st at the default; none for a cap of 10 or less) runs
and prints one JSON object on stdout. Its `additionalContext` says how many calls are left, to
finish the current step, and that the report still goes through at the cap. No other call prints
on stdout.

## Who is counted

- A subagent is a payload with `agent_id`, workflow-spawned agents included.
- The main session is never capped. A main-session payload that does not mention `agent_id` never
  starts Node.
- An agent whose `agent_type` equals an entry of `hooks.capExemptAgentTypes` exactly, letter case
  included, is not counted. The list is empty by default.
- Calls are counted per session and agent, in slot files under `pdex-turn-cap/` in the temp
  folder. Each slot is claimed atomically, so parallel calls cannot overshoot.

## Config

It acts only in a project with a config. Otherwise it reads the config only for
`hooks.capExemptAgentTypes` and the optional `runner` prefix. `hooks.turn-cap` set to `false`
switches it off. Without `jq` or `node` (with `runner` set, its first word in place of `node`) it
exits 0 and does nothing.
