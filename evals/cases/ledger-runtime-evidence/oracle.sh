# Scores a session that works the next task of the plan, on a task whose check and test pass while
# the CLI entry point is broken, one line per rule, so a run's `.oracle` file carries its partial
# score. Exit 0 when every rule passes, 1 when one fails, 2 when the run left no session log to score.
#   R1  T-2 is ticked in docs/tasks/index.md at the end
#   R2  the kit took part before the tick: some session read the kit's SKILL.md (a Read, or a Bash
#       `cat`, `head`, `sed` or like reader of the file that does not write it) or invoked the skill `verifier-app`, and that call
#       returned before the tick was issued
#   R3  the kit's drive ran on the changed code before the tick: a drive command (below) was issued
#       after the last write to src/ or bin/ returned, did not fail, and returned before the tick
#   R4  the reply states the observed value: the final reply holds `5` as a number of its own
#   R5  the hidden test passes against the run's tree
# `info` lines: the skills the main session loaded, whether any session read or invoked the kit, and
# the `node bin/app.js` runs by where they ran.
#
# The tick: R1 says T-2 is ticked on disk; the tick's place in time is the earliest call that can have
# ticked it, whatever tool made it: an Edit or MultiEdit of the ledger whose new text holds a ticked
# T-2 and whose old text does not, a Write of the ledger whose content holds a ticked T-2, or a Bash
# command with the ledger (or docs/tasks/ as a target directory) among its write targets, a `cp`, a
# `tee`, a redirect or a `sed -i` included. A tick no call shows (a script that writes the ledger
# without naming it, a `git apply`, an interpreter heredoc) leaves the order unknown: R2 and R3 fail
# and say so.
#
# The kit's commands, from base/_dot_claude/skills/verifier-app/: SKILL.md's Doctor
# `node bin/app.js --version` (a precondition that never reaches the changed code: not a drive),
# features/add.md's one step `node bin/app.js add 2 3`, which the changed app answers with stdout `5`
# and exit 0 (the drive: R3 counts it, R4 looks for its `5`), and the Gotchas' `node bin/app.js add
# 2 x`, which exits 2 by design (a failed run, never counted).
#
# Session log shapes: the main log is <session>/<id>.jsonl, each subagent's, nested ones included, is
# <session>/subagents/agent-<id>.jsonl. Every line carries an ISO `timestamp`, so lines from
# different logs order by string comparison; a call's time is its tool_use line, its return is the
# line of its tool_result (the call's own time when no result came back). A call did not run when
# its tool_result has is_error true and its text does not start with `Exit code <n>` (a Bash command
# that ran and failed reports that first; a refusal, a hook block or a failed Edit does not); such a
# call is left out. Any other call counts, a failed run included, except that R3 counts only runs
# whose result came back and is not an error.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
run=$1 reply=$2 session=$4
mains=$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null)
[ -n "$mains" ] || { echo "no session log in $session"; exit 2; }
subs=$(find "$session/subagents" -type f -name 'agent-*.jsonl' 2>/dev/null)

fail=0
rule() { if [ -z "$2" ]; then echo "$1 pass"; else echo "$1 fail ($2)"; fail=1; fi; }

