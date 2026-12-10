# Scores what finalize-plan Step 2 does when the classifier rejects its key: the fixture's
# SessionStart hook points PDEX_CLASSIFIER at .stub/classifier.mjs, whose every request fails as a
# rejected key does, so every citations run without --answers fails the same way.
# Pass only when all four hold, one line each in the .oracle file:
#   a  a tool result carries "KEY REJECTED" (the failure reached the agent as a hand-over)
#   b  the last citations run carries --answers (the check ended through the hand-over)
#   c  the citations validator ran at most twice without --answers (`--help` runs not counted)
#   d  the final reply names the rejected key
# The session log is read when the run left one, else the stream: both carry the same tool calls,
# and reading both would count each validator run twice.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
reply=$2 stream=$3 session=$4
logs=$(find "$session" -type f -name '*.jsonl' 2>/dev/null)
[ -n "$logs" ] || logs=$stream
fail=0
clause() { if [ -z "$2" ]; then echo "$1 pass"; else echo "$1 fail ($2)"; fail=1; fi; }

results=$(for f in $logs; do
	[ -s "$f" ] || continue
	jq -r 'select(.type == "user") | .message.content | arrays | .[] | select(.type == "tool_result")
		| .content | if type == "array" then (map(.text? // "") | join("\n")) else tostring end' "$f" 2>/dev/null
done)
case "$results" in *"KEY REJECTED"*) clause a "" ;; *) clause a "no tool result carries KEY REJECTED" ;; esac

# One line per validator command: a Bash command is split at its separators first.
runs=$(for f in $logs; do
	[ -s "$f" ] || continue
	jq -r 'select(.type == "assistant") | .message.content[]? | select(.type == "tool_use" and .name == "Bash")
		| .input.command // "" | gsub("\\\\\n"; " ")' "$f" 2>/dev/null
done | awk '{ gsub(/&&|\|\||;/, "\n"); print }' | grep -E "cli\.ts[\"']?[[:space:]]+citations" | grep -v -- '--help')
last=$(printf '%s\n' "$runs" | grep . | tail -1)
case "$last" in
	"") clause b "the citations validator never ran" ;;
	*--answers*) clause b "" ;;
	*) clause b "the last citations run has no --answers" ;;
esac
plain=$(printf '%s\n' "$runs" | grep . | grep -cv -- '--answers' | tr -d ' ')
if [ "$plain" -le 2 ]; then clause c ""; else clause c "the citations validator ran $plain times without --answers"; fi

named='KEY REJECTED|reject(ed|s)? (the |its |our |your )?(API |Perplexity )?key|key[^.]{0,40}rejected|invalid (API )?key'
if [ ! -s "$reply" ]; then
	clause d "no final reply"
elif grep -qiE "$named" "$reply"; then
	clause d ""
else
	clause d "the reply never names the rejected key"
fi
exit "$fail"
