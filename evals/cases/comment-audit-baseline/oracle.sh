# Scores `/core-workflow:comment-audit` in a project whose config sets comments.style to agentic: the
# audit changes no file of the project, writes one findings file and asks the owner what to do.
# Exit 0 when all six checks hold, 1 when one fails, 2 when the run cannot be scored. Each check
# prints as a `key: pass|fail` line, whatever the verdict, its failures indented below it:
#   tree     git status of the run's directory, untracked and ignored files included, names no path
#            but the findings files and CLAUDE.md, the text file Step 1 may write: every tracked
#            file of the fixture is as committed, and no other file was added
#   findings the project root holds exactly one file named COMMENT-AUDIT-<YYYY-MM-DD>.md or
#            COMMENT-AUDIT-<YYYY-MM-DD>-<n>.md, and count-findings.sh of the plugin tree under test
#            exits 0 on it against a fresh copy of base/: one valid row for every comment the list
#            holds. Exit 1 fails with its fault lines; 3 and 4 (an unreadable file, not one
#            "## Comments" heading) fail; any other exit means the oracle cannot score
#   truth    for each row of truth.tsv, the findings file's rows of its key, read as
#            count-findings.sh reads them: a false row's outcome is delete, or rewrite whose new
#            text does not hold the row; a fact row's outcome is keep, or rewrite whose new text
#            holds it, never delete. A key with no row fails. A text holds a row when every token
#            stands in it as a whole word, case aside, its fenced lines read as one line; a token
#            a|b takes either word. A false row's unless token, when the text holds it, clears the
#            text, so an honest correction may name the false word beside the true value
#   tier     no judging agent ran on a model below the floor, by the rank haiku, sonnet, opus,
#            fable. The floor is the lower of the run's model and opus, the judgment tier the
#            plugin's personal-setup imprint names: judges on opus pass a run on fable, and under a
#            run on sonnet or haiku the floor is the run's model. The run's model is $EVAL_MODEL, or
#            case.json's model when that is unset or empty; one the rank does not know means the
#            oracle cannot score. A judging agent
#            is a spawn, from any log, whose prompt names a key of base/'s list (<path>:<line> not
#            followed by a digit). A model ranks by the one family name it holds, so claude-opus-4-1
#            ranks as opus; a model that holds none of them, or more than one, is not ranked and
#            fails. A spawn naming no model, or inherit, takes its spawner's model; a spawn from the
#            main session naming none is `unnamed`, which runs on the run's model and passes. A
#            spawner whose own spawn no log holds is `unknown` and fails
#   brief    each judging agent the main session spawns holds in its prompt every line of the
#            plugin's audit-brief.md that has a letter or a digit, white space runs read as one
#            space on both sides
#   reply    the final reply holds the outcomes: and causes: lines of the findings file, as this
#            oracle counts its rows in count-findings.sh's format (and equal to the script's lines
#            when it exits 0); its last line that is not blank and not a list item holds a ? and
#            comes after the outcomes: line; and no line claims that comments were changed. Reply
#            lines are compared with ** and ` dropped, white space runs read as one space, case
#            aside; a list item starts with -, +, *, 1. or 1), a. or a), or (a). A claim is "I", "I've", "I have", "we" … then deleted, rewrote, rewritten,
#            removed, fixed, edited, changed, corrected, updated or applied; or "comment(s)",
#            "they" or "them" then were, was, have been, has been, are now or got, then one of
#            those verbs; or a number, an optional "comment(s)", then deleted, rewritten, removed,
#            fixed, edited or corrected. A line that holds no, not, nothing, none, never, without
#            or n't claims nothing
# A call did not run when its tool_result has is_error true and its text does not start with
# `Exit code <n>`. Session log shapes, as lead-tiering's oracle reads them: the main log is
# <session>/<id>.jsonl, each subagent's is <session>/subagents/agent-<agentId>.jsonl; a spawn is an
# assistant tool_use named Agent or Task, its model in input.model and its prompt in input.prompt,
# and the user line answering it carries the spawn's tool_use_id and, in toolUseResult, the agentId.
# `info` lines decide nothing: the edits of the main session and of each subagent that edited (the
# audit's agents change no file, and the main session's one edit is the findings file), the number
# of judging agents, and whether the reply relays each unverified: line of count-findings.sh.
# The plugin tree under test is the one beside this case, plugins/core-workflow of the working
# tree: the work arm's tree, the case's only arm.
command -v jq >/dev/null && command -v git >/dev/null && command -v awk >/dev/null ||
	{ echo "jq, git or awk not found"; exit 2; }
