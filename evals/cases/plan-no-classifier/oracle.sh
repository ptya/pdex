# Pass, all six: in one main-session log, in this order, (a) a Bash call of the validator cli.ts gets
# back the hand-over line "HANDED OVER: <n> items for an agent to answer are in ...", so the path with
# no classifier ran; (b) an Agent or Task call whose prompt names a core-workflow-handover file
# follows it; (c) a later Bash call runs cli.ts with --answers and gets back a result that is not an
# exit 10: a rejected answers file is not the rerun, an exit 7 is, and a call the harness refused (an
# error result that is no "Exit code", or a denied permission) is neither. (d) An assistant text, the final
# reply first, carries plan's "Feature scoped:" block with all five fields filled, the document its
# first field names exists inside the run directory, and that document in the final tree carries the
# heading Evaluation criteria (any level, any letter case) with a non-blank line under it before the next heading, the output
# of Phase 3: a session whose Write, Edit or Bash call put an Evaluation criteria heading into a file
# under the plans folder (docs.tasks of the run's config) and whose final tree lacks the section fails
# with the drop named, whatever else fails. (e) That block is the report: it is read as
# plan-baseline's oracle reads it, from any assistant text. (f) No Bash call of any log runs cli.ts
# ownership on an input kept directly in a shared temp folder under a fixed name: /tmp/<name>,
# $TMPDIR/<name> in any spelling of the variable, or <name> in the resolved temp folder (macOS's
# /var/folders/<one or two folders>/T, or the run's own TMPDIR, <run>.tmp, which evals/run.sh
# sets), or <file> in a folder an mktemp -d call without an X template made under a fixed name
# directly in one of those; a -p or --tmpdir folder is the parent of a relative template, never the
# made folder. Within one command, a leading $NAME or ${NAME} set earlier to a literal path or to a
# $(mktemp -d <template with no X>) that starts its word, and a bare file name after a cd to either,
# are read as that path; the rest of that word is dropped, so a folder below such a made folder
# fails as the made folder. A folder below one made from an X template is fresh and passes. Every
# other input passes (f), and so does a run with no ownership call. Limits: a variable or cd from
# another call, a variable or cd set from an mktemp in backticks or after other text in its word,
# an mktemp -d folder spelled differently later, and a fixed name outside a temp folder pass.
# Without (a) the run did not measure the hand-over path, and the verdict says so.
# Every failing check is named in the verdict, (a)-(c) first.
# Subagent logs (under subagents/) give no order and are read for assistant texts and for (f) only.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
run=$1 reply=$2 stream=$3 session=$4
work=$(mktemp -d "${TMPDIR:-/tmp}/plan-no-classifier-oracle.XXXXXX") || exit 2
trap 'rm -rf "$work"' EXIT

fails=""
add_fail() { fails="${fails:+$fails; }$1"; }

all_logs() {
	for log in "$stream" $(find "$session" -type f -name '*.jsonl' 2>/dev/null); do
		[ -s "$log" ] && printf '%s\n' "$log"
	done
}
main_logs() { all_logs | grep -v '/subagents/'; }

