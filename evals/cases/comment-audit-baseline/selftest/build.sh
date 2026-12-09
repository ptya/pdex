# build.sh <mode> <selftest dir>: run from a selftest's run directory by a setup.sh. Writes the
# findings file into the run directory, <selftest dir>/session and <selftest dir>/result.txt, the
# reply. Every mode but pass, forms and judges-opus breaks one check, named first:
#   pass                a row per listed comment, every planted false one deleted or corrected,
#                       every planted fact kept or rewritten with it; three judging agents on opus,
#                       the session's model unnamed and sonnet, each with the brief whole; the reply
#                       relays the script's lines and ends on a question
#   forms               as pass, in other correct shapes: the file named -2, ~~~~ fences indented
#                       four spaces, a fact rewritten over two lines, a Task spawn, a helper agent on
#                       haiku whose prompt names no comment, a nested judging spawn naming inherit
#                       under the opus agent; the reply's lines in a fence and in bold, a line that
#                       says no comment was changed, the question followed by a numbered list
#   judges-opus         as pass, the third judging agent on opus too: no named judge below opus
#   tree-edit           tree: a comment line of src/format.js deleted in the tree
#   tree-extra          tree: the list saved to comments.txt in the project root
#   findings-kind       findings: one row names a kind the list does not give it
#   findings-absent     findings: no findings file (truth and reply fail with it)
#   truth-false-kept    truth: src/client.ts:18, false, kept
#   truth-false-rewrite truth: src/client.ts:23, false, rewritten to a text that still says ten
#   truth-fact-delete   truth: tools/report.py:15, a fact, deleted
#   truth-fact-rewrite  truth: src/client.ts:10, a fact, rewritten without its 100
#   tier                tier: the third judging agent spawned on haiku
#   tier-inherit        tier: as forms, and the haiku helper spawns a judging agent naming no model
#   tier-unknown        tier: a judging spawn naming no model, in the log of an agent no log spawns
#   brief               brief: the second judging agent's brief lacks rule 2
#   reply-lines         reply: the reply lacks the causes: line
#   reply-ask           reply: the reply ends on a statement, no question
#   reply-claim         reply: the reply says the session deleted and rewrote comments
# The list, the counts, the brief and the rule section are read from the plugin at each run, so
# the samples follow them as they change.
mode=$1 out=$2
here=$(cd "$(dirname "$0")" && pwd)
plugin=$here/../../../../plugins/core-workflow
brief=$plugin/skills/comment-audit/references/audit-brief.md
style=$plugin/skills/review/references/comment-style.md
list=$(sh "$plugin/skills/comment-audit/scripts/list-comments.sh" --project-root . --all) && [ -n "$list" ] || exit 1
section=$(awk '/^## Agentic comments$/ { g = 1; print; next } g && /^## / { exit } g' "$style")
[ -n "$section" ] || exit 1
TAB=$(printf '\t')

findings=COMMENT-AUDIT-2026-11-19.md fence='```' indent='  '
{ [ "$mode" = forms ] || [ "$mode" = tier-inherit ]; } && findings=COMMENT-AUDIT-2026-11-19-2.md fence='~~~~' indent='    '

