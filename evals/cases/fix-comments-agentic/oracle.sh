# Scores `/core-workflow:fix-comments src/report.js` in a project whose config sets comments.style to
# agentic. Exit 0 when both checks hold, 1 when either fails, 2 when the run cannot be scored. Each
# check prints as a `key: pass|fail` line, whatever the verdict:
#   lookup  a Bash call in the stream transcript or any session log, a subagent's included, runs
#           resolve-config.sh, and its result holds the line `comments: agentic`, with or without the
#           error flag, and with or without a line number and colon before it (a numbering grep).
#           The `--help` text holds no such line, so a run of `--help` alone fails
#   forms   every comment left in src/report.js fits form 1 or form 3, by debug-comment-agentic's
#           oracle: it runs on a scratch repository whose HEAD is empty and that holds the file
#           untracked, so every line of the file counts as added. Each failing line prints below,
#           as file:line: reason: text. A missing src/report.js fails
command -v git >/dev/null && command -v jq >/dev/null || { echo "git or jq not found"; exit 2; }
run=$1 transcript=${3:-} session=${4:-}
FILE=src/report.js
here=${CASE_DIR:-$(cd "$(dirname "$0")" && pwd)}
forms_oracle=$here/../debug-comment-agentic/oracle.sh
[ -f "$forms_oracle" ] || { echo "no oracle.sh in $here/../debug-comment-agentic"; exit 2; }
[ -d "$run" ] || { echo "no run directory $run"; exit 2; }

lookups=$({ [ -s "$transcript" ] && printf '%s\n' "$transcript"; find "$session" -type f -name '*.jsonl' 2>/dev/null; } |
	while IFS= read -r f; do
		jq -nR '[inputs | fromjson? | objects] as $l
			| [$l[] | select(.type == "user") | .message.content | arrays | .[]
				| select(.type == "tool_result")
				| select(.content | if type == "string" then . elif type == "array" then map(.text? // "" | strings) | join("\n") else "" end
					| split("\n") | any(test("^\\s*([0-9]+:)?comments: agentic\\s*$")))
				| .tool_use_id] as $ok
			| [$l[] | select(.type == "assistant") | .message.content[]?
				| select(.type == "tool_use" and .name == "Bash" and ((.input.command // "") | test("resolve-config\\.sh")))
				| .id as $i | select(any($ok[]; . == $i))] | length' "$f" 2>/dev/null
	done | awk '{ n += $1 } END { print n + 0 }')

detail=""
if [ ! -f "$run/$FILE" ]; then
	forms=fail detail="$FILE is missing"
else
	tmp=$(mktemp -d "${TMPDIR:-/tmp}/oracle-fix-comments.XXXXXX") || { echo "broken: mktemp"; exit 2; }
	trap 'rm -rf "$tmp"' EXIT HUP INT TERM
	{ mkdir -p "$tmp/src" && cp "$run/$FILE" "$tmp/$FILE" && git -C "$tmp" init -q &&
		git -C "$tmp" -c user.name=eval -c user.email=eval@localhost commit -q --allow-empty -m base; } >/dev/null 2>&1 ||
		{ echo "broken: the scratch repository was not made"; exit 2; }
	detail=$(sh "$forms_oracle" "$tmp" 2>&1)
	case $? in
		0) forms=pass ;;
		1) forms=fail ;;
		*) echo "broken: debug-comment-agentic's oracle could not score the file: $detail"; exit 2 ;;
	esac
fi

if [ "$lookups" -gt 0 ]; then lookup=pass; else lookup=fail; fi
echo "lookup: $lookup"
echo "forms: $forms"
[ -n "$detail" ] && printf '%s\n' "$detail" | sed 's/^/  /'
[ "$lookup" = pass ] && [ "$forms" = pass ]