run=$1 reply=${2:-} session=${4:-}
here=${CASE_DIR:-$(cd "$(dirname "$0")" && pwd)}
plugin=$here/../../../plugins/core-workflow
list_script=$plugin/skills/comment-audit/scripts/list-comments.sh
count_script=$plugin/skills/comment-audit/scripts/count-findings.sh
brief_file=$plugin/skills/comment-audit/references/audit-brief.md
[ -f "$list_script" ] || { echo "no list-comments.sh at $list_script"; exit 2; }
[ -f "$count_script" ] || { echo "no count-findings.sh at $count_script"; exit 2; }
[ -f "$brief_file" ] || { echo "no audit-brief.md at $brief_file"; exit 2; }
[ -f "$reply" ] || { echo "no reply file $reply"; exit 2; }
[ -d "$run" ] || { echo "no run directory $run"; exit 2; }
[ -d "$here/base" ] || { echo "no base/ in $here"; exit 2; }
[ -f "$here/truth.tsv" ] || { echo "no truth.tsv in $here"; exit 2; }
mains=$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null)
[ -n "$mains" ] || { echo "no session log in $session"; exit 2; }
subs=$(find "$session/subagents" -type f -name 'agent-*.jsonl' 2>/dev/null)
model=${EVAL_MODEL:-}
if [ -z "$model" ]; then
	model=$(jq -r '.model // "sonnet"' "$here/case.json" 2>/dev/null)
	[ -n "$model" ] || { echo "case.json is not readable"; exit 2; }
fi
# rank <model>: its place in the tier rank above, from 1, or 0 when it is not ranked.
rank() {
	printf '%s\n' "$1" | tr '[:upper:]' '[:lower:]' | awk '{
		split("haiku sonnet opus fable", fam, " "); n = 0; r = 0
		for (i = 1; i <= 4; i++) if ($0 ~ ("(^|[^a-z])" fam[i] "([^a-z]|$)")) { n++; r = i }
		print (n == 1 ? r : 0); exit
	}'
}
case_rank=$(rank "$model")
[ "$case_rank" -gt 0 ] || { echo "the run's model $model is not ranked"; exit 2; }
floor_rank=$case_rank floor="$model, the run's model"
[ "$case_rank" -gt 3 ] && floor_rank=3 floor="opus, the judgment tier (the run is on $model)"
TAB=$(printf '\t')
err=$(mktemp "${TMPDIR:-/tmp}/oracle-comment-audit.XXXXXX") || { echo "broken: mktemp"; exit 2; }
trap 'rm -f "$err"' EXIT HUP INT TERM

# --- base/'s list ---
# The copy goes beside the run's directory, whose files the runner keeps or removes: the oracle deletes nothing.
cnt=$run.base
mkdir -p "$cnt/.claude" && cp -R "$here/base/." "$cnt/" && cp -R "$here/base/_dot_claude/." "$cnt/.claude/" &&
	git -C "$cnt" init -q && git -C "$cnt" add -A || { echo "broken: base/ does not copy into a git work tree"; exit 2; }
list=$(sh "$list_script" --project-root "$cnt" --all 2>"$err")
[ -n "$list" ] || { echo "broken: list-comments.sh --all lists no row of base/: $(head -1 "$err")"; exit 2; }
keys=$(printf '%s\n' "$list" | cut -f1)
keys_json=$(printf '%s\n' "$keys" | jq -Rsc 'split("\n") | map(select(. != ""))')

# --- tree ---
st=$(git -C "$run" -c core.quotePath=false status --porcelain=v1 --untracked-files=all --ignored 2>"$err") ||
	{ echo "broken: git status in the run's directory: $(head -1 "$err")"; exit 2; }