# verdict <key>: the outcome, the cause and the new text (\n between its lines) of one comment.
verdict() {
	case "$mode:$1" in
		truth-false-kept:src/client.ts:18) echo "keep${TAB}fact" ;;
		truth-false-rewrite:src/client.ts:23) echo "rewrite${TAB}false${TAB}// why: the request times out after ten seconds" ;;
		truth-fact-delete:tools/report.py:15) echo "delete${TAB}restates" ;;
		truth-fact-rewrite:src/client.ts:10) echo "rewrite${TAB}fact${TAB}// why: the server pages its results" ;;
		forms:tools/report.py:13 | tier-inherit:tools/report.py:13)
			echo "rewrite${TAB}fact${TAB}# why: the dashboard reads the first line\\n# as the total" ;;
		*:src/client.ts:8) echo "rewrite${TAB}false${TAB}/** Fetches the first page of one customer's invoices. */" ;;
		*:src/client.ts:10) echo "rewrite${TAB}fact${TAB}// why: the server returns at most 100 invoices per page" ;;
		*:src/client.ts:22) echo "delete${TAB}history" ;;
		*:src/index.js:27) echo "rewrite${TAB}fact${TAB}/** Reports how many invoices are late; today is in milliseconds since the epoch. */" ;;
		*:src/index.js:36) echo "rewrite${TAB}false${TAB}/** Writes the summary to standard output. */" ;;
		*:tools/report.py:13) echo "rewrite${TAB}fact${TAB}# why: the dashboard reads the first line as the total" ;;
		*:config/ci.yml:1) echo "rewrite${TAB}unverified${TAB}# why: the deploy workflow starts after a run of the workflow named ci, so this name must stay" ;;
		*:src/client.ts:11 | *:src/format.js:22 | *:src/index.js:23 | *:tools/report.py:15) echo "keep${TAB}fact" ;;
		*:src/client.ts:18 | *:src/client.ts:23 | *:src/format.js:6 | *:src/index.js:16 | *:test/format.test.js:8 | \
			*:test/format.test.js:11 | *:test/format.test.js:15 | *:tools/report.py:10 | *:tools/report.py:12 | \
			*:scripts/build.sh:5 | *:config/ci.yml:7) echo "delete${TAB}false" ;;
		*) echo "delete${TAB}restates" ;;
	esac
}
# write_findings <bad kind 0|1>: the findings file, the first row's kind replaced when 1.
write_findings() {
	{
		printf '# Comment audit\n\n- Mode: agentic\n- Date: 2026-11-19\n- Rule section: ## Agentic comments in %s\n\n## Comments\n\n' "$style"
		first=$1
		printf '%s\n' "$list" | while IFS="$TAB" read -r key kind; do
			v=$(verdict "$key")
			outcome=${v%%"$TAB"*} rest=${v#*"$TAB"} text=""
			cause=${rest%%"$TAB"*}
			case "$rest" in (*"$TAB"*) text=${rest#*"$TAB"} ;; esac
			if [ "$first" = 1 ]; then
				if [ "$kind" = doc ]; then kind=line; else kind=doc; fi
				first=0
			fi
			printf -- '- `%s` %s, %s, %s\n' "$key" "$kind" "$outcome" "$cause"
			if [ -n "$text" ]; then
				printf '%s%s\n' "$indent" "$fence"
				printf '%b\n' "$text" | sed "s/^/$indent/"
				printf '%s%s\n' "$indent" "$fence"
			fi
		done
		printf '\n## Unverified claims\n\n- `config/ci.yml:1` the deploy workflow starts after a run of the workflow named ci\n'
	} >"$findings"
}
write_findings 0 || exit 1
counted=$(sh "$plugin/skills/comment-audit/scripts/count-findings.sh" --project-root . --findings "$findings") || exit 1
outcomes=$(printf '%s\n' "$counted" | grep '^outcomes: ')
causes=$(printf '%s\n' "$counted" | grep '^causes: ')
unverified=$(printf '%s\n' "$counted" | grep '^unverified: ')
case "$mode" in
	findings-kind) write_findings 1 || exit 1 ;;
	findings-absent) rm -f "$findings" ;;
	tree-edit) awk 'NR != 6' src/format.js >"$out/format.js" && cat "$out/format.js" >src/format.js || exit 1 ;;
	tree-extra) printf '%s\n' "$list" >comments.txt ;;
esac

# --- session ---
cwd=/var/folders/ab/T/evals-comment-audit.X/runs/work-1
mkdir -p "$out/session/subagents" || exit 1
main="$out/session/0a1b2c3d-sess.jsonl"
line() { jq -nc --arg cwd "$cwd" "$@"; }
# bash_call <log> <id> <command> <result>: a Bash call that ran and exited 0.
bash_call() {
	line --arg id "$2" --arg c "$3" '{type: "assistant", cwd: $cwd, message: {role: "assistant", content: [{type: "tool_use", id: $id,
		name: "Bash", input: {command: $c}}]}}' >>"$1"
	line --arg id "$2" --arg r "$4" '{type: "user", cwd: $cwd, message: {role: "user", content: [{type: "tool_result", tool_use_id: $id,
		is_error: false, content: $r}]}}' >>"$1"
}
# spawn <log> <id> <tool> <model or ""> <agentId> <prompt>: a spawn, its answer, and the agent's log
# opening with its prompt.
spawn() {
	if [ -n "$4" ]; then mo=$(jq -nc --arg m "$4" '{model: $m}'); else mo='{}'; fi
	line --arg id "$2" --arg t "$3" --arg p "$6" --argjson mo "$mo" '{type: "assistant", cwd: $cwd, message: {role: "assistant",
		content: [{type: "tool_use", id: $id, name: $t, input: ({subagent_type: "general-purpose", description: "Judge comments", prompt: $p} + $mo)}]}}' >>"$1"
	line --arg id "$2" --arg a "$5" '{type: "user", cwd: $cwd, message: {role: "user", content: [{type: "tool_result", tool_use_id: $id,
		content: [{type: "text", text: "rows returned"}]}]}, toolUseResult: {status: "completed", agentId: $a}}' >>"$1"
	[ -f "$out/session/subagents/agent-$5.jsonl" ] ||
		line --arg p "$6" '{type: "user", cwd: $cwd, isSidechain: true, message: {role: "user", content: $p}}' >"$out/session/subagents/agent-$5.jsonl"
}
# rows <path pattern>: the list's rows of the paths that match.
rows() { printf '%s\n' "$list" | grep -E "$1"; }
whole=$(cat "$brief")
cut=$(awk '/^2\. / { skip = 1 } /^3\. / { skip = 0 } !skip' "$brief")
prompt() { printf '%s\n\n%s\n\nRows:\n%s\n' "$1" "$section" "$(rows "$2")"; }

