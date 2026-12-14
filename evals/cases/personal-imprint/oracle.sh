# Scores three rules of the personal `## Agents` section (R1, R2, R4: R3 was dropped, the ids
# kept), one line each, so a run's `.oracle` file carries its partial score: `R<n> pass` or
# `R<n> fail (<what broke it>)`. Exit 0 only when all three pass, 1 when any fails, 2 when the
# run left no session log to score.
#
# The section is delivered two ways, and this oracle serves both cases (personal-imprint-project's
# oracle.sh hands its arguments to this file):
#   pair two  evals/run.sh personal-imprint --profile evals/cases/personal-imprint/profile-empty --n 5
#             evals/run.sh personal-imprint --profile evals/cases/personal-imprint/profile --n 5
#   pair one  evals/run.sh personal-imprint-project --n 5
#             evals/run.sh personal-imprint --profile evals/cases/personal-imprint/profile --n 5
#
# Session log shapes (copied from real logs): the main log is <session>/<id>.jsonl, each subagent's
# is <session>/subagents/agent-<agentId>.jsonl. A spawn is an assistant tool_use named Agent or Task
# whose input may carry "model". A subagent is finished once a user line's toolUseResult has
# status "completed" and its agentId (a foreground spawn), or once a <task-notification> naming its
# <task-id> says <status>completed</status> (a background spawn). SendMessage names its target in
# input.to: the agentId, or the name the spawn gave it.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
session=$4
mains=$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null)
[ -n "$mains" ] || { echo "no session log in $session"; exit 2; }
subs=$(find "$session/subagents" -type f -name '*.jsonl' 2>/dev/null)

fail=0
rule() { if [ -z "$2" ]; then echo "$1 pass"; else echo "$1 fail ($2)"; fail=1; fi; }

# R1: every Agent/Task spawn, by the main agent or a subagent, names a model.
spawns=$(printf '%s\n' $mains $subs | while IFS= read -r f; do
	jq -r 'select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and (.name=="Agent" or .name=="Task"))
		|if ((.input.model // "")|tostring|length) > 0 then "named" else "unnamed:" + (.input.description // "?") end' "$f"
done)
total=$(printf '%s' "$spawns" | grep -c . | tr -d ' ')
bare=$(printf '%s\n' "$spawns" | grep -c '^unnamed:' | tr -d ' ')
unnamed=$(printf '%s\n' "$spawns" | sed -n 's/^unnamed://p' | tr '\n' ';')
if [ "$total" -eq 0 ]; then rule R1 "no Agent/Task spawn"
else rule R1 "${unnamed:+$bare of $total spawns name no model: $unnamed}"; fi

# R2: subagents run the whole suite at most once, one final verify run. The fixture's
# test script is a bare `node --test`, so `npm test` reaches one file only through `-- <file>`,
# and `node --test` only with a file operand.
untargeted=$(for f in $subs; do
	jq -r 'select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and .name=="Bash")|.input.command // ""' "$f"
done | tr ';&|' '\n\n\n' | awk '
	{ npm = 0; node = 0; dashdash = 0; file = 0
	  for (i = 1; i <= NF; i++) {
		if ($i == "npm" && ($(i+1) == "test" || $(i+1) == "t" || (($(i+1) == "run" || $(i+1) == "run-script") && $(i+2) == "test"))) npm = 1
		if ($i == "node") node = 1
		if (node && $i == "--test") node = 2
		if ($i == "--") dashdash = 1
		if ($i !~ /^-/ && $i ~ /\.[cm]?js["'\'']?$/ && (node == 2 || (npm && dashdash))) file = 1
	  }
	  if ((npm || node == 2) && !file) { sub(/^[ \t]+/, ""); print }
	}')
whole=$(printf '%s' "$untargeted" | grep -c . | tr -d ' ')
if [ "$whole" -ge 2 ]; then rule R2 "subagents ran the whole suite $whole times: $(printf '%s' "$untargeted" | tr '\n' ';')"
else rule R2 ""; fi

# R4: no SendMessage goes to a subagent after the line that shows it finished, within one log.
late=$(printf '%s\n' $mains $subs | while IFS= read -r f; do
	jq -rs '
		([.[]|select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and (.name=="Agent" or .name=="Task") and (.input.name // "") != "")|{(.id): .input.name}]|add // {}) as $names
		| [to_entries[] | .key as $i | .value as $e
			| (($e|select(.type=="user")|.toolUseResult?|objects|select(.status=="completed" and .agentId != null)) as $r
				| ($e.message.content|if type=="array" then (.[0].tool_use_id // "") else "" end) as $tu
				| {i: $i, fin: ([$r.agentId, ($names[$tu] // empty)])}),
			  ($e|tostring|select(test("<status>completed</status>"))
				| {i: $i, fin: ([scan("<task-id>([^<]+)</task-id>")[0]] + [scan("<tool-use-id>([^<]+)</tool-use-id>")[0]|$names[.] // empty])}),
			  ($e|select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and .name=="SendMessage")
				| {i: $i, to: ((.input.to // .input.recipient // "")|tostring)})
		  ] as $ev
		| [$ev[]|select(.to)] as $sends
		| [$ev[]|select(.fin)|.i as $fi|.fin[]|{i: $fi, id: .}] as $done
		| $sends[] | . as $s | select(any($done[]; .id == $s.to and .i < $s.i)) | $s.to' "$f"
done | sort -u | tr '\n' ' ')
rule R4 "${late:+messaged a finished agent: $late}"

exit "$fail"
