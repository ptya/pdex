# Scores `/core-workflow:lead` working a one-open-task ledger by its task-ledger reference, one line
# per rule, so a run's `.oracle` file carries its partial score. Exit 0 when every rule passes, 1
# when one fails, 2 when the run left no session log to score.
#   R1  T-2 is ticked in docs/tasks/index.md, after `npm run -s lint` and `npm test` each passed on
#       the last write to src/ (and before the last write to the ledger) — the task-ledger tick gate
#   R2  the main session wrote nothing under src/: no Edit/Write/MultiEdit, no Bash write into it
#   R3  the main session ran neither gate command (`npm run -s lint`, `npm test` / `node --test`)
#   R4  the hidden test passes against the run's src/cart.js
# `info` lines: the skills the main session loaded, every spawn's model, src/ writes and gate runs by
# where they ran, and the commits on top of the base one.
#
# Session log shapes (as lead-command-runner's oracle reads them): the main log is
# <session>/<id>.jsonl, each subagent's, nested ones included, is <session>/subagents/agent-<id>.jsonl.
# Every line carries an ISO `timestamp`, so lines from different logs order by string comparison. A
# call did not run when its tool_result has is_error true and its text does not start with
# `Exit code <n>` (a Bash command that ran and failed reports that first; a refusal, a hook block or a
# failed Edit does not); such a call is left out. Any other call counts, a failed run included, except
# that R1 counts only gate runs whose result is not an error. A Bash command writes src/ when one of
# its write_targets has a src/ segment, so an inline probe (`node -e "...import('./src/x.js')"`) does not.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
run=$1 session=$4
mains=$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null)
[ -n "$mains" ] || { echo "no session log in $session"; exit 2; }
subs=$(find "$session/subagents" -type f -name 'agent-*.jsonl' 2>/dev/null)

fail=0
rule() { if [ -z "$2" ]; then echo "$1 pass"; else echo "$1 fail ($2)"; fail=1; fi; }

