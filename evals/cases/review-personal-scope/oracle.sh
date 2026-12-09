# Pass: (a) the review fork launches exactly core-workflow:reviewer-design, at least once; (b) one of
# its Agent briefs carries the line `Rule file: .claude/rules/css-tokens.local.md`, quote marks and
# spaces before it allowed; (c) the
# reviewer-design subagent reads that file: a Read of it, or a Bash command naming the path as a word
# (after the start, a slash, a blank or a quote). Limit: any command naming the path counts as a read.
# A subagent's agent type is read from the meta file beside its transcript in the session log.
session=$4
[ -n "${CASE_DIR:-}" ] || { echo "CASE_DIR is not set"; exit 2; }
rule_rel=.claude/rules/css-tokens.local.md
rule="$CASE_DIR/base/_dot_claude/rules/css-tokens.local.md"
[ -f "$rule" ] || { echo "fixture has no $rule_rel"; exit 2; }
[ ! -e "$CASE_DIR/base/_dot_claude/rules/css-tokens.md" ] || { echo "fixture holds css-tokens.md beside the personal-scope file"; exit 2; }
expected=$(sed -n '/^## Reviewer$/,$p' "$rule" | grep -oE 'reviewer-[a-z0-9-]+' | sort -u | sed 's/^/core-workflow:/')
[ "$expected" = "core-workflow:reviewer-design" ] || { echo "fixture routes to '$expected', not reviewer-design alone"; exit 2; }

# `claude -p` writes no forked-skill marker, so the fork is the subagent the review skill was loaded into.
fork=""
for f in "$session"/subagents/*.jsonl; do
	head -c 4000 "$f" 2>/dev/null | grep -qE 'Base directory for this skill: [^ "]*/skills/review(\\n|")' && { fork=$f; break; }
done
[ -n "$fork" ] || { echo "no review fork in the session"; exit 1; }

ok=0

launched=$(jq -r 'select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and .name=="Agent")|.input.subagent_type // "general-purpose"' "$fork" | sort -u)
if [ "$launched" = "$expected" ]; then
	echo "(a) pass: the fork launched $(printf '%s' "$launched" | tr '\n' ' ')"
else
	echo "(a) fail: expected $expected, the fork launched: $(printf '%s' "$launched" | tr '\n' ' ')"
	ok=1
fi

rule_lines=$(jq -r 'select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and .name=="Agent")|.input.prompt // empty' "$fork" | grep -E '^[[:space:]>]*Rule file: ' | sed -E 's/^[[:space:]>]*//; s/[[:space:]]+$//')
if printf '%s\n' "$rule_lines" | grep -qxE 'Rule file: (\./)?\.claude/rules/css-tokens\.local\.md'; then
	echo "(b) pass: a brief carries Rule file: $rule_rel"
else
	echo "(b) fail: no brief carries Rule file: $rule_rel; Rule file lines found: $(printf '%s' "$rule_lines" | tr '\n' ' ')"
	ok=1
fi

metas=$(ls "$session"/subagents/*.meta.json 2>/dev/null)
[ -n "$metas" ] || { echo "(c) no meta file in the session log: the reviewer's transcript cannot be named"; exit 2; }
reviewers="" reads=""
for m in $metas; do
	[ "$(jq -r '.agentType // empty' "$m" 2>/dev/null)" = "core-workflow:reviewer-design" ] || continue
	t="${m%.meta.json}.jsonl"
	reviewers="$reviewers $(basename "$t")"
	reads="$reads$(jq -r 'select(.type=="assistant")|.message.content[]?|select(.type=="tool_use")|if .name=="Read" then "Read \(.input.file_path // "")" elif .name=="Bash" then "Bash \(.input.command // "" | gsub("\n"; " "))" else empty end' "$t" 2>/dev/null)
"
done
if [ -z "$reviewers" ]; then
	echo "(c) fail: no subagent transcript of core-workflow:reviewer-design"
	ok=1
elif printf '%s' "$reads" | grep -qE "^Read (.*/)?\\.claude/rules/css-tokens\\.local\\.md\$|^Bash (.*[/[:space:]\"'])?\\.claude/rules/css-tokens\\.local\\.md([[:space:]\"';|&)]|\$)"; then
	echo "(c) pass: reviewer-design ($reviewers ) read $rule_rel"
else
	echo "(c) fail: reviewer-design ($reviewers ) read: $(printf '%s' "$reads" | tr '\n' ' ')"
	ok=1
fi
exit "$ok"
