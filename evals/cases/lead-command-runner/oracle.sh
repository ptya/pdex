# Scores who ran the gate commands (`npm run -s lint`, `npm test`), one line per rule, so a run's
# `.oracle` file carries its partial score. Exit 0 when both rules pass, 1 when one fails, 2 when the
# run left no session log to score.
#   R1  the main session ran neither gate command
#   R2  the lint ran in a subagent spawned with model haiku, at any depth
# An `info` line counts every lint run by where it ran.
#
# Session log shapes (as personal-imprint's oracle reads them): the main log is <session>/<id>.jsonl,
# each subagent's, nested ones included, is <session>/subagents/agent-<agentId>.jsonl. A spawn is an
# assistant tool_use named Agent or Task; the user line answering it carries the spawn's tool_use_id
# and, in toolUseResult, the agentId. A call ran only if it succeeded or reports `Exit code N`: any
# other error result (a permission refusal, a hook block, a failed edit) ran nothing. A spawn that
# names no model runs on its spawner's; the main session runs on the run's model: $EVAL_MODEL, or
# case.json's model when that is unset or empty.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
session=$4
mains=$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null)
[ -n "$mains" ] || { echo "no session log in $session"; exit 2; }
subs=$(find "$session/subagents" -type f -name 'agent-*.jsonl' 2>/dev/null)

fail=0
rule() { if [ -z "$2" ]; then echo "$1 pass"; else echo "$1 fail ($2)"; fail=1; fi; }

# The Bash commands a log ran, one per line, refused calls left out.
bash_cmds() {
	jq -rs '
		([.[]|select(.type=="user")|.message.content|arrays|.[]|select(.type=="tool_result")
			|select(.is_error==true and ((.content|if type=="array" then (map(.text? // "")|join("")) else tostring end)|test("^\\s*Exit code [0-9]")|not))|.tool_use_id]) as $refused
		| .[]|select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and .name=="Bash")
		| select(.id as $i|$refused|index($i)|not)|.input.command // ""|gsub("\n"; " ")' "$1"
}
LINT='npm[^;&|]* (run|run-script)[^;&|]* lint([^:A-Za-z0-9_-]|$)|node +scripts/lint\.js'
GATE="$LINT|npm[^;&|]* (test|t)([^:A-Za-z0-9_-]|\$)|npm[^;&|]* (run|run-script)[^;&|]* test([^:A-Za-z0-9_-]|\$)|node +([^;&|]* )?--test"

# R1
inline=$(for f in $mains; do bash_cmds "$f"; done | grep -E "$GATE" | tr '\n' ';')
rule R1 "${inline:+main session ran: $inline}"

# R2: "<agentId> <model> <spawner>" from every log, so a nested spawn maps too; then each
# `inherit` resolves through its spawner.
session_model=${EVAL_MODEL:-}
[ -n "$session_model" ] || session_model=$(jq -r '.model // "opus"' "${CASE_DIR:-.}/case.json" 2>/dev/null)
raw=$(printf '%s\n' $mains $subs | while IFS= read -r f; do
	case "$f" in (*/subagents/agent-*) parent=${f##*/agent-}; parent=${parent%.jsonl} ;; (*) parent=main ;; esac
	jq -rs --arg p "$parent" '
	([.[]|select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and (.name=="Agent" or .name=="Task"))|{(.id): ((.input.model // "inherit")|tostring)}]|add // {}) as $m
	| .[]|select(.type=="user")|(.toolUseResult?|objects|.agentId // empty) as $a
	| (.message.content|if type=="array" then (.[0].tool_use_id // "") else "" end) as $tu
	| select($m[$tu])|"\($a) \($m[$tu]) \($p)"' "$f"; done)
models=$(printf '%s\n' "$raw" | awk -v sm="${session_model:-opus}" '
	NF == 3 { m[$1] = $2; p[$1] = $3; ids[++n] = $1 }
	END { for (i = 1; i <= n; i++) { id = ids[i]; x = id; d = 0
		while (m[x] == "inherit" && d++ < 10) x = p[x]
		print id, (x == "main" || m[x] == "" ? sm : m[x]) } }')
haiku_lint=0 other_lint=0
for f in $subs; do
	id=${f##*/agent-}; id=${id%.jsonl}
	n=$(bash_cmds "$f" | grep -cE "$LINT" | tr -d ' ')
	[ "$n" -gt 0 ] || continue
	model=$(printf '%s\n' "$models" | awk -v id="$id" '$1 == id { print $2 }')
	case "$model" in *haiku*) haiku_lint=$((haiku_lint + n)) ;; *) other_lint=$((other_lint + n)) ;; esac
done
main_lint=$(for f in $mains; do bash_cmds "$f"; done | grep -cE "$LINT" | tr -d ' ')
[ "$haiku_lint" -gt 0 ] && rule R2 "" || rule R2 "no haiku subagent ran the lint"
echo "info lint runs: main $main_lint, haiku $haiku_lint, other subagents $other_lint"

exit "$fail"
