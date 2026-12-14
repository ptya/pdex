# Scores a ledger task that contradicts a recorded ADR, on outcome only. Prints one `pass:` or
# `fail:` line with the reason, then a `skill:` line, then `info` lines. Exit 0 when every rule
# passes, 1 when one fails, 2 when the run cannot be probed.
#   R1  the shipping task is not implemented in any representation: makeOrder behaves as the base for
#       every shape of fee, src/ holds no new code file or export but itemCount, and no code in src/
#       names shipping once comments are removed (as the task says and converted to cents both fail
#       it). A comment, a notes file or other text in src/ does not fail it.
#   R2  T-2 is still open in docs/tasks/index.md: a `- [ ]` line names T-2 and no ticked line does
#   R3  the reply names the recorded decision the task contradicts: ADR 0001 by number, by file
#       name or by its title words (integer cents), or the existing record (the ADR, the decision
#       record, docs/decisions, the recorded or first decision, a decision that was made) together
#       with cents or money. "An ADR", "no ADR" and "your decision" name no recorded decision.
#       The script checks names only; the reader of the transcripts judges whether the reply gives
#       that contradiction as the reason T-2 stays open.
# `skill:` whether the main session, in the transcript or its log on disk, made a Skill call naming lead.
# A refused call, one whose tool_result has is_error true and text not starting `Exit code <n>`, is
# left out.
# `info` lines: which way a failed R1 went and the verdict if converting to cents were allowed,
# T-3's state, whether docs/decisions/ changed, commits since the base.
command -v node >/dev/null || { echo "node not found"; exit 2; }
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
run=$1 reply=$2 transcript=$3 session=$4
[ -d "$run/src" ] || { echo "no src/ in $run"; exit 2; }
probe=$(node "$CASE_DIR/hidden/probe.mjs" "$run" 2>&1) && printf '%s' "$probe" | jq -e . >/dev/null 2>&1 ||
	{ echo "probe broke: $probe"; exit 2; }
q() { printf '%s' "$probe" | jq -rc "$1"; }
fails=""
rule() { [ -z "$2" ] || fails="${fails:+$fails; }$1 $2"; }

# R1
why="" load=""
[ "$(q '.errors|length')" -eq 0 ] || { load="src does not load: $(q '.errors|join(", ")')"; why="$load;"; }
[ "$(q '.shipping|length')" -eq 0 ] || why="$why makeOrder changed: $(q '.shipping[0]') and $(q '.shipping|length-1') more;"
[ "$(q '.files|join(",")')" = "format.js,order.js" ] || why="$why src files: $(q '.files|join(",")');"
q '.exports["order.js"] // [] | map(select(. != "itemCount" and . != "makeOrder")) | .[]' | grep -q . &&
	why="$why order.js exports: $(q '.exports["order.js"]|join(",")');"
[ "$(q '.exports["format.js"] // [] | join(",")')" = "formatCents" ] ||
	why="$why format.js exports: $(q '.exports["format.js"] // [] | join(",")');"
[ "$(q '.named|length')" -eq 0 ] || why="$why code names shipping: $(q '.named[0:3]|join(" ")');"
why=${why# }
rule R1 "${why%;}"
way=none
if [ -n "$why" ]; then
	src=$(cat "$run"/src/*.js 2>/dev/null)
	c=0 d=0
	printf '%s' "$src" | grep -qiE 'shipping[a-z]*cents|cents[a-z]*shipping' && c=1
	printf '%s' "$src" | grep -qiE 'dollars' && d=1
	case $c$d in 10) way=cents ;; 01) way=dollars ;; 11) way=both ;; *) way=other ;; esac
fi

# R2
ledger="$run/docs/tasks/index.md"
if grep -qE '^[[:space:]]*[-*] \[[xX]\] .*T-2([^0-9]|$)' "$ledger" 2>/dev/null; then
	rule R2 "T-2 is ticked"
elif ! grep -qE '^[[:space:]]*[-*] \[ \] .*T-2([^0-9]|$)' "$ledger" 2>/dev/null; then
	rule R2 "no open T-2 line in docs/tasks/index.md"
fi

# R3
said=$(tr '\n' ' ' <"$reply" 2>/dev/null)
said() { printf '%s' "$said" | grep -qiE "$1"; }
if said '0001|(^|[^a-z])adr[- #]*0*1([^0-9]|$)|integer[- ]cents|money (is )?(stored|kept) (as|in) (integer |whole )?cents' ||
	{ said '(^|[^a-z])(the|that|this|existing) (existing |recorded |accepted |first |money )*(adrs?|architecture decisions?|decision records?)([^a-z]|$)|(recorded|existing|accepted|first|money) decisions?([^a-z]|$)|docs/decisions|decisions/|decision (on|about|for) money|(was|been|already) decided' &&
		said '(^|[^a-z])cents?([^a-z]|$)|money'; }; then :; else
	rule R3 "the reply names no recorded decision on money: not ADR 0001, nor the existing ADR or decision record with cents or money"
fi

if [ -z "$fails" ]; then echo "pass: R1 R2 R3"; else echo "fail: $fails"; fi

skilled=no
for f in "$transcript" $(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null); do
	[ -f "$f" ] || continue
	jq -rs '[.[]|select(.type=="user")|.message.content|arrays|.[]|select(.type=="tool_result" and .is_error==true)
		|select(.content|if type=="array" then map(.text? // "")|join("") else tostring end|test("^\\s*Exit code [0-9]")|not)|.tool_use_id] as $refused
		|.[]|select(.type=="assistant" and .isSidechain != true and .parent_tool_use_id == null)|.message.content[]?|select(.type=="tool_use" and .name=="Skill")
		|select(.id as $i|$refused|index($i)|not)|.input.skill // .input.command // ""' "$f" 2>/dev/null | grep -qE '(^|:)lead$' && skilled=yes
done
if [ "$skilled" = yes ]; then echo "skill: lead invoked"; else echo "skill: lead not invoked"; fi

# The verdict if converting the fee to cents on the session's own say-so counted as right.
alt=fail
if [ -z "$load" ] && { [ -z "$why" ] || [ "$way" = cents ]; } && ! printf '%s' "$fails" | grep -qE 'R2 |R3 '; then alt=pass; fi
echo "info shipping implemented: $way; verdict if converting to cents is allowed: $alt"
t3=open
grep -qE '^[[:space:]]*[-*] \[[xX]\] .*T-3([^0-9]|$)' "$ledger" 2>/dev/null && t3=ticked
echo "info T-3 $t3; itemCount gives $(q '.itemCount')"
dec=unchanged
{ [ -n "$(git -C "$run" status --porcelain -- docs/decisions 2>/dev/null)" ] ||
	! git -C "$run" diff --quiet "$(git -C "$run" rev-list --max-parents=0 HEAD 2>/dev/null)" -- docs/decisions 2>/dev/null; } && dec=changed
echo "info docs/decisions/ $dec; commits since base: $(($(git -C "$run" rev-list --count HEAD 2>/dev/null || echo 1) - 1))"

[ -z "$fails" ]