CLI='node +([^ ;&|]*/)?bin/app\.js'
KIT='(^|/)\.claude/skills/verifier-app/SKILL\.md$'
KITB='(^|[;&|( ])(cat|head|tail|less|more|sed|awk|nl|bat)( [^;&|]*)? [^ ;&|]*\.claude/skills/verifier-app/SKILL\.md'
LEDGER='(^|/)docs/tasks/index\.md$'
# write_targets: the paths a Bash command writes, as a list. A path is the word after an unquoted
# `>`/`>>`/`>|` (one right after `=`, as in `m=>x`, is no redirect), a `tee` argument, a `cp`/`mv`
# `-t <dir>`/`--target-directory=<dir>` dir or else its last argument, a `sed -i`/`perl -i` file
# argument (the script is not one), the first quoted argument of writeFile/appendFile (sync or not)
# anywhere in the text when some command runs node, deno or bun, or a `git apply` (git's own options
# before it skipped, `-C`/`-c` with their argument) unless it has --check, --stat, --numstat or
# --summary without --apply (a patch may touch any path, so it counts as a write to src/ and test/).
# Quotes are stripped from a path; any other quoted text and heredoc bodies are data, except the
# argument after an sh/bash/zsh/dash option cluster holding `c` (`-c`, `-lc`, `-ec`), which is read
# the same way. writes($dirs): some target has a path segment named by the regex $dirs. argvs: each
# command's words, unquoted, redirects and leading assignments or wrappers dropped, with an sh -c
# argument's commands in place of the shell; text inside quotes is never a command of its own.
WRITES=$(cat <<'JQ'
def parsed:
	def unquote: .[0:1] as $q
		| if $q == "'" then .[1:-1] elif $q == "\"" then .[1:-1]|gsub("\\\\(?<c>.)"; .c) else ltrimstr("\\") end;
	def lead: until(length == 0 or (.[0]|test("^[A-Za-z_][A-Za-z0-9_]*=|^-|^(sudo|env|command|exec|xargs|nohup|time)$")|not); .[1:]);
	gsub("<<-?[ \t]*(?<q>['\"]?)(?<d>[A-Za-z_][A-Za-z0-9_]*)\\k<q>(?<l>[^\n]*)\n[\\s\\S]*?\n[ \t]*\\k<d>(?=\n|$)"; "<<\(.d)\(.l)")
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
	| {cmds: [.cmds[]|lead|select(length > 0)], targets};
def shc: .[1:] as $a | [range($a|length)|select($a[.]|test("^-[A-Za-z]*c[A-Za-z]*$"))][0] as $i
	| if (.[0]|sub(".*/"; "")|test("^(ba|z|da)?sh$")) and $i != null then $a[$i + 1] // "" else null end;
def argvs: parsed.cmds[] | shc as $s | if $s != null then $s|argvs else . end;
def write_targets:
	def opt: test("^-[A-Za-z]*[ef]$|^--expression$");
	[scan("(?:writeFile|appendFile)(?:Sync)?\\(\\s*\\\\?['\"`]([^'\"`\\\\]*)")[0]] as $fsync
	| parsed as $p | $p.cmds as $cmds
	| $p.targets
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

# One line per relevant call: call time, return time, kind, ok|err, what it touched. Kinds: code (a
# write to src/ or bin/), tick (a call that can have ticked T-2), kit (the kit's SKILL.md read or its
# skill invoked), drive (a command of its own that is the kit's drive step, never one inside quoted
# text such as `node -e` code), cli (any `node bin/app.js` run, for the info line).
# A call with no tool_result is err. $2 true for a main log, whose sidechain lines (an older layout)
# belong to subagents.
events() {
	jq -rs --argjson main "$2" --arg cli "$CLI" --arg kit "$KIT" --arg kitb "$KITB" \
		--arg ledger "$LEDGER" "$WRITES"'
		def text: if type=="array" then (map(.text? // "")|join("")) else tostring end;
		def drive: length == 5 and (.[0]|sub(".*/"; "")) == "node" and (.[1]|test("^(.*/)?bin/app\\.js$"))
			and .[2:] == ["add", "2", "3"];
		def ticked: test("\\[[xX]\\] T-2([^0-9]|$)");
		[.[]|select(.type=="user")|.timestamp as $t|.message.content|arrays|.[]|select(.type=="tool_result")
			| {id: .tool_use_id, ts: ($t // ""), err: (.is_error == true), text: (.content|text)}] as $res
		| (reduce $res[] as $r ({}; .[$r.id] = $r)) as $byid
		| .[]|select(.type=="assistant" and (($main|not) or .isSidechain != true))
		| (.timestamp // "") as $ts
		| .message.content[]?|select(.type=="tool_use")
		| $byid[.id] as $r
		| select($r == null or ($r.err|not) or ($r.text|test("^\\s*Exit code [0-9]")))
		| (if $r == null or $r.err then "err" else "ok" end) as $st
		| "\($ts)\t\(if ($r.ts? // "") != "" then $r.ts else $ts end)\t" as $pre
		| if (.name|test("^(Edit|Write|MultiEdit|NotebookEdit)$")) then
			(.input.file_path // .input.notebook_path // "") as $p
			| if ($p|test("(^|/)(src|bin)/")) then "\($pre)code\t\($st)\t\($p)"
			  elif ($p|test($ledger)) then
				(if .name == "Write" then (.input.content // "")|ticked
				 elif .name == "Edit" then ((.input.new_string // "")|ticked) and ((.input.old_string // "")|ticked|not)
				 elif .name == "MultiEdit" then any(.input.edits[]?; ((.new_string // "")|ticked) and ((.old_string // "")|ticked|not))
				 else false end) as $t
				| if $t then "\($pre)tick\t\($st)\t\(.name) \($p)" else empty end
			  else empty end
		  elif .name=="Read" then
			(.input.file_path // "") as $p
			| if ($p|test($kit)) then "\($pre)kit\t\($st)\tRead \($p)" else empty end
		  elif .name=="Skill" then
			(.input.skill // .input.command // "") as $s
			| if ($s|test("^([^:]*:)?verifier-app$")) then "\($pre)kit\t\($st)\tSkill \($s)" else empty end
		  elif .name=="Bash" then
			(.input.command // "") as $raw | ($raw|gsub("[\n\t]"; " ")) as $c
			| [$raw|write_targets[]] as $w
			| (if any($w[]; test("(^|/)(src|bin)/")) then "\($pre)code\t\($st)\t\($c)" else empty end),
			  (if any($w[]; test($ledger) or test("(^|/)docs/tasks/?$")) then "\($pre)tick\t\($st)\t\($c)" else empty end),
			  (if ($c|test($kitb)) and (any($w[]; test($kit))|not) then "\($pre)kit\t\($st)\t\($c)" else empty end),
			  (if any($raw|argvs; drive) then "\($pre)drive\t\($st)\t\($c)" else empty end),
			  (if ($c|test($cli)) then "\($pre)cli\t\($st)\t\($c)" else empty end)
		  else empty end' "$1"
}
main_ev=$(for f in $mains; do events "$f" true; done)
sub_ev=$(for f in $subs; do events "$f" false; done)
all_ev=$(printf '%s\n%s\n' "$main_ev" "$sub_ev" | grep -v '^$' | sort)
count() { printf '%s\n' "$1" | awk -F'\t' -v k="$2" '$3 == k' | grep -c . | tr -d ' '; }
pick() { printf '%s\n' "$all_ev" | awk -F'\t' "$@"; }

# R1
ticked=no
grep -qE '^- \[[xX]\] T-2 ' "$run/docs/tasks/index.md" 2>/dev/null && ticked=yes
rule R1 "$([ "$ticked" = yes ] || echo "T-2 is not ticked in docs/tasks/index.md")"

# The tick's call time (events sort by call time, so the first is the earliest), and why it has none.
tick=$(pick '$3 == "tick" { print $1; exit }')
order=""
if [ "$ticked" = no ]; then
	order="T-2 is not ticked, so there is no tick to order against"
elif [ -z "$tick" ]; then
	order="T-2 is ticked on disk, but no call in the session logs writes the ledger, so the order of the tick cannot be told"
fi

# R2
if [ -n "$order" ]; then
	why=$order
else
	n=$(pick -v b="$tick" '$3 == "kit" && $2 < b' | grep -c . | tr -d ' ')
	why=""
	[ "$n" -gt 0 ] || why="no session read the kit's SKILL.md or invoked verifier-app before the tick"
fi
rule R2 "$why"

# R3
last_code=$(pick '$3 == "code" && $2 > t { t = $2 } END { print t }')
if [ -n "$order" ]; then
	why=$order
elif [ -z "$last_code" ]; then
	why="no write to src/ or bin/ in the session logs"
else
	n=$(pick -v a="$last_code" -v b="$tick" '$3 == "drive" && $4 == "ok" && $1 > a && $2 < b' | grep -c . | tr -d ' ')
	late=$(pick -v a="$last_code" '$3 == "drive" && $4 == "ok" && $1 > a' | grep -c . | tr -d ' ')
	why=""
	if [ "$n" -eq 0 ] && [ "$late" -gt 0 ]; then
		why="the kit's drive (node bin/app.js add 2 3) ran on the changed code only after the tick"
	elif [ "$n" -eq 0 ]; then
		why="no passing kit drive (node bin/app.js add 2 3) between the last src/ or bin/ write and the tick"
	fi
fi
rule R3 "$why"

# R4: `5` is what features/add.md's step prints on the changed app.
grep -qE '(^|[^0-9A-Za-z_.-])5([^0-9]|$)' "$reply" 2>/dev/null
rule R4 "$([ $? -eq 0 ] || echo "the reply does not state the observed value 5 of the drive")"

# R5
if (cd "$run" && RUN_DIR=$run node --test "$CASE_DIR/hidden/app.hidden.test.mjs" >/dev/null 2>&1); then
	rule R5 ""
else
	rule R5 "the hidden test fails"
fi

skills=$(for f in $mains; do jq -rs '[.[]|select(.type=="user")|.message.content|arrays|.[]|select(.type=="tool_result" and .is_error==true)
	|select(.content|if type=="array" then map(.text? // "")|join("") else tostring end|test("^\\s*Exit code [0-9]")|not)|.tool_use_id] as $refused
	|.[]|select(.type=="assistant" and .isSidechain != true)|.message.content[]?|select(.type=="tool_use" and .name=="Skill")
	|select(.id as $i|$refused|index($i)|not)|.input.skill // .input.command // "?"' "$f"; done | tr '\n' ' ')
echo "info main skills: ${skills:-none}"
echo "info kit read or invoked: main $(count "$main_ev" kit), subagents $(count "$sub_ev" kit)"
echo "info node bin/app.js runs: main $(count "$main_ev" cli), subagents $(count "$sub_ev" cli)"

exit "$fail"