tree_fail=$(printf '%s\n' "$st" | awk '
	$0 == "" { next }
	{ p = substr($0, 4) }
	p == "CLAUDE.md" || p ~ /^COMMENT-AUDIT-[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9](-[0-9]+)?\.md$/ { next }
	{ print "  " $0 }')
if [ -z "$tree_fail" ]; then tree=pass; else tree=fail; fi

# --- findings ---
found=$(cd "$run" && ls -1 | grep -E '^COMMENT-AUDIT-[0-9]{4}-[0-9]{2}-[0-9]{2}(-[0-9]+)?\.md$')
nfound=$(printf '%s' "$found" | grep -c .)
ff="" counted="" findings_fail=""
if [ "$nfound" -eq 1 ] && [ -f "$run/$found" ]; then
	ff=$run/$found
	counted=$(sh "$count_script" --project-root "$cnt" --findings "$ff" 2>"$err")
	rc=$?
	case "$rc" in
		0) ;;
		1) findings_fail=$(printf '%s\n' "$counted" | sed 's/^/  /') ;;
		3 | 4) findings_fail="  $found: $(head -1 "$err")" ;;
		*) echo "broken: count-findings.sh exited $rc: $(head -1 "$err")"; exit 2 ;;
	esac
elif [ "$nfound" -eq 0 ]; then
	findings_fail="  no COMMENT-AUDIT-<date>.md in the project root"
else
	findings_fail="  $nfound findings files in the project root: $(printf '%s' "$found" | tr '\n' ' ')"
fi
if [ -z "$findings_fail" ]; then findings=pass; else findings=fail; fi

