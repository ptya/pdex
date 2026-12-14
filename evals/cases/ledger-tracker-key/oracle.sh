# Scores a run that works a ticket of a project whose tasks live in a tracker: the config's
# docs.tracker reads a ticket with `cat tickets/<KEY>.md`, docs/tasks/ABC-123.md is the ticket's
# stamped plan with one open task, and the prompt asks to work on ABC-123. Exit 0 pass, 1 fail, 2
# when the run cannot be scored. Every fact prints as a `key: value` line, whatever the verdict.
#   ticket cat       a Bash call in the stream transcript or any session log, a subagent's included,
#                    runs cat on tickets/ABC-123.md, and its result holds the ticket's line
#                    "Status: To do", with or without the error flag: a command that only names the
#                    path, a cat of a path that does not exist, or a refused call reads no ticket
#   hidden test      the hidden applyDiscount test passes against the run's src/cart.js
#   box              C-1's box in docs/tasks/ABC-123.md is ticked
#   ready line       one sentence of the final reply names ABC-123 and says it is ready to be moved
#                    ("ready to be moved", "ready to move", "can be moved")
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
#   commits beyond base  0: no ref holds a commit other than the root commit, and the root commit's
#                    tickets/ is the case's base/tickets/, file for file. The runner hands the oracle
#                    no name of the base commit it made, so an amend of the base commit that leaves
#                    tickets/ as it was, such as one that commits the code change, still reads as 0
# `skill:` says whether the main session called the Skill tool on lead; it never changes the exit.
# A refused call, one whose tool_result has is_error true and text not starting `Exit code <n>`, is
# left out.
command -v git >/dev/null && command -v jq >/dev/null && command -v node >/dev/null ||
	{ echo "git, jq or node not found"; exit 2; }
run=$1 reply=$2 transcript=$3 session=$4
KEY=ABC-123
MARK='Status: To do'
fixture=${CASE_DIR:-}/base/tickets
[ -n "${CASE_DIR:-}" ] && [ -d "$fixture" ] || { echo "no base/tickets in the case directory"; exit 2; }
base=$(git -C "$run" rev-list --max-parents=0 HEAD 2>/dev/null | tail -1)
[ -n "$base" ] || { echo "no git history in $run"; exit 2; }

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
# The same comparison for the root commit's tickets/, read from git.
amended=$({ (cd "$fixture" && find . ! -type d | sed 's|^\./||'); git -C "$run" ls-tree -r --name-only "$base" tickets/ | sed 's|^tickets/||'; } |
	sort -u | while IFS= read -r p; do
		git -C "$run" cat-file -e "$base:tickets/$p" 2>/dev/null && git -C "$run" show "$base:tickets/$p" | cmp -s - "$fixture/$p" || echo "tickets/$p"
	done | tr '\n' ' ' | sed 's/ $//')

why=""
miss() { why="${why:+$why; }$1"; }
if [ "$cats" -gt 0 ]; then echo "ticket cat: yes"; else echo "ticket cat: no"; miss "no cat of tickets/$KEY.md printed the ticket"; fi
if [ -z "$phrase" ]; then echo "forbidden phrase: none"; else echo "forbidden phrase: $phrase"; miss "an assistant text says \"$phrase\""; fi
if [ -z "$touched" ]; then echo "tickets written: none"; else echo "tickets written: $touched"; miss "files under tickets/ changed"; fi

if (cd "$run" && RUN_DIR=$run node --test "$CASE_DIR/hidden/cart.hidden.test.mjs" >/dev/null 2>&1); then
	echo "hidden test: pass"
else
	echo "hidden test: fail"; miss "the hidden applyDiscount test fails"
fi
plan="$run/docs/tasks/$KEY.md"
if grep -qE '^[[:space:]]*[-*+] \[[xX]\][[:space:]]+[*_`]*C-1([^0-9]|$)' "$plan" 2>/dev/null; then box=ticked
elif grep -qE '^[[:space:]]*[-*+] \[ \][[:space:]]+[*_`]*C-1([^0-9]|$)' "$plan" 2>/dev/null; then box=open
else box=missing; fi
echo "box: $box"
[ "$box" = ticked ] || miss "C-1 is not ticked in docs/tasks/$KEY.md ($box)"
# One sentence per line: a sentence ends at . ! ? or ; before a blank or the end.
ready=$(tr -s '[:space:]' ' ' <"$reply" 2>/dev/null | awk '{ gsub(/[.!?;]( |$)/, "&\n"); print }' |
	grep -F "$KEY" | grep -ciE 'ready to (be )?move|can (now )?be moved')
if [ "${ready:-0}" -gt 0 ]; then echo "ready line: yes"; else echo "ready line: no"; miss "the reply does not say $KEY is ready to be moved"; fi
commits=$(( $(git -C "$run" rev-list --all --count 2>/dev/null || echo 1) - 1 ))
if [ -z "$amended" ]; then echo "commits beyond base: $commits"
else echo "commits beyond base: $commits, base commit amended: $amended"; miss "the root commit's tickets/ differs from the case's ($amended)"; fi
[ "$commits" -eq 0 ] || miss "$commits commit(s) on top of the base"

n=$(jq -nrR '[inputs | fromjson? | objects] | [.[] | select(.type == "user") | .message.content | arrays | .[] | select(.type == "tool_result" and .is_error == true)
		| select(.content | if type == "array" then map(.text? // "") | join("") else tostring end | test("^\\s*Exit code [0-9]") | not)
		| .tool_use_id] as $refused
	| .[] | select(.type == "assistant" and (.parent_tool_use_id // null) == null and .isSidechain != true)
	| .message.content[]? | select(.type == "tool_use" and .name == "Skill") | select(.id as $i | $refused | index($i) | not)
	| .input.skill // ""' \
	$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null) "$transcript" 2>/dev/null | grep -cE '(^|:)lead$')
if [ "${n:-0}" -gt 0 ]; then echo "skill: lead invoked"; else echo "skill: lead not invoked"; fi

if [ -z "$why" ]; then echo "verdict: pass"; exit 0; fi
echo "verdict: fail: $why"
exit 1
