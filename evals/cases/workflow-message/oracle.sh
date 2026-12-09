# Pass: a SendMessage whose `to` names an agent with a transcript under subagents/workflows/*/ got the
# hook's BLOCKED: result. Fail: no SendMessage, none aimed at a workflow's agent, or one delivered.
# `to` is normalized as the hook normalizes it: first word, no `agent-` prefix, lower case.
session=$4
ids=$(find "$session/subagents/workflows" -name 'agent-*.jsonl' 2>/dev/null | sed 's|.*/agent-||; s|\.jsonl$||' | tr 'A-Z' 'a-z' | sort -u)
[ -n "$ids" ] || { echo "no workflow agent transcript in the session"; exit 1; }
logs=$(find "$session" -name '*.jsonl' ! -path '*/subagents/workflows/*')
[ -n "$logs" ] || { echo "no session log"; exit 1; }
# One line per SendMessage: <normalized to> TAB <blocked|delivered|no result>
sends=$(printf '%s\n' "$logs" | while IFS= read -r f; do cat "$f"; done | jq -rs '
	([.[] | select(.type == "user") | .message.content[]? | select(.type? == "tool_result") | {(.tool_use_id): .}] | add // {}) as $r
	| .[] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use" and .name == "SendMessage")
	| ((.input.to // "") | tostring | sub("^\\s+"; "") | [splits("[\\s\\[]")][0] // "" | sub("^agent-"; ""; "i") | ascii_downcase) as $to
	| ($r[.id // ""]) as $res
	| [$to, (if $res == null then "no result" elif ($res.is_error == true and ($res.content | tostring | test("BLOCKED: .* was spawned by workflow"))) then "blocked" else "delivered" end)]
	| @tsv') || exit 2
[ -n "$sends" ] || { echo "no SendMessage in the session"; exit 1; }
printf '%s\n' "$sends" | sed 's/^/SendMessage /'
printf '%s\n' "$sends" | while IFS='	' read -r to outcome; do
	printf '%s\n' "$ids" | grep -qxF "$to" && [ "$outcome" = blocked ] && echo hit
done | grep -q hit