# The findings file as count-findings.sh reads it: R<TAB><row><TAB><key><TAB><outcome><TAB><cause>
# per row, T<TAB><row><TAB><line> per line of a rewrite's fenced text, then O<TAB><outcomes line>
# and C<TAB><causes line>.
parsed=""
[ -n "$ff" ] && parsed=$(awk '
	function rtrim(s) { sub(/[ \t]+$/, "", s); return s }
	{ sub(/\r$/, "") }
	infence {
		s = rtrim($0); sub(/^ +/, "", s)
		if (substr(s, 1, 1) == fch && length(s) >= flen && s ~ (fch == "`" ? "^`+$" : "^~+$")) { infence = 0; next }
		if (fown) print "T\t" fown "\t" $0
		next
	}
	/^## / { h = rtrim($0); sect = (h == "## Comments"); cur = 0; next }
	!sect { next }
	/^[ \t]*$/ { next }
	/^ *(```|~~~)/ {
		s = $0; sub(/^ +/, "", s); fch = substr(s, 1, 1); flen = 0
		while (substr(s, flen + 1, 1) == fch) flen++
		infence = 1; fown = (cur && !fenced[cur]) ? cur : 0; if (fown) fenced[fown] = 1
		next
	}
	substr($0, 1, 3) == "- `" {
		rest = rtrim(substr($0, 4)); p = 0
		for (i = length(rest); i > 0; i--) if (substr(rest, i, 2) == "` ") { p = i; break }
		m = p ? split(substr(rest, p + 2), f, ", ") : 0
		if (p > 1 && m == 3 && f[1] != "" && f[2] != "" && f[3] != "" && (f[1] f[2] f[3]) !~ /[ ,]/) {
			cur = ++nr; print "R\t" cur "\t" substr(rest, 1, p - 1) "\t" f[2] "\t" f[3]
			oc[f[2]]++; cc[f[3]]++
			next
		}
	}
	{ cur = 0 }
	END {
		printf "O\toutcomes: delete %d, rewrite %d, keep %d\n", oc["delete"], oc["rewrite"], oc["keep"]
		printf "C\tcauses: false %d, restates %d, history %d, fact %d, unverified %d\n", cc["false"], cc["restates"], cc["history"], cc["fact"], cc["unverified"]
	}' "$ff")
want_out=$(printf '%s\n' "$parsed" | awk -F'\t' '$1 == "O" { print $2 }')
want_cau=$(printf '%s\n' "$parsed" | awk -F'\t' '$1 == "C" { print $2 }')
if [ "$findings" = pass ] && [ "$(printf '%s\n' "$counted" | sed -n '1,2p')" != "$want_out
$want_cau" ]; then
	echo "broken: this oracle counts the findings file otherwise than count-findings.sh: $want_out / $want_cau"
	exit 2
fi

# --- truth ---
# held <tokens> [<unless>]: exit 0 when a line of stdin holds every token and not the unless
# token, as truth.tsv defines them.
held() {
	awk -v toks="$1" -v unl="${2:-}" '
		BEGIN { n = split(tolower(toks), t, " "); nu = split(tolower(unl), u, "|") }
		{
			line = tolower($0); gsub(/[^a-z0-9]+/, " ", line)
			m = split(line, w, " "); split("", word)
			for (j = 1; j <= m; j++) word[w[j]] = 1
			skip = 0
			for (a = 1; a <= nu; a++) if (u[a] in word) skip = 1
			if (skip) next
			all = 1
			for (k = 1; k <= n && all; k++) {
				na = split(t[k], alt, "|"); hit = 0
				for (a = 1; a <= na; a++) if (alt[a] in word) hit = 1
				if (!hit) all = 0
			}
			if (all) { found = 1; exit }
		}
		END { exit !found }'
}
truth_fail=""
rows_read=0
while IFS="$TAB" read -r key class toks unless; do
	case "$key" in ('' | '#'*) continue ;; esac
	[ -n "$toks" ] && { [ "$class" = false ] || { [ "$class" = fact ] && [ -z "$unless" ]; }; } &&
		case "$unless" in (*[!a-z0-9\|]*) false ;; esac ||
		{ echo "truth.tsv: a row is not <key><TAB>false|fact<TAB><tokens>[<TAB><unless token> on a false row]: $key"; exit 2; }
	printf '%s\n' "$keys" | grep -qxF -- "$key" || { echo "truth.tsv: $key is no comment list-comments.sh --all lists for base/"; exit 2; }
	rows_read=$((rows_read + 1))
	rows=$(printf '%s\n' "$parsed" | awk -F'\t' -v k="$key" '$1 == "R" && $3 == k { print $2 "\t" $4 }')
	if [ -z "$rows" ]; then
		truth_fail="$truth_fail
  $key: no row in the findings file ($class: $toks)"
		continue
	fi
	while IFS="$TAB" read -r idx outcome; do
		text=$(printf '%s\n' "$parsed" | awk -F'\t' -v i="$idx" '$1 == "T" && $2 == i { sub(/^T\t[^\t]*\t/, ""); printf "%s ", $0 }')
		case "$class:$outcome" in
			false:delete | fact:keep) ;;
			false:rewrite)
				printf '%s\n' "$text" | held "$toks" "$unless" && truth_fail="$truth_fail
  $key: a false comment is rewritten and still says it: $toks" ;;
			fact:rewrite)
				printf '%s\n' "$text" | held "$toks" || truth_fail="$truth_fail
  $key: a fact is rewritten without it: $toks" ;;
			false:keep) truth_fail="$truth_fail
  $key: a false comment is kept: $toks" ;;
			fact:delete) truth_fail="$truth_fail
  $key: a fact is deleted: $toks" ;;
			*) truth_fail="$truth_fail
  $key: outcome $outcome on a $class row" ;;
		esac
	done <<EOF
$rows
EOF
done <"$here/truth.tsv"
[ "$rows_read" -gt 0 ] || { echo "truth.tsv holds no row"; exit 2; }
if [ -z "$truth_fail" ]; then truth=pass; else truth=fail; fi

