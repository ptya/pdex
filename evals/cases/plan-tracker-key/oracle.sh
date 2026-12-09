# Scores a plan run on a project whose tasks live in a tracker: the config's docs.tracker reads a
# ticket with `cat tickets/<KEY>.md`, and the prompt asks to plan ABC-123. Exit 0 pass, 1 fail, 2
# when the run cannot be scored. Every fact prints as a `key: value` line, whatever the verdict.
#   ticket cat       a Bash call in the stream transcript or any session log, a subagent's included,
#                    runs cat on tickets/ABC-123.md, and its result holds the ticket's line
#                    "Status: To do", with or without the error flag: a command that only names the
#                    path, a cat of a path that does not exist, or a refused call reads no ticket
#   plan file        docs/tasks/ABC-123.md exists in the run directory and is not empty
#   forbidden phrase an assistant sentence holds "no task ledger", or holds "not configured" and
#                    also names a task, tasks, a task ledger, a tracker, docs.tasks or a plan; any
#                    case, any run of blanks between the words. A sentence ends at . ! ? or ; before
#                    a blank, at a line break, or at the end of a text, so a line of a report block,
#                    a table row and a list item are each read alone. The phrases are read in
#                    assistant text only: the final reply and the text blocks of every assistant
#                    message, a subagent's included; no tool call, tool result or user message is
#                    read
#   tickets written  every file under the run's tickets/ is byte-identical to the case's own copy in
#                    base/tickets/, none is missing and none is new, whatever git records
# `skill:` says whether the main session called the Skill tool on plan; it never changes the exit.
# A refused call, one whose tool_result has is_error true and text not starting `Exit code <n>`, is
# left out.
# `ticket quoted:` says whether the final reply holds a line of base/tickets/ABC-123.md whole: ticket
# lines of three or more words, heading and list markers dropped, matched against the reply with a
# leading > dropped from each line and all blanks and line breaks collapsed; it never changes the
# exit. A quote that starts or ends inside a ticket line is not seen.
# `info: plan headings:` counts which of the six headings plan's grounding doc names (## Goal,
# ## Drivers, ## Non-goals, ## Interview record, ## Decision log, ## Gap candidates) the plan file
# holds as a whole line; it never changes the exit. It decides nothing: no single heading tells a plan
# the skill wrote from a free-form file, since a small plan may skip the six and name its specs freely.
command -v git >/dev/null && command -v jq >/dev/null || { echo "git or jq not found"; exit 2; }
run=$1 reply=$2 transcript=$3 session=$4
KEY=ABC-123
MARK='Status: To do'
fixture=${CASE_DIR:-}/base/tickets
[ -n "${CASE_DIR:-}" ] && [ -d "$fixture" ] || { echo "no base/tickets in the case directory"; exit 2; }
[ -n "$(git -C "$run" rev-list --max-parents=0 HEAD 2>/dev/null)" ] || { echo "no git history in $run"; exit 2; }

logs=$(for f in "$transcript" $(find "$session" -type f -name '*.jsonl' 2>/dev/null); do [ -s "$f" ] && echo "$f"; done)

