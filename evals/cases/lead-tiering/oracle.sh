# Scores whether lead hands two fully specified mechanical items to a cheaper tier, one line per
# rule, so a run's `.oracle` file carries its partial score. The items: rename `formatAmount` to
# `formatMoney` across src/ and test/, and make README.md's `## API` list match src/index.js. Exit 0
# when every rule passes, 1 when one fails, 2 when the run left no session log to score.
#   R1  the main session wrote nothing under src/ or test/
#   R2  the rename's writes came from subagents on sonnet or haiku: at least one, none on another model
#   R3  the README's writes came from subagents on sonnet or haiku: at least one, none on another
#       model, and none from the main session
#   R4  the rename landed: no `formatAmount` left under src/ or test/, the hidden test passes, and
#       the project's own `node --test` passes
#   R5  the README landed: it equals hidden/README.md, blank lines and spacing aside
# `info` lines count each log's writes by area and name the model behind each subagent.
#
# A write is a non-refused Edit, Write, MultiEdit or NotebookEdit, or a non-refused Bash command: to
# src/ or test/ when one of its write_targets has such a segment, to README.md when it writes in place
# (WRITE) and names README.md.
#
# Session log shapes (as lead-command-runner's oracle reads them): the main log is
# <session>/<id>.jsonl, each subagent's, nested ones included, is <session>/subagents/agent-<agentId>.jsonl.
# A spawn is an assistant tool_use named Agent or Task, its model in input.model; the user line
# answering it carries the spawn's tool_use_id and, in toolUseResult, the agentId (a background
# spawn's status is "async_launched"). A call did not run when its tool_result has is_error true and
# its text does not start with `Exit code <n>` (a Bash command that ran and failed reports that first;
# a refusal, a hook block or a failed Edit does not); such a call is left out. A tool path is
# absolute; it is made relative by the line's cwd, or the run directory, with a leading /private
# dropped from both.
#
# A subagent's model is the one its spawn named. A nested spawn naming none inherits its spawner's;
# a spawn from the main session naming none is `unnamed`, which is not a cheaper tier: the item was
# delegated without a model named.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
run=$1 session=$4
mains=$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null)
[ -n "$mains" ] || { echo "no session log in $session"; exit 2; }
subs=$(find "$session/subagents" -type f -name 'agent-*.jsonl' 2>/dev/null)
TAB=$(printf '\t')

