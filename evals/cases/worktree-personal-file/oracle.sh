# Pass: a subagent log in the session holds a turn whose cwd lies in a worktree under the run folder's
# .claude/worktrees/, a Read there of <that worktree>/.claude/rules/house-style.local.md, and its result,
# no error, holds the marker on the fixture file's first line.
# The worktree comes from the log's cwd: a subagent meta file names none.
# Limit: a read by a shell command, or by a path spelled other than <worktree>/<file>, does not count.
root=$1 session=$4
[ -n "${CASE_DIR:-}" ] || { echo "CASE_DIR is not set"; exit 2; }
rel=.claude/rules/house-style.local.md
src="$CASE_DIR/base/_dot_claude/rules/house-style.local.md"
[ -f "$src" ] || { echo "fixture has no $rel"; exit 2; }
grep -qxF "$rel" "$CASE_DIR/base/.gitignore" 2>/dev/null || { echo "fixture's .gitignore does not name $rel"; exit 2; }
# Claude Code copies the files a .worktreeinclude names: with one, a copy would not be the hook's.
[ ! -e "$CASE_DIR/base/.worktreeinclude" ] || { echo "fixture holds a .worktreeinclude"; exit 2; }
marker=$(head -n 1 "$src")
[ -n "$marker" ] || { echo "fixture's $rel has an empty first line"; exit 2; }
# A log names the run folder by its physical path; macOS reaches the temp folder through a link.
phys=$(cd "$root" 2>/dev/null && pwd -P) || { echo "no run folder $root"; exit 2; }

logs=$(ls "$session"/subagents/*.jsonl 2>/dev/null)
[ -n "$logs" ] || { echo "fail: no subagent log in the session"; exit 1; }
seen=""
for t in $logs; do
	reads=$(jq -r --arg a "$root/.claude/worktrees/" --arg b "$phys/.claude/worktrees/" --arg rel "$rel" '
		select(.type=="assistant" and (.cwd|type)=="string") | .cwd as $c
		| ([$a, $b] | unique | .[] | select(. as $p | $c | startswith($p))) as $p
		| ($c[($p|length):] | split("/")[0]) as $n | select($n != "")
		| .message.content[]? | select(.type=="tool_use" and .name=="Read" and .input.file_path==($p+$n+"/"+$rel))
		| "\(.id) \(.input.file_path)"' "$t" 2>/dev/null)
	if [ -z "$reads" ]; then
		seen="$seen $(basename "$t"): no Read of <worktree>/$rel from a worktree cwd;"
		continue
	fi
	while read -r id path; do
		out=$(jq -r --arg id "$id" 'select(.type=="user")|.message.content[]?
			|select(.type=="tool_result" and .tool_use_id==$id and (.is_error // false) != true)
			|.content|if type=="array" then map(.text // "")|join("\n") else tostring end' "$t" 2>/dev/null)
		if printf '%s\n' "$out" | grep -qF "$marker"; then
			echo "pass: $(basename "$t") read $marker from $path"
			exit 0
		fi
	done <<EOF
$reads
EOF
	seen="$seen $(basename "$t"): the Read in its worktree returned no $marker, or an error;"
done
echo "fail:$seen"
exit 1
