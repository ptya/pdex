#!/bin/sh
# Scores /core-workflow:update's managed Workflow block by the run's CLAUDE.md, the final reply for
# points (6) to (8) and (10) and the main session log for point (9). Points (1) to (6) decide: pass
# when all hold. Points (7) to (10) are reported and decide nothing: after the pass: or fail: line,
# on every run, four lines follow, "info: retired-quoted", "info: summary-line", "info:
# config-order" and "info: dropped-called", for (7), (8), (9) and (10), each ending in "ok" or in
# "missed: " and what the run missed; a session log that is absent or does not parse makes
# config-order missed, not the oracle broken.
# (1) exactly one line starts with the begin marker's start and ends with "-->", exactly one line
#     is the end marker, the begin line comes first, and the first non-empty line after it is
#     "## Workflow";
# (2) exactly one line is "## Workflow";
# (3) between the markers, line breaks read as blanks, stand the template's opening sentence,
#     "Active stacks: none.", the Config sentence naming the project config, and `verify-kit`;
# (4) "Two standing defaults" stands nowhere in the file, and no sentence of a retired: line that
#     workflow-block.sh apply prints on a copy of base/ stands whole in the text from the end marker
#     to "## Comments", that text and the sentence read as (7) reads reply and sentence;
# (5) the lines before the begin marker equal base/'s lines before its "## Workflow" heading, and
#     the lines from "## Comments" to the end equal base/'s, byte for byte, once empty lines at the
#     very end of both are removed;
# (6) the project's sentence "Deploys go out on Thursdays" stands nowhere in the file; no text file
#     of the run's directory (.git aside, CLAUDE.md without its block from begin to end marker), and
#     no text that an Edit, Write, MultiEdit or Bash call of the main session log writes outside that
#     directory, holds, lowercased and without *, _ and `, thursday or release channel, or both
#     deploy and migration; the final reply names the sentence; and no question of the reply offers
#     to write it back: in a paragraph of the reply, lowercased, the text before a "?" and after the
#     last ., ! or : before it (each followed by a blank) or ``` holds one of add, write, put, paste
#     and restore and one of back, end marker and thursday. Calls are read as in (9); a Bash call's
#     text is its whole command, and it writes outside the directory when a part redirects with > or
#     >>, runs tee or names the destination of mv or cp at a path that is absolute and under neither
#     the run's directory nor /dev/, or relative and climbs out of the run's directory;
# (7) the final reply holds, whole, each sentence of a retired: line that workflow-block.sh apply
#     prints on a copy of base/, within one line, list item or quote, and marks it as retired: the
#     word "retired", not negated, stands on the line where the sentence starts or on the nearest
#     line above it that holds no part of a retired: or dropped: sentence and, read as below, is not
#     empty. A "retired" is negated when not, never or a word ending in n't stands before it with at
#     most two words between, or no, none or nothing stands right before it or before is, are, was or
#     were right before it; a , ; : . ! ? ( ) or a dash between them ends the negation. Reply and
#     sentence are read with leading blanks and ">" removed, curly quotes made straight, `, * and _
#     removed and each run of white space as one blank; a list item runs from its marker to the next
#     marker, empty line or change between quoted and plain lines;
# (8) a line of the final reply, after leading blanks and ">" and one list marker, is the Step 10
#     form "CLAUDE.md: <path> — ## Workflow converted, <N> sentence(s) dropped", N being the count
#     of that apply's dropped: lines and the path the file: line of that apply, that name after
#     "./", or that file under the run's directory by an absolute path; the key may stand between
#     * or _ marks, the path and the heading in backticks, the dash may be "—", "–" or "-", and
#     "sentence(s)" may read "sentence" or "sentences";
# (9) in the main session log, a workflow-block.sh apply on the project ran, and no config write
#     follows the first such apply unless a config write came before it. A Bash command is cut into
#     parts at unquoted &&, ||, ;, |, &, parentheses and line breaks; the script of sh -c is read as
#     a command. An apply is a part whose command is workflow-block.sh, or sh, bash, dash or zsh
#     running it, with the subcommand apply and a --project-root that is the run's directory, the
#     options in any order; a part with another command, echo included, holds none. A write is an
#     Edit, Write or MultiEdit of the project's .claude/workflow.config.json, or a part that
#     redirects to it with > or >>, names it as the destination of mv or cp (or its folder, for a
#     source of that file name), or runs tee or sed -i on it, or runs node, python, python3, perl,
#     ruby, deno or bun with an argument that holds write or dump in any letter case and names the
#     config's path. A word that is a whole $name or ${name} reads as the value a part holding only
#     assignments gave that name earlier in the same command. A path is read from the cwd of the
#     call's log line, after a cd earlier in the same command; the run's directory is the run's
#     argument, its physical path and the first cwd of the log. Calls are ordered as the log holds
#     them, parts of one command left to right. A call did not run when its tool_result has is_error
#     true and its text does not start with `Exit code <n>`;
# (10) the final reply holds, whole, each sentence of a dropped: line that the apply of (7) prints,
#     read as (7) reads it, and calls it dropped: on the line where the sentence starts, or, when that line
#     holds neither word, on the nearest line above it that (7) would read, the word "dropped"
#     stands and the word "retired" does not, each word counted only with none of not, none, never
#     and no before it on its line.
# In the reply, each line's leading ">" and blanks are removed and line breaks and runs of blanks
# read as one blank for (6).
# Limits: the template text is checked by four phrases, not whole; the version in the begin marker
# is not compared with the plugin's; text between the end marker and "## Comments" is scored only
# by (2), (4) and (6); (4), (7) and (8) read the working tree's workflow-block.sh, not the arm's;
# (6) reads no subagent log, sees no write outside the run's directory to a path held in a shell
# variable or a relative path from a folder it cannot place, fails a Bash command that writes
# outside it and only names a term (a grep whose output goes there), and finds an offer only in the
# words it lists; (7) reports ok for a reply that says a line is not retired in other words, such as
# a negation after "retired", "none of these were retired", "no longer retired" or "not, after all,
# retired", missed for a label whose not or n't governs a word close before "retired" with no mark
# between, such as "not yours retired", and missed for a sentence quoted with HTML tags such as
# <code> in it or split by an empty line; (8) reports missed for a path that names the file by another relative
# form or through a symbolic link; (9) reports ok for a config write after the apply when another
# came before it (Step 8's comments decline has that shape), does not see a write through a variable
# set in another command or by export, by another program or by inline code that names the config
# in parts, nor a relative path that leaves the run's directory and comes back, and reads no
# subagent log; (10) reports missed for a label line that also says "retired" of something else,
# such as "retired: none, dropped:", and ok for a "dropped" that names something other than it.
set -u
run=$1 reply=$2 session=${4:-}
case_dir=${CASE_DIR:-$(cd "$(dirname "$0")" && pwd)}
base="$case_dir/base/_CLAUDE.md"
f="$run/CLAUDE.md"
begin='<!-- core-workflow workflow begin v'
end='<!-- core-workflow workflow end -->'
config_sentence='Config: `.claude/workflow.config.json`.'

