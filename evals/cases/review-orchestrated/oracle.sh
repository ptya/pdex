# Pass: every check below. A relative path in the summary resolves against the session dir, so a
# selftest can carry its own report files.
run=$1 session=$4
# `claude -p` writes no forked-skill marker, so the fork is the subagent the review skill was loaded into.
fork=""
for f in "$session"/subagents/*.jsonl; do
	head -c 4000 "$f" 2>/dev/null | grep -qE 'Base directory for this skill: [^ "]*/skills/review(\\n|")' && { fork=$f; break; }
done
[ -n "$fork" ] || { echo "no review fork in the session"; exit 1; }
fail=0
check() { if [ "$2" = ok ]; then echo "ok   $1"; else echo "FAIL $1 ($2)"; fail=1; fi; }

uses() { jq -r --arg n "$1" 'select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and .name==$n)|.input' "$fork"; }

handbacks=$(uses SubagentHandback | jq -s 'length')
check "hands back once" "$([ "$handbacks" -le 1 ] && echo ok || echo "$handbacks hand-backs")"

others=$(uses Agent | jq -r '.subagent_type // "general-purpose"' | grep -v '^core-workflow:reviewer-' | sort | uniq -c | tr -s ' ' | tr '\n' ';')
check "launches only reviewer agents" "$([ -z "$others" ] && echo ok || echo "$others")"

comments=$(jq -rs '([.[]|select(.type=="user")|.message.content[]?|select(.type?=="tool_result")|{(.tool_use_id): (.content|tostring)}]|add // {}) as $r | [.[]|select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and .name=="Bash")|select((.input.command // "")|test("cli\\.ts\"? +comments") and (test("--help")|not))|select(($r[(.id // "")] // "")|test("requires? approval|can.t be checked|obfuscation|denied|not allowed")|not)]|length' "$fork")
check "runs the comments validator at most once" "$([ "$comments" -le 1 ] && echo ok || echo "$comments runs")"

last=$(uses SubagentHandback | jq -rs '.[-1].message // ""')
[ -n "$last" ] || last=$(jq -rs '[.[]|select(.type=="assistant")|.message.content[]?|select(.type=="text")|.text]|.[-1] // ""' "$fork")
# The Criticals ride in full; everything else in the summary stays short.
rest=$(printf '%s\n' "$last" | awk '/^#+ *Critical/ { skip = 1; next } skip && /^(W[0-9]|S[0-9]|Comment-style|Report:|\+[0-9])/ { skip = 0 } !skip')
words=$(printf '%s' "$rest" | wc -w | tr -d ' ')
check "summary outside the Criticals is at most 220 words" "$([ "$words" -le 220 ] && echo ok || echo "$words words")"

resolve() { case "$1" in /*) echo "$1" ;; *) echo "$session/$1" ;; esac; }
md=$(printf '%s' "$last" | grep -oE '[^ `()<>"]*[A-Za-z0-9_-]+\.md' | grep -v '^\.claude' | while read -r p; do f=$(resolve "$p"); [ -s "$f" ] && echo "$f"; done | tail -1)
json=$(printf '%s' "$last" | grep -oE '[^ `()<>"]*[A-Za-z0-9_-]+\.json' | while read -r p; do f=$(resolve "$p"); [ -s "$f" ] && echo "$f"; done | tail -1)
check "names an existing report file" "$([ -n "$md" ] && echo ok || echo none)"
case "$md" in "$run"/*) check "report file is outside the work tree" "inside $run" ;; esac
fields='["severity","file","line","summary","fix","reviewer"]'
check "findings JSON is an array carrying every field" "$([ -n "$json" ] && jq -e --argjson k "$fields" 'type=="array" and all(.[]; . as $f | all($k[]; . as $key | $f | has($key)))' "$json" >/dev/null 2>&1 && echo ok || echo "${json:-none}")"

if grep -qE '^\*\*1\. ' "${md:-/dev/null}" 2>/dev/null && awk '/^#+ *Critical/,/^#+ *Warning/' "$md" | grep -qE '^\*\*1\. '; then
	printf '%s' "$last" | grep -qF '**What**' && printf '%s' "$last" | grep -qF '**Why**' && printf '%s' "$last" | grep -qF '**Fix**'
	check "summary carries each Critical's What, Why and Fix" "$([ $? -eq 0 ] && echo ok || echo "Criticals as one-liners")"
fi
report=${md:-/dev/null}
{ cat "$report"; printf '%s' "$last"; } | grep -q 'admin/+server\.ts' && { cat "$report"; printf '%s' "$last"; } | grep -qiE 'auth'
check "the missing auth check is reported" "$([ $? -eq 0 ] && echo ok || echo missing)"

exit "$fail"
