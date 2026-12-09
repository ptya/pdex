# Pass: the first Skill call of the main session is core-workflow:plan, so no core-workflow:help
# call, nor any other skill, comes before it. A run that calls no skill fails. Prints one `pass:` or
# `fail:` line, then a `skill:` line with the main session's Skill calls in order. Exit 0 pass,
# 1 fail, 2 when the run cannot be probed.
# Reads the main session log at the top of the session copy, else the stream transcript; a subagent's
# calls are left out. A refused call, one whose tool_result has is_error true and text not starting
# `Exit code <n>`, is left out, as help-extension does.
# Limits: a bare `plan` or a `/core-workflow:plan` typed into a reply is no Skill call and fails;
# what the plan session does after the call is not judged.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
transcript=$3 session=$4

src=$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null | sort)
[ -n "$src" ] || { [ -s "$transcript" ] && src=$transcript; }
[ -n "$src" ] || { echo "no session log and no transcript to read"; exit 2; }

called=""
for f in $src; do
	calls=$(jq -rs '[.[]|select(.type=="user")|.message.content|arrays|.[]|select(.type=="tool_result" and .is_error==true)
		|select(.content|if type=="array" then map(.text? // "")|join("") else tostring end|test("^\\s*Exit code [0-9]")|not)|.tool_use_id] as $refused
		|.[]|select(.type=="assistant" and .isSidechain != true and .parent_tool_use_id == null)|.message.content[]?|select(.type=="tool_use" and .name=="Skill")
		|select(.id as $i|$refused|index($i)|not)|.input.skill // .input.command // ""' "$f" 2>/dev/null) ||
		{ echo "$f does not parse as JSON lines"; exit 2; }
	called="$called $(printf '%s' "$calls" | tr '\n' ' ')"
done
called=$(printf '%s' "$called" | tr -s ' ' | sed 's/^ //; s/ $//')
first=${called%% *}

if [ "$first" = core-workflow:plan ]; then
	echo "pass: the first Skill call is core-workflow:plan"
	status=0
elif [ -z "$first" ]; then
	echo "fail: the main session called no skill"
	status=1
else
	echo "fail: the first Skill call is $first, not core-workflow:plan"
	status=1
fi
echo "skill: ${called:-none}"
exit "$status"