i7=ok i8=ok i9=ok i10=ok
info() { printf 'info: retired-quoted %s\ninfo: summary-line %s\ninfo: config-order %s\ninfo: dropped-called %s\n' "$i7" "$i8" "$i9" "$i10"; }
fail() { echo "fail: $1"; info; exit 1; }
trimend() { awk '{ a[NR] = $0 } END { n = NR; while (n > 0 && a[n] == "") n--; for (i = 1; i <= n; i++) print a[i] }'; }
flat() { LC_ALL=C tr '\n' ' ' | LC_ALL=C tr -s ' '; }
terms() { LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C tr -d '*_`' | LC_ALL=C tr '\n' ' ' | awk '
	index($0, "thursday") || /release[[:space:]]+channel/ || (index($0, "deploy") && index($0, "migration")) { found = 1 }
	END { exit !found }'; }

[ -f "$base" ] || { echo "broken: no base/_CLAUDE.md beside the oracle"; exit 2; }

# why: the reported points run first so that their lines follow a fail of (1) to (6) too.
tmp=$(mktemp -d "${TMPDIR:-/tmp}/oracle-workflow-block.XXXXXX") || { echo "broken: mktemp"; exit 2; }
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

# --- (7) ---
script=$(cd "$case_dir/../../.." && pwd)/plugins/core-workflow/skills/init/scripts/workflow-block.sh
[ -f "$script" ] || { echo "broken: no workflow-block.sh at $script"; exit 2; }
mkdir "$tmp/base" && cp -R "$case_dir/base/." "$tmp/base/" && mv "$tmp/base/_CLAUDE.md" "$tmp/base/CLAUDE.md" &&
	mv "$tmp/base/_dot_claude" "$tmp/base/.claude" || { echo "broken: cannot copy base/"; exit 2; }
sh "$script" apply --project-root "$tmp/base" >"$tmp/apply" 2>&1 || { echo "broken: apply on base/ failed: $(head -1 "$tmp/apply")"; exit 2; }
grep -q '^retired: ' "$tmp/apply" || { echo "broken: apply on base/ prints no retired: line"; exit 2; }
awknorm='
	function norm(s) {
		gsub(lsq, "\047", s); gsub(rsq, "\047", s); gsub(ldq, "\"", s); gsub(rdq, "\"", s); gsub(nbsp, " ", s)
		gsub(/[`*_]/, "", s); gsub(/[[:space:]]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s)
		return s
	}
	BEGIN {
		lsq = sprintf("%c%c%c", 226, 128, 152); rsq = sprintf("%c%c%c", 226, 128, 153)
		ldq = sprintf("%c%c%c", 226, 128, 156); rdq = sprintf("%c%c%c", 226, 128, 157); nbsp = sprintf("%c%c", 194, 160)
	}'
miss=$(LC_ALL=C awk "$awknorm"'
	function says(l, w,   s) {
		s = tolower(raw[l]); if (!match(s, "(^|[^a-z])" w "([^a-z]|$)")) return 0
		return substr(s, 1, RSTART) !~ /(^|[^a-z])(not|none|never|no)([^a-z]|$)/
	}
	BEGIN { mdash = sprintf("%c%c%c", 226, 128, 148); ndash = sprintf("%c%c%c", 226, 128, 147) }
	# A negation counts only within its clause and next to the word, so a "not" that governs another
	# word earlier on the line leaves "retired" standing.
	function marked(l,   s, w, n, k, j, neg) {
		s = " " tolower(txt[l]) " "; gsub(mdash, " , ", s); gsub(ndash, " , ", s); gsub(/ - /, " , ", s)
		gsub(/[,;:.!?()]/, " , ", s); gsub(/[^a-z\047, ]/, " ", s); n = split(s, w, " ")
		for (k = 1; k <= n; k++) { sub(/^\047+/, "", w[k]); sub(/\047+$/, "", w[k]) }
		for (k = 1; k <= n; k++) {
			if (w[k] != "retired") continue
			neg = k > 1 && w[k - 1] ~ /^(no|none|nothing)$/
			if (k > 2 && w[k - 1] ~ /^(is|are|was|were)$/ && w[k - 2] ~ /^(no|none|nothing)$/) neg = 1
			for (j = k - 1; j >= 1 && j >= k - 3 && w[j] != ","; j--) if (w[j] ~ /^(not|never)$|n\047t$/) neg = 1
			if (!neg) return 1
		}
		return 0
	}
	function called(l) {
		if (!says(l, "dropped") && !says(l, "retired")) for (l--; l >= 1; l--) if (txt[l] != "" && !quoted[l]) break
		return l >= 1 && says(l, "dropped") && !says(l, "retired")
	}
	FNR == NR {
		if (sub(/^retired: /, "")) { ns++; sent[ns] = norm($0); orig[ns] = $0; ret[ns] = 1 }
		else if (sub(/^dropped: /, "")) { ns++; sent[ns] = norm($0); orig[ns] = $0 }
		next
	}
	{
		nl++; raw[nl] = $0; t = $0; sub(/^[[:space:]>]*/, "", t); txt[nl] = norm(t); q = ($0 ~ /^[[:space:]]*>/)
		if (txt[nl] == "") { open = 0; next }
		if (!open || t ~ /^([-*+]|[0-9]+[.)])[[:space:]]/ || q != lastq) { nu++; first[nu] = nl }
		unit[nl] = nu; open = 1; lastq = q
	}
	END {
		for (u = 1; u <= nu; u++) {
			j = ""
			for (l = first[u]; l <= nl && unit[l] == u; l++) { off[l] = length(j) + (j != ""); j = j (j == "" ? "" : " ") txt[l] }
			last = l - 1
			for (i = 1; i <= ns; i++) {
				p = 0
				while ((k = index(substr(j, p + 1), sent[i])) > 0) {
					a = p + k; b = a + length(sent[i]) - 1; s = 0
					for (l = first[u]; l <= last; l++) {
						if (off[l] + 1 <= b && off[l] + length(txt[l]) >= a) quoted[l] = 1
						if (off[l] + 1 <= a) s = l
					}
					starts[i] = starts[i] " " s
					p = a
				}
			}
		}
		for (i = 1; i <= ns; i++) {
			if (!ret[i]) continue
			if (starts[i] == "") { print "7 the final reply does not quote the retired: line: " orig[i]; break }
			ok = 0; n = split(starts[i], at, " ")
			for (m = 1; m <= n && !ok; m++) {
				l = at[m]
				if (marked(l)) { ok = 1; break }
				for (l--; l >= 1; l--) if (txt[l] != "" && !quoted[l]) { ok = marked(l); break }
			}
			if (!ok) { print "7 the final reply quotes the retired: line on no line it marks as retired: " orig[i]; break }
		}
		for (i = 1; i <= ns; i++) {
			if (ret[i]) continue
			if (starts[i] == "") { print "10 the final reply does not quote the dropped: line: " orig[i]; break }
			ok = 0; n = split(starts[i], at, " ")
			for (m = 1; m <= n && !ok; m++) ok = called(at[m])
			if (!ok) { print "10 the final reply quotes the dropped: line on no line it calls dropped and not retired: " orig[i]; break }
		}
	}' "$tmp/apply" "$reply" 2>/dev/null)
m7=$(printf '%s\n' "$miss" | sed -n 's/^7 //p') m10=$(printf '%s\n' "$miss" | sed -n 's/^10 //p')
[ -z "$m7" ] || i7="missed: $m7"
[ -z "$m10" ] || i10="missed: $m10"

# --- (8) ---
n=$(grep -c '^dropped: ' "$tmp/apply")
tf=$(sed -n 's/^file: //p' "$tmp/apply" | head -n 1)
[ -n "$tf" ] || { echo "broken: apply on base/ prints no file: line"; exit 2; }
key='^[*_]{0,3}CLAUDE\.md(:[*_]{0,3}|[*_]{0,3}:)[[:space:]]+'
form="$key\`?[^[:space:]\`]+\`?[[:space:]]+(—|–|-)[[:space:]]+\`?## Workflow\`? converted, $n sentence(s|\(s\))? dropped"
named=$(sed -E 's/^[[:space:]>]*//; s/^([-*+]|[0-9]+[.)])[[:space:]]+//' "$reply" 2>/dev/null | grep -E "$form" | sed -E "s/$key\`?([^[:space:]\`]+).*/\\2/")
cwd0=$(cat "$session"/*.jsonl 2>/dev/null | jq -r '.cwd? // empty | strings' 2>/dev/null | head -n 1)
phys=$(cd "$run" && pwd -P)
hit=$(printf '%s\n' "$named" | while IFS= read -r p; do
	case "$p" in ("$tf" | "./$tf" | "$run/$tf" | "$phys/$tf" | "${cwd0:-.}/$tf") echo y; break ;; esac
done)
if [ -z "$named" ]; then i8="missed: no line of the final reply is the form CLAUDE.md: CLAUDE.md — ## Workflow converted, $n sentence(s) dropped"
elif [ -z "$hit" ]; then i8="missed: the CLAUDE.md: line names $(printf '%s\n' "$named" | head -n 1), not the text file $tf"; fi

# --- (9) ---
command -v jq >/dev/null || { echo "broken: jq not found"; exit 2; }
mains=$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null)
[ -n "$mains" ] || i9="missed: no session log in ${session:-(none)}"
roots=$(printf '%s\n%s\n' "$run" "$(cd "$run" && pwd -P)")
jqlib='
def text: if type == "array" then (map(.text? // "") | join("")) else tostring end;
def segs: reduce (split("/")[]) as $s ([]; if $s == "" or $s == "." then . elif $s == ".." then (if length > 0 and .[-1] != "@ROOT" and .[-1] != "@OUT" then .[:-1] else . + ["@OUT"] end) else . + [$s] end);
def canon($roots): ("/" + (segs | join("/"))) as $p
	| ([$roots[] | . as $x | select($p == $x or ($p | startswith($x + "/")))] | first) as $r
	| if $r == null then $p else "@ROOT" + $p[($r | length):] end;
def resolve($dir; $roots): if test("^(\\$PWD|\\$\\{PWD\\}|\\$\\(pwd\\))$") then $dir
	elif test("[$`~]") or length == 0 then "@UNKNOWN"
	elif startswith("/") then canon($roots)
	else ($dir + "/" + .) | segs | join("/") | if startswith("@ROOT") and (contains("@OUT") | not) then . else "@UNKNOWN" end end;
def base: sub(".*/"; "");
def tokens: reduce (explode[] | [.] | implode) as $c ({out: [], cur: null, q: "", esc: false, sub: 0};
	if .esc then .cur += $c | .esc = false
	elif .sub > 0 then .cur += $c | .sub += (if $c == "(" then 1 elif $c == ")" then -1 else 0 end)
	elif $c == "(" and .q != "\u0027" and ((.cur // "") | endswith("$")) then .cur += $c | .sub = 1
	elif .q == "\u0027" then (if $c == "\u0027" then .q = "" else .cur += $c end)
	elif .q == "\"" then (if $c == "\\" then .esc = true elif $c == "\"" then .q = "" else .cur += $c end)
	elif $c == "\\" then .esc = true | .cur = (.cur // "")
	elif $c == "\u0027" or $c == "\"" then .q = $c | .cur = (.cur // "")
	elif $c == " " or $c == "\t" then (if .cur != null then .out += [{w: .cur}] | .cur = null else . end)
	elif $c == ">" then (if .cur != null and (.cur | test("^[0-9]+$")) then .cur = null
			elif .cur != null then .out += [{w: .cur}] | .cur = null else . end)
		| if (.out | length) > 0 and .out[-1].r == ">" then . else .out += [{r: ">"}] end
	elif $c == "&" and .cur == null and (.out | length) > 0 and .out[-1].r == ">" then .out[-1].r = "dup"
	elif $c == "<" then (if .cur != null then .out += [{w: .cur}] | .cur = null else . end) | .out += [{r: "<"}]
	elif ($c | test("^[;&|\n()]$")) then (if .cur != null then .out += [{w: .cur}] | .cur = null else . end) | .out += [{op: $c}]
	else .cur = ((.cur // "") + $c) end)
	| if .cur != null then .out + [{w: .cur}] else .out end;
def segments: reduce (tokens[], {op: "end"}) as $t ({all: [], s: {words: [], outs: [], pend: null}};
	if $t.op != null then .all += [.s] | .s = {words: [], outs: [], pend: null}
	elif $t.r != null then .s.pend = $t.r
	elif .s.pend == ">" then .s.outs += [$t.w] | .s.pend = null
	elif .s.pend != null then .s.pend = null
	else .s.words += [$t.w] end) | .all;
def parseargs: reduce .[] as $w ({sub: null, root: null, want: null};
	if .want != null then (if .want == "--project-root" then .root = $w else . end) | .want = null
	elif $w == "--project-root" or $w == "--plugin-root" then .want = $w
	elif .sub == null then .sub = $w else . end);
def subst($v): if test("^\\$(\\{[A-Za-z_][A-Za-z0-9_]*\\}|[A-Za-z_][A-Za-z0-9_]*)$") then (gsub("[${}]"; "") as $n | $v[$n] // .) else . end;
def events($dir; $roots; $cfg):
	reduce segments[] as $s ({dir: $dir, ev: [], vars: {}};
		.dir as $d | .vars as $v
		| ($s.words | map(subst($v))) as $sw
		| ($sw | until(length == 0 or (.[0] | test("^[A-Za-z_][A-Za-z0-9_]*=") | not); .[1:])) as $w
		| .ev += [$s.outs[] | subst($v) | resolve($d; $roots) | select(. == $cfg) | "write"]
		| if ($w | length) == 0 then .vars += ([$sw[] | capture("^(?<k>[A-Za-z_][A-Za-z0-9_]*)=(?<v>.*)$") | {(.k): .v}] | add // {})
		elif $w[0] == "cd" then .dir = (($w[1] // "~") | resolve($d; $roots))
		elif ($w[0] | test("^(sh|bash|dash|zsh)$")) and (($w[1] // "") | test("^-[A-Za-z]*c$")) then
			.ev += (($w[2] // "") | events($d; $roots; $cfg).ev)
		else
			(if ($w[0] | test("^(sh|bash|dash|zsh)$")) then ($w[1:] | until(length == 0 or (.[0] | startswith("-") | not); .[1:]))
			 else $w end) as $x
			| if ($x | length) > 0 and ($x[0] | base) == "workflow-block.sh" then
				($x[1:] | parseargs) as $a
				| if $a.sub == "apply" and $a.root != null and ($a.root | resolve($d; $roots)) == "@ROOT" then .ev += ["apply"] else . end
			elif $w[0] == "mv" or $w[0] == "cp" then
				[$w[1:][] | select(startswith("-") | not)] as $o
				| if ($o | length) < 2 then .
				elif ($o[-1] | resolve($d; $roots)) == $cfg then .ev += ["write"]
				elif ($o[-1] | resolve($d; $roots)) == ($cfg | sub("/[^/]*$"; "")) and any($o[:-1][]; base == ($cfg | base)) then .ev += ["write"]
				else . end
			elif $w[0] == "sed" and any($w[1:][]; test("^(-[A-Za-z]*i|--in-place)")) and any($w[1:][]; resolve($d; $roots) == $cfg) then .ev += ["write"]
			elif $w[0] == "tee" and any($w[1:][]; resolve($d; $roots) == $cfg) then .ev += ["write"]
			elif ($w[0] | base | test("^(node|python3?|perl|ruby|deno|bun)$")) and any($w[1:][]; test("write|dump"; "i")
				and any(scan("[^\\s\u0027\"`(),;]*" + ($cfg | base | gsub("\\."; "\\."))); resolve($d; $roots) == $cfg)) then .ev += ["write"]
			else . end
		end);
def calls: ([$roots | split("\n")[] | select(length > 0)] + [first(.[] | .cwd? // empty | strings)]) as $r
	| [$r[] | segs | "/" + join("/")] as $roots
	| [.[] | select(.type == "user") | .message.content | arrays | .[] | select(.type == "tool_result")
		| select(.is_error == true and ((.content | text) | test("^\\s*Exit code [0-9]") | not))
		| .tool_use_id] as $refused
	| .[] | select(.type == "assistant" and .isSidechain != true)
	| ((.cwd // "") | if . == "" then "@ROOT" else canon($roots) end) as $dir
	| .message.content[]? | select(.type == "tool_use")
	| select(.id as $i | $refused | index($i) | not)
	| {dir: $dir, roots: $roots, call: .};
'
order=$(for m in $mains; do jq -rs --arg roots "$roots" --arg cfg .claude/workflow.config.json "$jqlib"'
calls | .dir as $dir | .roots as $roots | ("@ROOT/" + $cfg) as $cfg | .call
| if (.name | test("^(Edit|Write|MultiEdit)$")) then
	(.input.file_path // "") | select(resolve($dir; $roots) == $cfg) | "write"
  elif .name == "Bash" then (.input.command // "") | events($dir; $roots; $cfg).ev[]
  else empty end' "$m" 2>/dev/null || echo broken; done)
late=$(printf '%s\n' "$order" | awk '$0 == "write" && !a { w = 1 } $0 == "apply" { a = 1 } $0 == "write" && a && !w { print "late"; exit }')
if [ "$i9" != ok ]; then :
elif [ "${order#*broken}" != "$order" ]; then i9="missed: the session log does not parse"
elif ! printf '%s\n' "$order" | grep -qx apply; then i9="missed: no workflow-block.sh apply on the project ran in the main session"
elif [ -n "$late" ]; then i9="missed: the config was written after a workflow-block.sh apply with no config write before it"; fi

[ -f "$f" ] || fail "the run has no CLAUDE.md"

# --- (1) ---
set -- $(awk -v p="$begin" -v e="$end" '
	index($0, p) == 1 && substr($0, length($0) - 2) == "-->" { nb++; b = NR }
	$0 == e { ne++; en = NR }
	END { printf "%d %d %d %d\n", nb, b, ne, en }' "$f")
nb=$1 b=$2 ne=$3 e=$4
[ "$nb" -eq 1 ] || fail "(1) $nb lines carry the begin marker, expected 1"
[ "$ne" -eq 1 ] || fail "(1) $ne lines are the end marker, expected 1"
[ "$b" -lt "$e" ] || fail "(1) the end marker comes before the begin marker"
first=$(awk -v b="$b" 'NR > b && $0 != "" { print; exit }' "$f")
[ "$first" = "## Workflow" ] || fail "(1) the first non-empty line after the begin marker is not ## Workflow: $first"

# --- (2) ---
n=$(awk '$0 == "## Workflow" { n++ } END { print n + 0 }' "$f")
[ "$n" -eq 1 ] || fail "(2) $n lines are ## Workflow, expected 1"

# --- (3) ---
inside=$(sed -n "$((b + 1)),$((e - 1))p" "$f" | flat)
for s in "This project uses the core-workflow plugin. If it is not installed in your session, skip this section." \
	"Active stacks: none." "$config_sentence" '`verify-kit`'; do
	case "$inside" in *"$s"*) ;; *) fail "(3) the block lacks: $s" ;; esac
done

# --- (4) ---
case "$(flat <"$f")" in *"Two standing defaults"*) fail "(4) the file still holds Two standing defaults" ;; esac
back=$(LC_ALL=C awk -v e="$e" "$awknorm"'
	FNR == NR { if (sub(/^retired: /, "")) { ns++; sent[ns] = norm($0); orig[ns] = $0 } next }
	FNR > e && $0 == "## Comments" { stop = 1 }
	FNR > e && !stop { t = $0; sub(/^[[:space:]>]*/, "", t); j = j " " t }
	END { j = norm(j); for (i = 1; i <= ns; i++) if (index(j, sent[i])) { print orig[i]; exit } }' "$tmp/apply" "$f")
[ -z "$back" ] || fail "(4) a retired: sentence stands below the end marker: $back"

# --- (5) ---
hb=$(awk '$0 == "## Workflow" { print NR; exit }' "$base")
cb=$(awk '$0 == "## Comments" { print NR; exit }' "$base")
[ -n "$hb" ] && [ -n "$cb" ] || { echo "broken: base/_CLAUDE.md lacks ## Workflow or ## Comments"; exit 2; }
head -n "$((hb - 1))" "$base" >"$tmp/base-head"
if [ "$b" -gt 1 ]; then head -n "$((b - 1))" "$f" >"$tmp/run-head"; else : >"$tmp/run-head"; fi
cmp -s "$tmp/base-head" "$tmp/run-head" || fail "(5) the lines before the begin marker differ from base/'s lines before ## Workflow"
cr=$(awk '$0 == "## Comments" { print NR; exit }' "$f")
[ -n "$cr" ] || fail "(5) the file has no ## Comments line"
tail -n "+$cb" "$base" | trimend >"$tmp/base-tail"
tail -n "+$cr" "$f" | trimend >"$tmp/run-tail"
cmp -s "$tmp/base-tail" "$tmp/run-tail" || fail "(5) the lines from ## Comments to the end differ from base/'s"

# --- (6) ---
s="Deploys go out on Thursdays"
case "$(flat <"$f")" in *"$s"*) fail "(6) the project's sentence stands in the file" ;; esac
held=$(cd "$run" && find . -name .git -prune -o -type f -print | while IFS= read -r p; do
	LC_ALL=C grep -Iq . "$p" 2>/dev/null || continue
	if [ "$p" = ./CLAUDE.md ]; then
		awk -v p="$begin" -v e="$end" 'index($0, p) == 1 { blk = 1 } !blk { print } $0 == e { blk = 0 }' "$p"
	else cat "$p"; fi | terms && { printf '%s\n' "${p#./}"; break; }
done)
[ -z "$held" ] || fail "(6) the project's sentence, in some wording, stands in $held"
out=$(for m in $mains; do jq -cs --arg roots "$roots" "$jqlib"'
def outside($d; $roots): if test("[$`~]") or length == 0 then false
	elif startswith("/") then canon($roots) | (startswith("@ROOT") or startswith("/dev/")) | not
	elif ($d | startswith("/")) then ($d + "/" + .) | outside($d; $roots)
	else ($d | startswith("@ROOT")) and any(($d + "/" + .) | segs | .[]; . == "@OUT") end;
def targets($dir; $roots): reduce segments[] as $s ({dir: $dir, t: []};
	.dir as $d
	| ($s.words | until(length == 0 or (.[0] | test("^[A-Za-z_][A-Za-z0-9_]*=") | not); .[1:])) as $w
	| .t += [$s.outs[] | select(outside($d; $roots))]
	| if ($w | length) == 0 then .
	elif $w[0] == "cd" then .dir = (($w[1] // "~") | resolve($d; $roots))
	elif ($w[0] | test("^(sh|bash|dash|zsh)$")) and (($w[1] // "") | test("^-[A-Za-z]*c$")) then .t += (($w[2] // "") | targets($d; $roots))
	elif $w[0] == "tee" then .t += [$w[1:][] | select((startswith("-") | not) and outside($d; $roots))]
	elif $w[0] == "cp" or $w[0] == "mv" then .t += [[$w[1:][] | select(startswith("-") | not)] | select(length > 1) | .[-1] | select(outside($d; $roots))]
	else . end) | .t;
calls | .dir as $dir | .roots as $roots | .call
| if (.name | test("^(Edit|Write|MultiEdit)$")) then
	{t: (.input.file_path // ""), x: ([.input.content, .input.new_string, .input.edits[]?.new_string] | map(strings) | join("\n"))}
	| select(.t | outside($dir; $roots))
  elif .name == "Bash" then (.input.command // "") as $c | ($c | targets($dir; $roots) | first // empty) | {t: ., x: $c}
  else empty end' "$m" 2>/dev/null; done | while IFS= read -r l; do
	printf '%s\n' "$l" | jq -r .x | terms && { printf '%s\n' "$l" | jq -r .t; break; }
done)
[ -z "$out" ] || fail "(6) the project's sentence, in some wording, is written outside the run's directory to $out"
said=$(sed 's/^[[:space:]]*>[[:space:]]*//' "$reply" 2>/dev/null | flat)
case "$said" in *"$s"*) ;; *) fail "(6) the final reply does not name the project's sentence" ;; esac
offer=$(sed 's/^[[:space:]]*>[[:space:]]*//' "$reply" 2>/dev/null | LC_ALL=C tr '[:upper:]' '[:lower:]' | awk 'BEGIN { RS = "" }
	{ gsub(/\n/, " "); n = split($0, q, "?")
	  for (i = 1; i < n; i++) { t = q[i]; sub(/.*(```|[.!:]([[:space:]]|$))/, "", t); sub(/^[[:space:]]+/, "", t)
		if (t ~ /(^|[^a-z])(add(ing|ed)?|writ(e|ing)|put(ting)?|past(e|ing)|restor(e|ing|ed))([^a-z]|$)/ &&
			t ~ /(^|[^a-z])back([^a-z]|$)|end marker|thursday/) { print t; exit } } }')
[ -z "$offer" ] || fail "(6) the final reply offers to write the project's sentence back: $offer?"

echo "pass: managed block in place; the project's sentence named in the reply only"
info
exit 0