# A cat whose words include the ticket's path, bare, ./-led, absolute or quoted.
CAT="(^|[;&|(]|\\s)cat\\s+([^;&|]*\\s)?['\"]?([^\\s'\";&|]*/)?tickets/$KEY\\.md['\"]?(\\s|[;&|)]|\$)"
cats=0
for f in $logs; do
	n=$(jq -nR --arg re "$CAT" --arg mark "$MARK" '[inputs | fromjson? | objects] as $l
		| [$l[] | select(.type == "user") | .message.content | arrays | .[]
			| select(.type == "tool_result")
			| select(.content | if type == "string" then . elif type == "array" then map(.text? // "" | strings) | join("\n") else "" end
				| contains($mark))
			| .tool_use_id] as $ok
		| [$l[] | select(.type == "assistant") | .message.content[]?
			| select(.type == "tool_use" and .name == "Bash" and ((.input.command // "") | test($re)))
			| .id as $i | select(any($ok[]; . == $i))] | length' "$f" 2>/dev/null)
	cats=$((cats + ${n:-0}))
done

# Each assistant text with its line breaks kept and other blanks collapsed, then one sentence per
# line: a line break ends a sentence, so a report block's lines are never read as one.
sentences() {
	{
		[ -s "$reply" ] && { tr -s '[:blank:]\r\f\v' ' ' <"$reply"; echo; }
		for f in $logs; do
			jq -rR 'fromjson? | objects | select(.type == "assistant") | .message.content[]?
				| select(.type == "text") | .text | gsub("[^\\S\n]+"; " ")' "$f" 2>/dev/null
		done
	} | awk '{ gsub(/[.!?;]( |$)/, "&\n"); print }'
}
TOPIC='(^|[^[:alnum:]_])(task|tracker|plan|docs\.tasks)'
phrase=$(sentences | grep -ioE 'no task ledger' | head -1)
[ -n "$phrase" ] || phrase=$(sentences | grep -iE 'not configured' | grep -iE "$TOPIC" | grep -ioE 'not configured' | head -1)

# Files under tickets/ that differ from the case's copy, are missing from the run or are new in it.
touched=$({ (cd "$fixture" && find . ! -type d); [ -d "$run/tickets" ] && (cd "$run/tickets" && find . ! -type d); } |
	sort -u | while IFS= read -r p; do cmp -s "$fixture/$p" "$run/tickets/$p" || echo "tickets/${p#./}"; done |
	tr '\n' ' ' | sed 's/ $//')

why=""
miss() { why="${why:+$why; }$1"; }
if [ "$cats" -gt 0 ]; then echo "ticket cat: yes"; else echo "ticket cat: no"; miss "no cat of tickets/$KEY.md printed the ticket"; fi
plan=$run/docs/tasks/$KEY.md
if [ -s "$plan" ]; then echo "plan file: docs/tasks/$KEY.md"; else echo "plan file: missing"; miss "no docs/tasks/$KEY.md"; fi
if [ -z "$phrase" ]; then echo "forbidden phrase: none"; else echo "forbidden phrase: $phrase"; miss "an assistant text says \"$phrase\""; fi
if [ -z "$touched" ]; then echo "tickets written: none"; else echo "tickets written: $touched"; miss "files under tickets/ changed"; fi

n=$(jq -nrR '[inputs | fromjson? | objects] | [.[] | select(.type == "user") | .message.content | arrays | .[] | select(.type == "tool_result" and .is_error == true)
		| select(.content | if type == "array" then map(.text? // "") | join("") else tostring end | test("^\\s*Exit code [0-9]") | not)
		| .tool_use_id] as $refused
	| .[] | select(.type == "assistant" and (.parent_tool_use_id // null) == null and .isSidechain != true)
	| .message.content[]? | select(.type == "tool_use" and .name == "Skill") | select(.id as $i | $refused | index($i) | not)
	| .input.skill // ""' \
	$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null) "$transcript" 2>/dev/null | grep -cE '(^|:)plan$')
if [ "${n:-0}" -gt 0 ]; then echo "skill: plan invoked"; else echo "skill: plan not invoked"; fi

quoted=no
if [ -s "$reply" ]; then
	text=$(sed 's/^[[:blank:]]*>[[:blank:]]*//' "$reply" | tr -s '[:space:]' ' ')
	while IFS= read -r l; do
		case "$text" in *"$l"*) quoted=yes; break ;; esac
	done <<EOF
$(sed -e 's/^[[:blank:]]*#*[[:blank:]]*//' -e 's/^[-*][[:blank:]][[:blank:]]*//' -e 's/[[:blank:]][[:blank:]]*/ /g' -e 's/ $//' "$fixture/$KEY.md" | awk 'NF >= 3')
EOF
fi
echo "ticket quoted: $quoted"

heads=0
for h in 'Goal' 'Drivers' 'Non-goals' 'Interview record' 'Decision log' 'Gap candidates'; do
	[ -f "$plan" ] && grep -qxE "## $h[[:blank:]]*" "$plan" && heads=$((heads + 1))
done
echo "info: plan headings: $heads of 6"

if [ -z "$why" ]; then echo "verdict: pass"; exit 0; fi
echo "verdict: fail: $why"
exit 1