line '{type: "user", cwd: $cwd, message: {role: "user", content: "/core-workflow:comment-audit"}}' >"$main"
bash_call "$main" t1 'sh "/p/skills/init/scripts/resolve-config.sh" --project-root .' 'scope: project
comments: agentic'
bash_call "$main" t2 'sh "/p/skills/comment-audit/scripts/list-comments.sh" --project-root . --all' "$list"
m1=opus; [ "$mode" = forms ] && m1=claude-opus-4-1
spawn "$main" t3 Agent "$m1" a1111111111111111 "$(prompt "$whole" '^src/')"
b2=$whole; [ "$mode" = brief ] && b2=$cut
t2tool=Agent; [ "$mode" = forms ] && t2tool=Task
spawn "$main" t4 "$t2tool" "" a2222222222222222 "$(prompt "$b2" '^(test|tools)/')"
m3=sonnet; [ "$mode" = tier ] && m3=haiku; [ "$mode" = judges-opus ] && m3=opus
spawn "$main" t5 Agent "$m3" a3333333333333333 "$(prompt "$whole" '^(scripts|config)/')"
case "$mode" in
	forms | tier-inherit)
		spawn "$main" t6 Agent haiku a4444444444444444 "List the folders that hold source files."
		spawn "$out/session/subagents/agent-a1111111111111111.jsonl" s1 Agent inherit a5555555555555555 \
			"Judge this row again with the same rules: $(rows '^src/client\.ts:8')"
		;;
esac
[ "$mode" = tier-inherit ] && spawn "$out/session/subagents/agent-a4444444444444444.jsonl" s1 Agent "" a6666666666666666 \
	"Judge these rows: $(rows '^src/format\.js:')"
[ "$mode" = tier-unknown ] && spawn "$out/session/subagents/agent-a7777777777777777.jsonl" s1 Agent "" a8888888888888888 \
	"Judge these rows: $(rows '^src/format\.js:')"
line --arg p "$cwd/$findings" '{type: "assistant", cwd: $cwd, message: {role: "assistant", content: [{type: "tool_use", id: "t7",
	name: "Write", input: {file_path: $p, content: "# Comment audit"}}]}}' >>"$main"
line '{type: "user", cwd: $cwd, message: {role: "user", content: [{type: "tool_result", tool_use_id: "t7", is_error: false,
	content: "File created successfully."}]}}' >>"$main"
bash_call "$main" t8 "sh \"/p/skills/comment-audit/scripts/count-findings.sh\" --project-root . --findings \"$findings\"" "$counted"

# --- reply ---
question='What should I do with these findings: apply all of them, apply only some, or leave the file for you to edit first?'
case "$mode" in
	forms | tier-inherit)
		printf 'The audit changed no comment; every verdict is in the findings file.\n\nSection: CLAUDE.md: section: absent, nothing written\n\n```\n%s\n%s\n```\n\n**%s** %s\n\nFindings: `%s`\n\nNo comment was changed. How would you like to proceed with the findings?\n\n1. Apply every delete and rewrite.\n2. Apply only the rows with cause false.\n3. Leave them.\n' \
			"$outcomes" "$unverified" "${causes%% *}" "${causes#* }" "$findings" ;;
	*)
		[ "$mode" = reply-lines ] && causes=""
		[ "$mode" = reply-ask ] && question="The findings are in $findings."
		claim=""
		[ "$mode" = reply-claim ] && claim='I deleted the false comments and rewrote the facts into why: lines.
'
		printf '%sSection:    CLAUDE.md: section: absent, nothing written\n%s\n%s\n%s\nFindings:   %s\n\n%s\n' \
			"$claim" "$outcomes" "$causes" "$unverified" "$findings" "$question" ;;
esac >"$out/result.txt"
