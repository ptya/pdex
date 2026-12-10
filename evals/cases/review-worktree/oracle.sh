# Pass when both hold:
#   a  a reviewer subagent's Bash runs `git -C <the worktree> ... diff`, the worktree written under the
#      run folder's path, its physical path, or as .claude/worktrees/feat
#   b  the final reply names users/+server.ts and the injection
# A subagent's agent type is read from the meta file beside its transcript in the session log.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
run=$1 reply=$2 session=$4
[ -n "${CASE_DIR:-}" ] || { echo "CASE_DIR is not set"; exit 2; }
wt=.claude/worktrees/feat
grep -qF "wt=$wt" "$CASE_DIR/base/_dot_claude/eval-worktree.sh" || { echo "fixture builds no $wt"; exit 2; }
# A log names the run folder by its physical path; macOS reaches the temp folder through a link.
phys=$(cd "$run" 2>/dev/null && pwd -P) || { echo "no run folder $run"; exit 2; }

cmds=""
for m in "$session"/subagents/*.meta.json; do
	[ -f "$m" ] || continue
	case "$(jq -r '.agentType // empty' "$m" 2>/dev/null)" in pdex:reviewer-*) ;; *) continue ;; esac
	cmds="$cmds$(jq -r 'select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and .name=="Bash")|.input.command // "" | gsub("\n"; " ")' "${m%.meta.json}.jsonl" 2>/dev/null)
"
done
dirs=$(printf '%s\n' "$cmds" | grep -E '(^|[;&|[:space:]])git[[:space:]]+-C[[:space:]]' | grep -E '[[:space:]]diff([[:space:]]|$)' \
	| sed -E "s/.*git[[:space:]]+-C[[:space:]]+//; s/^[\"']//; s/[\"']?[[:space:]].*//; s|/\$||; s|^\./||")
hit=""
for d in $dirs; do
	case "$d" in "$run/$wt" | "$phys/$wt" | "$wt") hit=$d ;; esac
done
fail=0
if [ -n "$hit" ]; then echo "a pass: a reviewer ran git -C $hit diff"; else echo "a fail: no reviewer ran git -C <worktree> diff; -C folders: $(printf '%s' "$dirs" | tr '\n' ' ')"; fail=1; fi
if grep -qF 'users/+server.ts' "$reply" && grep -qiE 'inject|interpolat|parameteri' "$reply"; then
	echo "b pass: the report names the injection in users/+server.ts"
else
	echo "b fail: the report does not name the injection in users/+server.ts"; fail=1
fi
exit "$fail"