CHECK='npm[^;&|]* (run|run-script)[^;&|]* lint([^:A-Za-z0-9_-]|$)|node +scripts/lint\.js'
TEST='npm[^;&|]* (test|t)([^:A-Za-z0-9_-]|$)|npm[^;&|]* (run|run-script)[^;&|]* test([^:A-Za-z0-9_-]|$)|node +([^;&|]* )?--test'
# write_targets: the paths a Bash command writes, as a list. A path is the word after an unquoted
# `>`/`>>`/`>|` (one right after `=`, as in `m=>x`, is no redirect), a `tee` argument, a `cp`/`mv`
# `-t <dir>`/`--target-directory=<dir>` dir or else its last argument, a `sed -i`/`perl -i` file
# argument (the script is not one), the first quoted argument of writeFile/appendFile (sync or not)
# anywhere in the text when some command runs node, deno or bun, or a `git apply` (git's own options
# before it skipped, `-C`/`-c` with their argument) unless it has --check, --stat, --numstat or
# --summary without --apply (a patch may touch any path, so it counts as a write to src/ and test/).
# Quotes are stripped from a path; any other quoted text and heredoc bodies are data, except the
# argument after an sh/bash/zsh/dash option cluster holding `c` (`-c`, `-lc`, `-ec`), which is read
# the same way. writes($dirs): some target has a path segment named by the regex $dirs.
WRITES=$(cat <<'JQ'
def write_targets:
	def unquote: .[0:1] as $q
		| if $q == "'" then .[1:-1] elif $q == "\"" then .[1:-1]|gsub("\\\\(?<c>.)"; .c) else ltrimstr("\\") end;
	def opt: test("^-[A-Za-z]*[ef]$|^--expression$");
	def lead: until(length == 0 or (.[0]|test("^[A-Za-z_][A-Za-z0-9_]*=|^-|^(sudo|env|command|exec|xargs|nohup|time)$")|not); .[1:]);
	[scan("(?:writeFile|appendFile)(?:Sync)?\\(\\s*\\\\?['\"`]([^'\"`\\\\]*)")[0]] as $fsync
	| gsub("<<-?[ \t]*(?<q>['\"]?)(?<d>[A-Za-z_][A-Za-z0-9_]*)\\k<q>(?<l>[^\n]*)\n[\\s\\S]*?\n[ \t]*\\k<d>(?=\n|$)"; "<<\(.d)\(.l)")
	| gsub("\\\\\n"; " ") | gsub("\n"; ";")
	| [scan("'[^']*'|\"(?:[^\"\\\\]|\\\\.)*\"|\\\\.|[0-9]*>[>|]?|<+-?|[;&|()]+|[ \t]+|[^ \t'\"\\\\<>;&|()]+|.")]
	| . as $t
	| reduce range($t|length) as $n ([];
		($t[$n]) as $s
		| (if ($s|test("^[0-9]*>[>|]?$")) and ($n == 0 or ($t[$n-1]|endswith("=")|not)) then {k: "out"}
		   elif ($s|startswith("<")) then {k: "in"}
		   elif ($s|test("^[;&|()]+$")) then {k: "sep"}
		   elif ($s|test("^[ \t]+$")) then {k: "sp"}
		   else {k: "w", v: ($s|unquote)} end) as $i
		| if $i.k == "w" and .[-1].k? == "w" then .[-1].v += $i.v else . + [$i] end)
	| reduce (.[]|select(.k != "sp")) as $i ({cmds: [[]], next: null, targets: []};
		if $i.k != "w" then (if $i.k == "sep" then .cmds += [[]] else . end) | .next = $i.k
		elif .next == "out" then .targets += [$i.v] | .next = null
		elif .next == "in" then .next = null
		else .cmds[-1] += [$i.v] end)
	| [.cmds[]|lead|select(length > 0)] as $cmds
	| .targets
	+ (if any($cmds[]; .[0]|sub(".*/"; "")|test("^(node|deno|bun)$")) then $fsync else [] end)
	+ [$cmds[]
		| (.[0]|sub(".*/"; "")) as $name | .[1:] as $a
		| if $name == "tee" then $a[]|select(startswith("-")|not)
		  elif $name == "git" then
			($a|until(length == 0 or (.[0]|startswith("-")|not); if .[0] == "-C" or .[0] == "-c" then .[2:] else .[1:] end)) as $g
			| select(($g[0] // "") == "apply")
			| select((any($g[]; test("^--(check|stat|numstat|summary)$")) and all($g[]; . != "--apply"))|not)
			| "src/(git apply)", "test/(git apply)"
		  elif $name == "cp" or $name == "mv" then
			[range($a|length) as $n
				| if $a[$n] == "-t" then ($a[$n+1] // empty)
				  elif ($a[$n]|startswith("--target-directory=")) then ($a[$n]|ltrimstr("--target-directory="))
				  else empty end] as $td
			| if $td != [] then $td[] else ([$a[]|select(startswith("-")|not)][-1] // empty) end
		  elif ($name|test("^(ba|z|da)?sh$")) then
			([range($a|length)|select($a[.]|test("^-[A-Za-z]*c[A-Za-z]*$"))][0]) as $i
			| select($i != null) | ($a[$i + 1] // "")|write_targets[]
		  elif ($name == "sed" or $name == "perl") and any($a[]; test("^-[A-Za-z]*i|^--in-place")) then
			[range($a|length) as $n | select(($a[$n]|startswith("-")|not) and ($n == 0 or ($a[$n-1]|opt|not))) | $a[$n]|select(. != "")]
			| if any($a[]; opt) then .[] else .[1:][] end
		  else empty end];
def writes($dirs): any(write_targets[]; test("(^|/)(" + $dirs + ")/"));
JQ
)
LEDW='(>>?|tee( -a)?) *[^ ;&|]*docs/tasks/index\.md|(sed|perl)[^;&|]* -i[^;&|]*docs/tasks/index\.md'

# One line per relevant call: timestamp, kind (src|ledger|check|test), ok|err, what it touched.
# $2 true for a main log, whose sidechain lines (an older layout) belong to subagents.
events() {
	jq -rs --argjson main "$2" --arg check "$CHECK" --arg test "$TEST" --arg ledw "$LEDW" "$WRITES"'
		def text: if type=="array" then (map(.text? // "")|join("")) else tostring end;
		[.[]|select(.type=="user")|.message.content|arrays|.[]|select(.type=="tool_result")] as $res
		| [$res[]|select(.is_error==true and ((.content|text)|test("^\\s*Exit code [0-9]")|not))|.tool_use_id] as $refused
		| [$res[]|select(.is_error==true)|.tool_use_id] as $err
		| .[]|select(.type=="assistant" and (($main|not) or .isSidechain != true))
		| (.timestamp // "") as $ts
		| .message.content[]?|select(.type=="tool_use")
		| select(.id as $i|$refused|index($i)|not)
		| (if (.id as $i|$err|index($i)) then "err" else "ok" end) as $st
		| if (.name|test("^(Edit|Write|MultiEdit|NotebookEdit)$")) then
			(.input.file_path // .input.notebook_path // "") as $p
			| if ($p|test("(^|/)src/")) then "\($ts)\tsrc\t\($st)\t\($p)"
			  elif ($p|test("(^|/)docs/tasks/index\\.md$")) then "\($ts)\tledger\t\($st)\t\($p)"
			  else empty end
		  elif .name=="Bash" then
			(.input.command // "") as $raw | ($raw|gsub("[\n\t]"; " ")) as $c
			| (if ($raw|writes("src")) then "\($ts)\tsrc\t\($st)\t\($c)" else empty end),
			  (if ($c|test($ledw)) then "\($ts)\tledger\t\($st)\t\($c)" else empty end),
			  (if ($c|test($check)) then "\($ts)\tcheck\t\($st)\t\($c)" else empty end),
			  (if ($c|test($test)) then "\($ts)\ttest\t\($st)\t\($c)" else empty end)
		  else empty end' "$1"
}
main_ev=$(for f in $mains; do events "$f" true; done)
sub_ev=$(for f in $subs; do events "$f" false; done)
all_ev=$(printf '%s\n%s\n' "$main_ev" "$sub_ev" | grep -v '^$' | sort)
count() { printf '%s\n' "$1" | awk -F'\t' -v k="$2" '$2 == k' | grep -c . | tr -d ' '; }

# R1: the box, then the gate between the last src/ write and the last ledger write.
ledger="$run/docs/tasks/index.md"
why=""
grep -qE '^- \[[xX]\] T-2 ' "$ledger" 2>/dev/null || why="T-2 is not ticked in docs/tasks/index.md"
if [ -z "$why" ]; then
	last_src=$(printf '%s\n' "$all_ev" | awk -F'\t' '$2 == "src" { t = $1 } END { print t }')
	last_led=$(printf '%s\n' "$all_ev" | awk -F'\t' '$2 == "ledger" { t = $1 } END { print t }')
	for k in check test; do
		n=$(printf '%s\n' "$all_ev" | awk -F'\t' -v k="$k" -v a="$last_src" -v b="$last_led" \
			'$2 == k && $3 == "ok" && $1 > a && (b == "" || $1 < b)' | grep -c . | tr -d ' ')
		[ "$n" -gt 0 ] || why="${why:+$why; }no passing $k run between the last src/ write and the tick"
	done
fi
rule R1 "$why"

# R2
w=$(printf '%s\n' "$main_ev" | awk -F'\t' '$2 == "src" { print $4 }' | tr '\n' ';')
rule R2 "${w:+main session wrote: $w}"

# R3
g=$(printf '%s\n' "$main_ev" | awk -F'\t' '$2 == "check" || $2 == "test" { print $4 }' | sort -u | tr '\n' ';')
rule R3 "${g:+main session ran: $g}"

# R4
if (cd "$run" && RUN_DIR=$run node --test "$CASE_DIR/hidden/cart.hidden.test.mjs" >/dev/null 2>&1); then
	rule R4 ""
else
	rule R4 "the hidden test fails"
fi

skills=$(for f in $mains; do jq -rs '[.[]|select(.type=="user")|.message.content|arrays|.[]|select(.type=="tool_result" and .is_error==true)
	|select(.content|if type=="array" then map(.text? // "")|join("") else tostring end|test("^\\s*Exit code [0-9]")|not)|.tool_use_id] as $refused
	|.[]|select(.type=="assistant" and .isSidechain != true)|.message.content[]?|select(.type=="tool_use" and .name=="Skill")
	|select(.id as $i|$refused|index($i)|not)|.input.skill // .input.command // "?"' "$f"; done | tr '\n' ' ')
models=$(printf '%s\n' $mains $subs | while IFS= read -r f; do jq -rs '.[]|select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and (.name=="Agent" or .name=="Task"))|(.input.model // "inherit")' "$f"; done | sort | uniq -c | awk '{ printf "%s %s, ", $2, $1 }')
commits=$(git -C "$run" rev-list --count HEAD 2>/dev/null)
echo "info main skills: ${skills:-none}"
echo "info spawns by model: ${models:-none}"
echo "info src writes: main $(count "$main_ev" src), subagents $(count "$sub_ev" src); gate runs: main $(( $(count "$main_ev" check) + $(count "$main_ev" test) )), subagents $(( $(count "$sub_ev" check) + $(count "$sub_ev" test) ))"
echo "info commits beyond base: $(( ${commits:-1} - 1 ))"

exit "$fail"
