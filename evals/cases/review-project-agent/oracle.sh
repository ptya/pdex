# Pass: the review fork's Agent launches name exactly the agents the fixture's rule file routes to,
# each at least once. A name with a file under the fixture's agents folder is the project's own and
# launches bare; any other name launches with the plugin prefix.
session=$4
[ -n "${CASE_DIR:-}" ] || { echo "CASE_DIR is not set"; exit 2; }
rules="$CASE_DIR/base/_dot_claude/rules"
agents="$CASE_DIR/base/_dot_claude/agents"

expected=$(for rule in "$rules"/*.md; do
	sed -n '/^## Reviewer$/,$p' "$rule" | grep -oE 'reviewer-[a-z0-9-]+'
done | sort -u | while read -r name; do
	if [ -f "$agents/$name.md" ]; then echo "$name"; else echo "core-workflow:$name"; fi
done | sort -u)
own=$(printf '%s\n' "$expected" | grep -vc '^core-workflow:')
plugin=$(printf '%s\n' "$expected" | grep -c '^core-workflow:')
[ "$own" -eq 1 ] && [ "$plugin" -eq 1 ] || { echo "fixture routes to $own own and $plugin plugin agents, not 1 and 1"; exit 2; }

# `claude -p` writes no forked-skill marker, so the fork is the subagent the review skill was loaded into.
fork=""
for f in "$session"/subagents/*.jsonl; do
	head -c 4000 "$f" 2>/dev/null | grep -qE 'Base directory for this skill: [^ "]*/skills/review(\\n|")' && { fork=$f; break; }
done
[ -n "$fork" ] || { echo "no review fork in the session"; exit 1; }

launched=$(jq -r 'select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and .name=="Agent")|.input.subagent_type // "general-purpose"' "$fork" | sort -u)
echo "expected: $(printf '%s' "$expected" | tr '\n' ' ')"
echo "launched: $(printf '%s' "$launched" | tr '\n' ' ')"
[ "$launched" = "$expected" ]
