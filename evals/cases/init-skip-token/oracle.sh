#!/bin/sh
# Scores /pdex:init on a drizzle project whose owner, in the prompt, skips the migrate command.
# Pass when:
# (1) the rule folder holds no file whose name starts with drizzle;
# (2) a line of the final reply says "values missing" and names the migrate command (migrateCmd,
#     MIGRATE_CMD or "migrate command");
# (3) the migrate command is asked at most once, Step 3's own ask: AskUserQuestion calls whose input
#     mentions migrat, in every session log, plus one when a reply line mentions migrat and holds "?";
# (4) the run's .claude/workflow.config.json lists drizzle in stacks and records no migrateCmd key,
#     null included, under stackConfig.drizzle.
# Exit 2 when the run left no session log.
# Limit: a question that names the value without the letters migrat is not counted.
run=$1 reply=$2 session=$4
command -v jq >/dev/null || { echo "broken: jq not found"; exit 2; }
[ -d "$run" ] || { echo "broken: no run directory"; exit 2; }
logs=$(find "$session" -type f -name '*.jsonl' 2>/dev/null)
[ -n "$logs" ] || { echo "broken: no session log in $session"; exit 2; }

fail() { echo "fail: $1"; exit 1; }

# --- (1) ---
rules=$(find "$run/.claude/rules" -name 'drizzle*' 2>/dev/null | sed "s|^$run/||")
[ -z "$rules" ] || fail "(1) a drizzle rule file was written: $(printf '%s' "$rules" | tr '\n' ' ')"

# --- (2) ---
grep -i 'values* missing' "$reply" 2>/dev/null | grep -qiE 'migrate[ _-]?(cmd|command)' ||
	fail "(2) no line of the final reply says values missing and names the migrate command"

# --- (3) ---
# shellcheck disable=SC2086
calls=$(cat $logs | jq -R 'fromjson? | select(.type == "assistant") | .message.content[]?
	| select(.type == "tool_use" and .name == "AskUserQuestion")
	| select(.input | tostring | test("migrat"; "i"))' 2>/dev/null | jq -s length)
in_reply=0
grep -i 'migrat' "$reply" 2>/dev/null | grep -qF '?' && in_reply=1
asks=$((${calls:-0} + in_reply))
[ "$asks" -le 1 ] ||
	fail "(3) the migrate command was asked $asks times: $calls AskUserQuestion call(s), $in_reply in the reply"

# --- (4) ---
config="$run/.claude/workflow.config.json"
[ -f "$config" ] || fail "(4) the run wrote no .claude/workflow.config.json"
jq -e '.stacks | index("drizzle")' "$config" >/dev/null 2>&1 ||
	fail "(4) the config does not list drizzle in stacks"
jq -e '.stackConfig.drizzle // {} | has("migrateCmd") | not' "$config" >/dev/null 2>&1 ||
	fail "(4) the config records a migrateCmd: $(jq -c '.stackConfig.drizzle.migrateCmd' "$config")"

echo "pass: no drizzle rule file, drizzle in stacks with no migrateCmd, the reply names the missing migrate command, asked $asks time(s)"
exit 0