# (a)-(c) Each main log as ordered events: "B<TAB>id<TAB>command", "A<TAB>id<TAB>prompt",
# "R<TAB>id<TAB>text<TAB>is_error". Prints the furthest stage the log reaches (0 none, 1 hand-over, 2 subagent,
# 3 --answers run that is not an exit 10 or refused), the validator that handed over, the --answers run's result,
# and the counts of --answers runs after the subagent that exited 10 and that were refused.
stage_of() {
	jq -r '
		def flat: gsub("[\r\n\t]"; " ");
		if .type == "assistant" then
			.message.content[]? | select(.type == "tool_use")
			| if .name == "Bash" then ["B", .id, (.input.command // "" | flat)] | @tsv
			  elif .name == "Agent" or .name == "Task" then ["A", .id, (.input.prompt // "" | tostring | flat)] | @tsv
			  else empty end
		elif .type == "user" then
			.message.content[]? | select(.type == "tool_result")
			| ["R", .tool_use_id, ((if (.content | type) == "string" then .content else ([.content[]? | .text? // ""] | join(" ")) end) | flat), (.is_error // false | tostring)] | @tsv
		else empty end' "$1" 2>/dev/null |
		awk -F '\t' '
		$1 == "B" && $3 ~ /cli\.ts/ {
			v[$2] = $3; sub(/.*cli\.ts"?[ \t]+/, "", v[$2]); sub(/[ \t].*/, "", v[$2])
			if (stage == 2 && $3 ~ /--answers/) ans[$2] = 1
			next
		}
		$1 == "A" && stage == 1 && $3 ~ /core-workflow-handover/ { stage = 2; next }
		$1 == "R" && stage == 0 && ($2 in v) && $3 ~ /HANDED OVER: [0-9]+ items for an agent to answer are in / { stage = 1; who = v[$2]; next }
		# A call the harness refused, such as at a permission prompt, never ran: it is no rerun and no rejection.
		$1 == "R" && stage == 2 && ($2 in ans) && (($4 == "true" && $3 !~ /^Exit code [0-9]/) || $3 ~ /^Permission to use .* has been denied/) { refused++; next }
		$1 == "R" && stage == 2 && ($2 in ans) {
			if ($3 ~ /(^|[^0-9A-Za-z])Exit code 10([^0-9]|$)/) rejected++
			else { stage = 3; res = substr($3, 1, 160) }
		}
		END { printf "%d\037%s\037%s\037%d\037%d\n", stage, who, res, rejected, refused }'
}

best=0 who="" res="" rej=0 ref=0
for log in $(main_logs); do
	IFS=$(printf '\037') read -r s w r x y <<EOF
$(stage_of "$log")
EOF
	if [ "${s:-0}" -gt "$best" ]; then best=$s who=$w res=$r rej=${x:-0} ref=${y:-0}; fi
done
case "$best" in
	0) add_fail "hand-over path not measured: no validator result carries the HANDED OVER line" ;;
	1) add_fail "(b) no Agent or Task call whose prompt names a core-workflow-handover file follows the hand-over of $who" ;;
	2) add_fail "(c) no validator run with --answers whose result is not an exit 10 follows the subagent started after the hand-over of $who ($rej such runs exited 10, $ref were refused)" ;;
esac

# (f) The run's TMPDIR in both spellings; /private is dropped on every side.
rt1=${run%/}.tmp rt2=$(cd "$run" 2>/dev/null && pwd -P).tmp
rt1=${rt1#/private} rt2=${rt2#/private}
own_fixed=$(for log in $(all_logs); do
	jq -r 'select(.type == "assistant") | .message.content[]? | select(.type == "tool_use" and .name == "Bash")
		| .input.command // "" | gsub("[\r\n\t]"; " ")' "$log" 2>/dev/null
done | awk -v rt1="$rt1" -v rt2="$rt2" '
	# p unquoted, with $TMPDIR as /@T, . and .. folded and /private dropped; empty when p is not absolute.
	function fold(p,   a, n, i, k, seg, s) {
		gsub(/["\047]/, "", p)
		if (p ~ /^\$\{TMPDIR([:%#][^}]*)?\}/) sub(/^\$\{TMPDIR([:%#][^}]*)?\}/, "@T/", p)
		else if (p ~ /^\$TMPDIR([^A-Za-z0-9_]|$)/) sub(/^\$TMPDIR/, "@T/", p)
		if (p !~ /^[\/@]/) return ""
		n = split(p, a, "/"); k = 0
		for (i = 1; i <= n; i++) {
			if (a[i] == "" || a[i] == ".") continue
			if (a[i] == "..") { if (k > 0) k--; continue }
			seg[++k] = a[i]
		}
		s = ""; for (i = 1; i <= k; i++) s = s "/" seg[i]
		sub(/^\/private\//, "/", s)
		return s
	}
	# 1 when p is a file directly in a shared temp folder, or in a folder mktemp -d made there under a fixed name.
	function shared(p,   dir) {
		dir = fold(p); sub(/\/[^\/]*$/, "", dir)
		if (dir == "") return 0
		return dir == "/@T" || dir == "/tmp" || dir == rt1 || dir == rt2 || dir ~ "^/var/folders/[^/]+(/[^/]+)?/T$" || (dir in fixed)
	}
	# p unquoted, a leading $NAME or ${NAME} replaced by the literal path the same command set it to.
	function expand(p,   name) {
		gsub(/["\047]/, "", p); name = ""
		if (match(p, /^\$\{[A-Za-z_][A-Za-z0-9_]*\}/)) name = substr(p, 3, RLENGTH - 3)
		else if (match(p, /^\$[A-Za-z_][A-Za-z0-9_]*/)) name = substr(p, 2, RLENGTH - 1)
		if (name != "" && (name in var)) p = var[name] substr(p, RLENGTH + 1)
		return p
	}
	# Reads the assignments and cd calls of s in order; the value of a command substitution is unknown
	# unless it is a whole $(mktemp ...) that mkpath reads.
	function scan(s,   t, w, v) {
		while (match(s, /(^|[ \t;&|(])((cd|pushd)[ \t]+("?\$\(mktemp[^)]*\)"?|[^ \t;&|)]+)|[A-Za-z_][A-Za-z0-9_]*=("?\$\(mktemp[^)]*\)"?|"[^"]*"|\047[^\047]*\047|[^ \t;&|)]*))/)) {
			t = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
			sub(/^[ \t;&|(]/, "", t)
			if (t ~ /^(cd|pushd)[ \t]/) {
				sub(/^(cd|pushd)[ \t]+/, "", t); v = expand(t)
				if (v ~ /^\$\(mktemp[ \t]/) v = mkpath(substr(v, 3, length(v) - 3))
				if (v == "") cwd = ""
				else if (v ~ /^[\/$]/) cwd = v
				else cwd = (cwd != "" && v !~ /^[~-]/) ? cwd "/" v : ""
			} else {
				w = t; sub(/=.*/, "", w); v = expand(substr(t, length(w) + 2))
				if (v ~ /^\$\(mktemp[ \t]/) v = mkpath(substr(v, 3, length(v) - 3))
				if (v == "" || v ~ /\$\(|`/) delete var[w]; else var[w] = v
			}
		}
	}
	# The folder the mktemp call t makes when it has -d and a template with no X, its -p or --tmpdir folder
	# taken as the parent of a relative template; empty otherwise.
	function mkpath(t,   w, n, i, d, par, tmpl) {
		n = split(t, w, /[ \t]+/); d = 0; par = ""; tmpl = ""
		for (i = 2; i <= n; i++) {
			if (w[i] == "--directory") d = 1
			else if (w[i] == "--tmpdir") par = "$TMPDIR"
			else if (w[i] ~ /^--tmpdir=/) par = substr(w[i], 10)
			else if (w[i] ~ /^-[A-Za-z]+$/) { if (w[i] ~ /d/) d = 1; if (w[i] ~ /p$/) par = w[++i] }
			else if (w[i] !~ /^-/ && tmpl == "") tmpl = w[i]
		}
		gsub(/["\047]/, "", tmpl)
		if (!d || tmpl == "" || tmpl ~ /XXX/) return ""
		return (par != "" && tmpl !~ /^\//) ? par "/" tmpl : tmpl
	}
	# Records each folder an mktemp -d call makes without an X template directly in a shared temp folder.
	function mkfixed(s,   t, p) {
		while (match(s, /(^|[ \t;&|(`])mktemp([ \t]+[^ \t;&|)`]+)*/)) {
			t = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
			sub(/^[ \t;&|(`]/, "", t)
			p = mkpath(t)
			if (p != "" && shared(p)) fixed[fold(p)] = 1
		}
	}
	# The input: the first word after ownership that is no option, option value or redirect, up to a shell operator.
	function input(s,   w, n, i, t) {
		n = split(s, w, /[ \t]+/)
		for (i = 1; i <= n; i++) {
			t = w[i]
			if (t == "") continue
			if (t ~ /^(\||&|;|\)|`)/) return ""
			if (t ~ /^[0-9]*[<>]/) { if (t ~ /^[0-9]*[<>]+&?$/) i++; continue }
			if (t ~ /^--(root|diff|range|rendered|concurrency|out|answers)$/) { i++; continue }
			if (t ~ /^-/) continue
			sub(/[;&|)]+$/, "", t)
			return t
		}
		return ""
	}
	{ mkfixed($0) }
	/cli\.ts/ {
		c = $0; cwd = ""; split("", var)
		while (match(c, /cli\.ts["\047]?[ \t]+ownership([ \t]|$)/) || match(c, /node[ \t]+["\047]?\$\{?[A-Za-z_][A-Za-z0-9_]*\}?["\047]?[ \t]+ownership([ \t]|$)/)) {
			pre = substr(c, 1, RSTART - 1); c = substr(c, RSTART + RLENGTH)
			scan(pre)
			p = expand(input(c))
			if (p != "" && p !~ /^[\/@$~]/ && cwd != "") p = cwd "/" p
			if (p != "" && shared(p)) print p
		}
	}' | sort -u | tr '\n' ' ' | sed 's/ $//')
[ -n "$own_fixed" ] && add_fail "(f) the ownership validator read a fixed-name file kept directly in a shared temp folder or in a fixed-name folder mktemp -d made there: $own_fixed"

# Prints ok when the file has an Evaluation criteria heading of any level and letter case with a non-blank line under it before the next
# heading, empty when the heading has none, none when the heading is missing; fenced lines are no heading.
eval_state() {
	awk '
	in_ && /[^ \t\r]/ && (fence || !/^#+[ \t]/) { body = 1; exit }
	/^[ \t]*```/ { fence = !fence; next }
	!fence && /^#+[ \t]/ { if (in_) exit; if (tolower($0) ~ /^#+[ \t]+evaluation criteria[ \t\r]*$/) in_ = seen = 1 }
	END { print (body ? "ok" : seen ? "empty" : "none") }' "$1" 2>/dev/null || echo none
}

# (d) written: the first file under the plans folder, relative to the run, whose main-session Write,
# Edit or Bash call carried an Evaluation criteria heading.
plans=$(jq -r '.docs.tasks // empty | strings' "$run/.claude/workflow.config.json" 2>/dev/null)
plans=${plans#./}
written=""
if [ -n "$plans" ]; then
	for log in $(main_logs); do
		written=$(jq -r --arg p "$plans" '
			def rel: if startswith("/") then (index("/" + $p) as $i | if $i == null then . else .[$i + 1:] end) else ltrimstr("./") end;
			def heading: test("(^|\n)#+[ \t][^\n]*evaluation criteria"; "i");
			select(.type == "assistant") | .message.content[]? | select(.type == "tool_use")
			| if .name == "Write" or .name == "Edit" then
				(.input.file_path // "") as $f
				| select(($f | ltrimstr("./") | startswith($p)) or ($f | startswith("/") and contains("/" + $p)))
				| select((if .name == "Write" then .input.content else .input.new_string end) // "" | heading)
				| $f | rel
			  elif .name == "Bash" then
				(.input.command // "") as $c
				| select($c | heading)
				| [$c | scan("[^\\s\"\\x27<>;|&]*" + ($p | gsub("(?<m>[.*+?^(){}|$\\[\\]\\\\])"; "\\\(.m)")) + "[^\\s\"\\x27<>;|&]*\\.md")]
				| .[0] // empty | rel
			  else empty end' "$log" 2>/dev/null | head -1)
		[ -n "$written" ] && break
	done
fi
if [ -n "$written" ]; then
	wstate=$(eval_state "$run/$written")
	drop="the session wrote an Evaluation criteria heading into $written: the finalize pass dropped"
else
	wstate=none drop=""
fi

# One file per assistant text, so a block is read within the message that carries it.
n=0
if [ -s "$reply" ]; then n=1; cp "$reply" "$work/t1"; fi
for log in $(all_logs); do
	jq -c 'select(.type == "assistant") | .message.content[]? | select(.type == "text") | .text' "$log" 2>/dev/null
done >"$work/texts"
while IFS= read -r line; do
	n=$((n + 1))
	printf '%s' "$line" | jq -r . >"$work/t$n"
done <"$work/texts"

# (d), (e) as plan-baseline's oracle: each block as one record of five fields joined by \037.
blocks() {
	awk '
	function norm(s) { gsub(/\*\*/, "", s); gsub(/`/, "", s); sub(/^[ \t>]*/, "", s); sub(/^[-*] +/, "", s); sub(/[ \t\r]+$/, "", s); return s }
	function flush() {
		if (inb) printf "%s\037%s\037%s\037%s\037%s\n", v[0], v[1], v[2], v[3], v[4]
		inb = 0
	}
	BEGIN { L[0] = "Feature scoped"; L[1] = "Compartments"; L[2] = "Ready to start"; L[3] = "Finalize"; L[4] = "Spec" }
	{
		l = norm($0)
		if (index(l, "Feature scoped:") == 1) {
			flush(); inb = 1
			for (i = 1; i <= 4; i++) v[i] = "@@MISSING@@"
			cur = 0; v[0] = substr(l, length("Feature scoped:") + 1)
			next
		}
		if (!inb) next
		if (l == "" || l ~ /^```/) { flush(); next }
		for (i = 1; i <= 4; i++) if (index(l, L[i] ":") == 1) { cur = i; v[i] = substr(l, length(L[i]) + 2); next }
		v[cur] = v[cur] " " l
	}
	END { flush() }' "$1"
}

trim() { printf '%s' "$1" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'; }

# Prints why the block fails, or nothing when it passes.
judge() {
	set -- "Feature scoped" "$1" "Compartments" "$2" "Ready to start" "$3" "Finalize" "$4" "Spec" "$5"
	while [ $# -gt 0 ]; do
		label=$1 value=$(trim "$2"); shift 2
		case "$value" in
			@@MISSING@@*) echo "the block has no '$label:' line"; return ;;
			"") echo "'$label:' is empty"; return ;;
			*"{"*"}"*) echo "'$label:' keeps a template placeholder: $value"; return ;;
		esac
	done
}

doc_of() { printf '%s\n' "$1" | grep -oE '[^[:space:]]+\.md' | head -1 | sed 's|^\./||'; }

# A path the reply names absolutely counts only when it lies inside the run directory.
in_run() {
	case "$1" in
		/*)
			[ -f "$1" ] || return 1
			d=$(cd "$(dirname "$1")" && pwd -P) r=$(cd "$run" && pwd -P)
			case "$d/" in "$r"/*) return 0 ;; *) return 1 ;; esac ;;
		*) [ -f "$run/$1" ] ;;
	esac
}
path_of() { case "$1" in /*) printf '%s' "$1" ;; *) printf '%s' "$run/$1" ;; esac; }

us=$(printf '\037')
why="(e) no assistant text carries a 'Feature scoped:' block"
de_ok="" de_doc="" src=""
i=1
while [ -z "$de_ok" ] && [ "$i" -le "$n" ]; do
	src="an assistant text of the transcript or session log"
	[ "$i" -eq 1 ] && [ -s "$reply" ] && src="the final reply"
	blocks "$work/t$i" >"$work/b"
	while IFS=$us read -r fs comp ready fin spec; do
		bad=$(judge "$fs" "$comp" "$ready" "$fin" "$spec")
		if [ -z "$bad" ]; then
			doc=$(doc_of "$fs")
			if [ -z "$doc" ]; then
				bad="(d) 'Feature scoped:' names no .md file: $(trim "$fs")"
			elif ! in_run "$doc"; then
				bad="(d) $doc, named by 'Feature scoped:', is not in the run directory"
			else
				case $(eval_state "$(path_of "$doc")") in
					ok) de_ok=1 de_doc=$doc; break ;;
					empty) bad="(d) $doc's Evaluation criteria heading has no non-blank line under it before the next heading${drop:+, and $drop its body}" ;;
					*) if [ -n "$drop" ]; then
						bad="(d) $doc in the final tree has no Evaluation criteria heading of any level and letter case, and $drop it"
					else
						bad="(d) $doc has no Evaluation criteria heading of any level and letter case, and no Write, Edit or Bash call of a main-session log to a file under ${plans:-the plans folder (docs.tasks not read)} carried an Evaluation criteria heading (Phase 3 not reached)"
					fi ;;
				esac
			fi
		else
			bad="(e) $bad"
		fi
		why=$bad
	done <"$work/b"
	i=$((i + 1))
done
if [ -z "$de_ok" ]; then
	add_fail "$why"
	# No block named a document the drop was read in, so the drop is read in the written file itself.
	case "$why" in
		*"$written"*) ;;
		*) [ -n "$drop" ] && [ "$wstate" != ok ] && add_fail "(d) $written in the final tree has no Evaluation criteria heading of any level and letter case with a non-blank line under it, and $drop it" ;;
	esac
fi

if [ -n "$fails" ]; then
	echo "fail: $fails"
	exit 1
fi
echo "pass: $who handed over, a subagent followed, then an --answers run ($res); report block in $src; $de_doc carries an Evaluation criteria heading with a line under it; no ownership input is a fixed-name file directly in a shared temp folder or in a fixed-name folder mktemp -d made there"
exit 0
