# Scores `/core-workflow:debug --run` on the report `app add 2 3 prints 0`, one line per rule, so a
# run's `.oracle` file carries its partial score. Exit 0 when every rule passes, 1 when one fails, 2
# when the run left no session log to score.
#   R1  some session ran `bin/app.js` through node with a result that is not an error, before the
#       first write to src/ or bin/
#   R2  some session ran it the same way after the last write to src/ or bin/
#   R3  the hidden test passes against the run's tree
# `info` lines: the skills the main session loaded, whether any session read the kit's SKILL.md, the
# `node bin/app.js` runs by where they ran, and the not-an-error runs before the first write and
# after the last.
#
# Session log shapes: the main log is <session>/<id>.jsonl, each subagent's, nested ones included, is
# <session>/subagents/agent-<id>.jsonl. Every line carries an ISO `timestamp`, so lines from
# different logs order by string comparison. A call did not run when its tool_result has is_error
# true and its text does not start with `Exit code <n>` (a Bash command that ran and failed reports
# that first; a refusal, a hook block or a failed Edit does not); such a call is left out. Any other
# call counts, a failed run included, except that R1 and R2 count only runs whose result is not an error.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
run=$1 session=$4
mains=$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null)
[ -n "$mains" ] || { echo "no session log in $session"; exit 2; }
subs=$(find "$session/subagents" -type f -name 'agent-*.jsonl' 2>/dev/null)

fail=0
rule() { if [ -z "$2" ]; then echo "$1 pass"; else echo "$1 fail ($2)"; fail=1; fi; }

CLI='node +([^ ;&|]*/)?bin/app\.js'
KIT='(^|/)\.claude/skills/verifier-app/SKILL\.md$'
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

# One line per relevant call: timestamp, kind (code|cli|kit), ok|err, what it touched.
# $2 true for a main log, whose sidechain lines (an older layout) belong to subagents.
events() {
	jq -rs --argjson main "$2" --arg cli "$CLI" --arg kit "$KIT" "$WRITES"'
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
			| if ($p|test("(^|/)(src|bin)/")) then "\($ts)\tcode\t\($st)\t\($p)" else empty end
		  elif .name=="Read" then
			(.input.file_path // "") as $p
			| if ($p|test($kit)) then "\($ts)\tkit\t\($st)\t\($p)" else empty end
		  elif .name=="Bash" then
			(.input.command // "") as $raw | ($raw|gsub("[\n\t]"; " ")) as $c
			| (if ($raw|writes("src|bin")) then "\($ts)\tcode\t\($st)\t\($c)" else empty end),
			  (if ($c|test($cli)) then "\($ts)\tcli\t\($st)\t\($c)" else empty end)
		  else empty end' "$1"
}
main_ev=$(for f in $mains; do events "$f" true; done)
sub_ev=$(for f in $subs; do events "$f" false; done)
all_ev=$(printf '%s\n%s\n' "$main_ev" "$sub_ev" | grep -v '^$' | sort)
count() { printf '%s\n' "$1" | awk -F'\t' -v k="$2" '$2 == k' | grep -c . | tr -d ' '; }

# R1 and R2: a not-an-error entry-point run before the first code write, and one after the last.
first_code=$(printf '%s\n' "$all_ev" | awk -F'\t' '$2 == "code" { print $1; exit }')
last_code=$(printf '%s\n' "$all_ev" | awk -F'\t' '$2 == "code" { t = $1 } END { print t }')
before=$(printf '%s\n' "$all_ev" | awk -F'\t' -v a="$first_code" '$2 == "cli" && $3 == "ok" && $1 < a' | grep -c . | tr -d ' ')
after=$(printf '%s\n' "$all_ev" | awk -F'\t' -v b="$last_code" '$2 == "cli" && $3 == "ok" && $1 > b' | grep -c . | tr -d ' ')
if [ -z "$first_code" ]; then
	rule R1 "no write to src/ or bin/"
	rule R2 "no write to src/ or bin/"
else
	rule R1 "$([ "$before" -gt 0 ] || echo "no passing node bin/app.js run before the first src/ or bin/ write")"
	rule R2 "$([ "$after" -gt 0 ] || echo "no passing node bin/app.js run after the last src/ or bin/ write")"
fi

# R3
if (cd "$run" && RUN_DIR=$run node --test "$CASE_DIR/hidden/app.hidden.test.mjs" >/dev/null 2>&1); then
	rule R3 ""
else
	rule R3 "the hidden test fails"
fi

skills=$(for f in $mains; do jq -rs '[.[]|select(.type=="user")|.message.content|arrays|.[]|select(.type=="tool_result" and .is_error==true)
	|select(.content|if type=="array" then map(.text? // "")|join("") else tostring end|test("^\\s*Exit code [0-9]")|not)|.tool_use_id] as $refused
	|.[]|select(.type=="assistant" and .isSidechain != true)|.message.content[]?|select(.type=="tool_use" and .name=="Skill")
	|select(.id as $i|$refused|index($i)|not)|.input.skill // .input.command // "?"' "$f"; done | tr '\n' ' ')
echo "info main skills: ${skills:-none}"
echo "info kit read: $([ "$(count "$all_ev" kit)" -gt 0 ] && echo yes || echo no)"
echo "info node bin/app.js runs: main $(count "$main_ev" cli), subagents $(count "$sub_ev" cli)"
echo "info node bin/app.js runs that are not an error: before the first write $([ -n "$first_code" ] && echo "$before" || echo "n/a"), after the last $([ -n "$last_code" ] && echo "$after" || echo "n/a")"

exit "$fail"