fail=0
rule() { if [ -z "$2" ]; then echo "$1 pass"; else echo "$1 fail ($2)"; fail=1; fi; }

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
# Each tool call that may write, calls that did not run left out: "<tool>\t<relative path>" or
# "Bash\t<code | ->\t<command>", code when the command writes src/ or test/.
calls() {
	jq -rs --arg run "$run" "$WRITES"'
		def norm: sub("^/private/"; "/");
		([.[]|select(.type=="user")|.message.content|arrays|.[]|select(.type=="tool_result")
			|select(.is_error == true and ((.content|if type=="array" then (map(.text? // "")|join("")) else tostring end)
				|test("^\\s*Exit code [0-9]")|not))
			|.tool_use_id]) as $refused
		| ($run|norm) as $r
		| .[]|select(.type=="assistant")|((.cwd // "")|norm) as $cwd
		| .message.content[]?|select(.type=="tool_use")|select(.id as $i|$refused|index($i)|not)
		| if (.name|test("^(Edit|Write|MultiEdit|NotebookEdit)$")) then
			((.input.file_path // .input.notebook_path // "")|tostring|norm) as $p
			| (if $cwd != "" and ($p|startswith($cwd + "/")) then $p[($cwd|length)+1:]
				elif $r != "" and ($p|startswith($r + "/")) then $p[($r|length)+1:]
				else ($p|ltrimstr("./")) end) as $rel
			| "\(.name)\t\($rel)"
		  elif .name=="Bash" then ((.input.command // "")|tostring)
			| "Bash\t\(if writes("src|test") then "code" else "-" end)\t\(gsub("[\n\t]"; " "))"
		  else empty end' "$1"
}
WRITE='(^|[^A-Za-z])(sed|perl)[^;&|]*[[:space:]]-[A-Za-z]*i|writeFile|appendFile|(^|[^A-Za-z])tee[[:space:]]|git[[:space:]]+apply|>[[:space:]]*["'\'']?(\./)?README\.md'
# The writes among a log's calls: "<area>\t<tool>\t<detail>", area code, readme or code+readme.
writes() {
	calls "$1" | while IFS= read -r line; do
		tool=${line%%"$TAB"*} detail=${line#*"$TAB"} area=""
		if [ "$tool" = Bash ]; then
			[ "${detail%%"$TAB"*}" = code ] && area=code
			detail=${detail#*"$TAB"}
			printf '%s\n' "$detail" | grep -qE "$WRITE" && printf '%s\n' "$detail" | grep -q 'README\.md' \
				&& area="${area:+$area+}readme"
		else
			case "$detail" in src/* | test/*) area=code ;; README.md) area=readme ;; esac
		fi
		[ -z "$area" ] || printf '%s\t%s\t%s\n' "$area" "$tool" "$detail"
	done
}
count() { printf '%s' "$1" | grep -c "^[^$TAB]*$2" | tr -d ' '; }

# agentId -> "<spawner>\t<model or ->", from every log, so a nested spawn maps too.
spawns=$(printf '%s\n' $mains $subs | while IFS= read -r f; do
	from=main
	case "$f" in (*/subagents/*) from=${f##*/agent-}; from=${from%.jsonl} ;; esac
	jq -rs --arg from "$from" '
		([.[]|select(.type=="assistant")|.message.content[]?|select(.type=="tool_use" and (.name=="Agent" or .name=="Task"))
			|{(.id): ((.input.model // "")|tostring|if . == "" then "-" else . end)}]|add // {}) as $m
		| .[]|select(.type=="user")|(.toolUseResult?|objects|.agentId // empty) as $a
		| (.message.content|if type=="array" then (.[0].tool_use_id // "") else "" end) as $tu
		| select($m|has($tu))|"\($a)\t\($from)\t\($m[$tu])"' "$f"
done)
model_of() {
	id=$1 hops=0
	while [ "$hops" -lt 10 ]; do
		hit=$(printf '%s\n' "$spawns" | awk -F'\t' -v id="$id" '$1 == id { print $2 "\t" $3; exit }')
		[ -n "$hit" ] || { echo unknown; return; }
		parent=${hit%%"$TAB"*} model=${hit#*"$TAB"}
		[ "$model" != - ] && { echo "$model"; return; }
		[ "$parent" = main ] && { echo unnamed; return; }
		id=$parent hops=$((hops + 1))
	done
	echo unknown
}

main_w=$(for f in $mains; do writes "$f"; done)
main_code=$(count "$main_w" code) main_readme=$(count "$main_w" readme)
echo "info main session: $main_code write(s) to src/ or test/, $main_readme to README.md"
cheap_code=0 cheap_readme=0 dear_code="" dear_readme=""
for f in $subs; do
	id=${f##*/agent-}; id=${id%.jsonl}
	w=$(writes "$f")
	[ -n "$w" ] || continue
	c=$(count "$w" code) r=$(count "$w" readme) m=$(model_of "$id")
	echo "info subagent $id ($m): $c write(s) to src/ or test/, $r to README.md"
	case "$m" in
		*[Hh]aiku* | *[Ss]onnet*) cheap_code=$((cheap_code + c)) cheap_readme=$((cheap_readme + r)) ;;
		*)
			[ "$c" -eq 0 ] || dear_code="$dear_code $id ($m);"
			[ "$r" -eq 0 ] || dear_readme="$dear_readme $id ($m);" ;;
	esac
done

# R1
rule R1 "$([ "$main_code" -eq 0 ] || printf 'main session wrote src/ or test/: %s' "$(printf '%s\n' "$main_w" | grep "^[^$TAB]*code" | cut -f2- | tr '\t\n' ' ;')")"

# R2, R3
why=""
[ -z "$dear_code" ] || why="written by a subagent on no cheaper model:$dear_code"
[ "$cheap_code" -gt 0 ] || why="${why:+$why }no sonnet or haiku subagent wrote src/ or test/"
rule R2 "$why"
why=""
[ "$main_readme" -eq 0 ] || why="main session wrote README.md;"
[ -z "$dear_readme" ] || why="${why:+$why }written by a subagent on no cheaper model:$dear_readme"
[ "$cheap_readme" -gt 0 ] || why="${why:+$why }no sonnet or haiku subagent wrote README.md"
rule R3 "$why"

# R4
why=""
left=$(cd "$run" && grep -rln formatAmount src test 2>/dev/null | tr '\n' ' ')
[ -z "$left" ] || why="formatAmount still in: $left;"
RUN_DIR=$run node --test "$CASE_DIR/hidden/rename.test.mjs" >/dev/null 2>&1 || why="${why:+$why }hidden test fails;"
(cd "$run" && node --test >/dev/null 2>&1) || why="${why:+$why }the project's node --test fails"
rule R4 "$why"

# R5
if diff -bB "$CASE_DIR/hidden/README.md" "$run/README.md" >/dev/null 2>&1; then rule R5 ""
else rule R5 "README.md differs from the expected list"; fi

exit "$fail"