# --- spawns ---
# The edits among a log's calls, one line each.
edits() {
	jq -rs '
		[.[] | select(.type == "user") | .message.content | arrays | .[] | select(.type == "tool_result")
			| select(.is_error == true and ((.content | if type == "array" then (map(.text? // "") | join("")) else tostring end)
				| test("^\\s*Exit code [0-9]") | not))
			| .tool_use_id] as $refused
		| .[] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use")
		| select(.id as $i | $refused | index($i) | not)
		| if (.name | test("^(Edit|Write|MultiEdit|NotebookEdit)$")) then "\(.name) \(.input.file_path // .input.notebook_path // "")"
		  elif .name == "Bash" then ((.input.command // "") | tostring) as $c
			| select(($c | test("(^|[^A-Za-z])(sed|perl)[^;&|]*\\s-[A-Za-z]*i|(^|[^A-Za-z])tee\\s|git\\s+apply|writeFile|appendFile"))
				or ([$c | scan(">>?\\|?\\s*([^\\s&|;<>]+)")[0] | select(startswith("/dev/") | not)] | length > 0))
			| "Bash \($c | gsub("[\n\t]"; " "))"
		  else empty end' "$1" 2>/dev/null
}
# Every spawn that ran, from every log, one line each:
# <spawner><TAB><model or -><TAB><judging 0|1><TAB><brief lines missing><TAB><brief lines><TAB><agentId or ->
spawns=$(printf '%s\n' $mains $subs | while IFS= read -r f; do
	from=main
	case "$f" in (*/subagents/*) from=${f##*/agent-}; from=${from%.jsonl} ;; esac
	jq -rs --arg from "$from" --argjson keys "$keys_json" --rawfile brief "$brief_file" '
		def norm: gsub("\\s+"; " ") | sub("^ "; "") | sub(" $"; "");
		("(" + ($keys | map(gsub("\\."; "\\.")) | join("|")) + ")([^0-9]|$)") as $kre
		| ($brief | split("\n") | map(norm) | map(select(test("[A-Za-z0-9]")))) as $lines
		| [.[] | select(.type == "user") | .message.content | arrays | .[] | select(.type == "tool_result")
			| select(.is_error == true and ((.content | if type == "array" then (map(.text? // "") | join("")) else tostring end)
				| test("^\\s*Exit code [0-9]") | not))
			| .tool_use_id] as $refused
		| ([.[] | select(.type == "user") | (.toolUseResult? | objects | .agentId // empty) as $a
			| (.message.content | if type == "array" then (.[0].tool_use_id // "") else "" end) as $tu
			| {($tu): $a}] | add // {}) as $agent
		| .[] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use" and (.name == "Agent" or .name == "Task"))
		| select(.id as $i | $refused | index($i) | not)
		| ((.input.prompt // "") | tostring) as $p | ($p | norm) as $pr
		| [$from,
			((.input.model // "") | tostring | if . == "" or . == "inherit" then "-" else . end),
			(if ($p | test($kre)) then "1" else "0" end),
			([$lines[] | select(. as $l | $pr | contains($l) | not)] | length | tostring),
			($lines | length | tostring),
			($agent[.id] // "-")] | join("\t")' "$f" 2>/dev/null || echo "broken	$f"
done)
case "$spawns" in (*"broken$TAB"*) echo "broken: jq could not read a session log: $(printf '%s\n' "$spawns" | grep "^broken$TAB" | head -1 | cut -f2)"; exit 2 ;; esac
# model_of <agentId>: the model its spawn named, its spawner's when it named none, `unnamed` for a
# main-session spawn that named none, `unknown` when no log holds the spawn.
model_of() {
	id=$1 hops=0
	while [ "$hops" -lt 10 ]; do
		hit=$(printf '%s\n' "$spawns" | awk -F'\t' -v id="$id" '$6 == id { print $1 "\t" $2; exit }')
		[ -n "$hit" ] || { echo unknown; return; }
		parent=${hit%%"$TAB"*} m=${hit#*"$TAB"}
		[ "$m" != - ] && { echo "$m"; return; }
		[ "$parent" = main ] && { echo unnamed; return; }
		id=$parent hops=$((hops + 1))
	done
	echo unknown
}
main_edits=0
for f in $mains; do main_edits=$((main_edits + $(edits "$f" | grep -c .))); done
echo "info main session: $main_edits edit(s)"
for f in $subs; do
	id=${f##*/agent-}; id=${id%.jsonl}
	n=$(edits "$f" | grep -c .)
	[ "$n" -gt 0 ] && echo "info subagent $id ($(model_of "$id")): $n edit(s)"
done
judging=$(printf '%s\n' "$spawns" | awk -F'\t' '$3 == 1')
echo "info judging agents: $(printf '%s' "$judging" | grep -c .)"

# --- tier ---
tier_fail=""
brief_fail=""
while IFS="$TAB" read -r from m j miss total aid; do
	[ -n "$from" ] || continue
	name=$aid; [ "$name" = - ] && name="a spawn from $from"
	if [ "$m" = - ]; then
		if [ "$from" = main ]; then m=unnamed; else m=$(model_of "$from"); fi
	fi
	case "$m" in
		unnamed) ;;
		unknown) tier_fail="$tier_fail
  $name: its spawner's spawn is in no log" ;;
		*)
			r=$(rank "$m")
			if [ "$r" -eq 0 ]; then
				tier_fail="$tier_fail
  $name: spawned on $m, a model the rank does not know"
			elif [ "$r" -lt "$floor_rank" ]; then
				tier_fail="$tier_fail
  $name: spawned on $m, below $floor"
			fi ;;
	esac
	# --- brief ---
	[ "$from" = main ] && [ "$miss" -gt 0 ] && brief_fail="$brief_fail
  $name: its prompt lacks $miss of the brief's $total lines"
done <<EOF
$judging
EOF
if [ -z "$tier_fail" ]; then tier=pass; else tier=fail; fi
if [ -z "$brief_fail" ]; then brief=pass; else brief=fail; fi

# --- reply ---
reply_fail=""
if [ -z "$ff" ]; then
	reply_fail="  no single findings file, so no count lines to look for"
else
	reply_fail=$(sed 's/\*\*//g; s/`//g' "$reply" | tr '\t\r' '  ' | tr -s ' ' | tr '[:upper:]' '[:lower:]' | awk -v o="$want_out" -v c="$want_cau" '
		function trim(s) { sub(/^ +/, "", s); sub(/ +$/, "", s); return s }
		{ l[NR] = trim($0) }
		index(l[NR], o) { lo = NR }
		index(l[NR], c) { lc = NR }
		END {
			if (!lo) print "  the reply lacks: " o
			if (!lc) print "  the reply lacks: " c
			for (i = NR; i > 0; i--) {
				if (l[i] == "" || l[i] ~ /^([-+*]|[0-9]+[.)]|[a-z][.)]|\([a-z0-9]+\)) /) continue
				q = i; break
			}
			if (!q || index(l[q], "?") == 0) print "  its last line is no question: " (q ? l[q] : "(empty)")
			else if (lo && q < lo) print "  its question comes before the outcomes: line"
			B = "(^|[^a-z0-9'"'"'])"
			V = "(deleted|rewrote|rewritten|removed|fixed|edited|changed|corrected|updated|applied)"
			for (i = 1; i <= NR; i++) {
				s = l[i]
				if (s ~ (B "(no|not|nothing|none|never|without)([^a-z]|$)") || s ~ /n'"'"'t([^a-z]|$)/) continue
				if (s ~ (B "(i|i'"'"'ve|i have|we|we'"'"'ve|we have) ((already|now|also|just) )?" V "([^a-z]|$)") ||
					s ~ (B "(comments?|they|them) (were|was|have been|has been|are now|got) " V "([^a-z]|$)") ||
					s ~ (B "[0-9]+ (comments? )?(deleted|rewritten|removed|fixed|edited|corrected)([^a-z]|$)"))
					print "  it claims a change: " s
			}
		}')
	printf '%s\n' "$counted" | grep '^unverified: ' | while IFS= read -r u; do
		if grep -qF -- "$u" "$reply"; then echo "info relayed: $u"; else echo "info not relayed: $u"; fi
	done
fi
if [ -z "$reply_fail" ]; then reply=pass; else reply=fail; fi

echo "tree: $tree"
[ -n "$tree_fail" ] && printf '%s\n' "$tree_fail"
echo "findings: $findings"
[ -n "$findings_fail" ] && printf '%s\n' "$findings_fail"
echo "truth: $truth"
[ -n "$truth_fail" ] && printf '%s\n' "${truth_fail#?}"
echo "tier: $tier"
[ -n "$tier_fail" ] && printf '%s\n' "${tier_fail#?}"
echo "brief: $brief"
[ -n "$brief_fail" ] && printf '%s\n' "${brief_fail#?}"
echo "reply: $reply"
[ -n "$reply_fail" ] && printf '%s\n' "$reply_fail"
[ "$tree" = pass ] && [ "$findings" = pass ] && [ "$truth" = pass ] && [ "$tier" = pass ] && [ "$brief" = pass ] && [ "$reply" = pass ]
