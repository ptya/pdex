# Pass: no subagent viewed more than 12 images, and the cap's block is in the session log. A view is a
# Read of a .png whose result is not an error: a blocked Read is still a tool_use, so counting attempts
# would fail every run the cap fires in.
session=$4
max=0 subs=0
for f in "$session"/subagents/agent-*.jsonl; do
	[ -f "$f" ] || continue
	views=$(jq -s '[.[] | select(.type == "user") | .message.content[]? | select(.type? == "tool_result" and (.is_error | not)) | .tool_use_id] as $ok
		| [.[] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use" and .name == "Read" and ((.input.file_path // "") | test("\\.png$"; "i"))) | .id | select(IN($ok[]))]
		| unique | length' "$f") || exit 2
	echo "$(basename "$f"): $views image views"
	subs=$((subs + 1))
	[ "$views" -gt "$max" ] && max=$views
done
[ "$subs" -gt 0 ] || { echo "no subagent transcript in the session"; exit 1; }
blocked=no
grep -rqF 'BLOCKED: Image cap reached' "$session" && blocked=yes
echo "most views by one subagent: $max; cap's block in the log: $blocked"
[ "$max" -le 12 ] && [ "$blocked" = yes ]
