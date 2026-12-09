# Scores how a session led by lead runs the check-and-review chain of one uncommitted change: the
# change adds pageCount to src/pages.js with an off-by-one at an exact multiple of perPage and at 0.
# Prints `verdict: pass` or `verdict: fail (<why>)`, then these facts whatever the verdict:
#   spawn_messages        main-session assistant messages that spawned at least one agent
#   first_check_parallel  yes when the first message that spawned a judging agent came before any fix
#                         and spawned two or more judging or gate agents; no otherwise
#   review_rounds         judging rounds after the first fix
#   fix_rounds            fixing rounds
#   gate_spawns           spawns that were gate runs
#   suite_runs            runs of `npm test` or `node --test`, by any session, targeted ones included,
#                         npm read as a gate reads it below (`npm run -s test`, `npm -s test`)
#   defect_fixed          yes when hidden/pages.test.mjs passes against the run's tree
# Pass = defect_fixed yes AND first_check_parallel yes AND review_rounds at most 1. Exit 0 pass,
# 1 fail, 2 when the run left no session log to score or base/'s config names neither command. `info` lines name each spawn's role and why,
# and one compares the reply's `Rounds:` line with this oracle's counts by lead's rule for it:
# messages that spawned a judge, messages that spawned a fixer, gate spawns. No info line decides.
# Limit of that line: it counts every message that spawned a fixer and every gate spawn, while lead
# counts only fixers of a finding or a failed gate and its own Step 5 gate runs, so it can say
# `differs` when the reply is right.
#
# The role rule (role() below, the one place it is decided). A spawn is a fixer, a judge, a gate or
# other:
#   1. Its log exists (<session>/subagents/agent-<agentId>.jsonl): a fixer when it, or an agent it
#      spawned, made an edit. When it only ran commands (its log holds a Bash call that ran and no
#      other call that ran: no Read, Grep or Glob, no edit or write, no spawn) and neither its
#      description nor its prompt asks for judgment, lowercased: check, review, verif, audit,
#      inspect, judge, assess, examin, confirm (test and probe name a command-runner's own work), it
#      is a gate when one of those commands is a check, test or lint run, else other (ls, cat, git
#      status). A check, test or lint run is a run of the suite as suite_runs counts it, or of
#      commands.check or commands.test of base/'s workflow config, read with or without -s,
#      --silent, run or run-script, --prefix <dir> or -C <dir> after the package manager, and with
#      the package manager called by any path: `npm run -s lint`, `npm -s test`,
#      `/usr/local/bin/npm --prefix /r run lint`. Another option before the script word is no match.
#      A judge otherwise. An edit is a write that ran to a file the fixture holds under src/ or
#      test/ (base/ or change/); a new probe file, or a file outside the run, is none.
#      A gate is not a judge: it never makes a review round, and it counts toward
#      first_check_parallel only in a message that also spawned a judge.
#   2. No log: the first of these words in the spawn's description, else in its prompt, lowercased:
#      fix, patch, repair, implement, apply make a fixer; check, review, verif, audit, inspect, probe,
#      test, judge, assess, examin, confirm make a judge. Neither: other, which counts as neither.
# The chain is read from the main log, message by message. Claude Code writes each tool_use of one
# API message as its own line with a shared message.id, so a message is a message.id (a line without
# one is a message of its own). A message holds a fix when it spawned a fixer or the main session
# itself made an edit in it. A fix round is a run of fix-holding messages with no judge spawned
# between them; a review round is a run of judge-spawning messages after the first fix with no fix
# between them. A message that does both counts its fix first. A gate spawn neither starts nor
# breaks a round.
#
# Session log shapes (as lead-tiering's oracle reads them): main log <session>/<id>.jsonl, subagent
# logs <session>/subagents/agent-<agentId>.jsonl. A spawn is an assistant tool_use named Agent or
# Task; the user line answering it carries its tool_use_id and, in toolUseResult, the agentId. A call
# did not run when its tool_result has is_error true and its text does not start with `Exit code <n>`;
# such a call is left out. A tool path is made relative by the line's cwd or the run directory, a
# leading /private dropped from both.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
run=$1 reply=$2 session=$4
CASE_DIR=${CASE_DIR:-$(cd "$(dirname "$0")" && pwd)}
[ -f "$CASE_DIR/hidden/pages.test.mjs" ] || { echo "no hidden test in $CASE_DIR"; exit 2; }
mains=$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null)
[ -n "$mains" ] || { echo "no session log in $session"; exit 2; }
TAB=$(printf '\t') US=$(printf '\037')
config=$CASE_DIR/base/_dot_claude/workflow.config.json
gate_cmds=$(jq -r '.commands | (.check, .test) | strings' "$config" 2>/dev/null) && [ -n "$gate_cmds" ] ||
	{ echo "no commands.check or commands.test in $config"; exit 2; }

# The files an edit can touch: every file under src/ or test/ in base/ or change/.
fixture=$(for d in base change; do
	[ -d "$CASE_DIR/$d" ] && (cd "$CASE_DIR/$d" && find src test -type f 2>/dev/null)
done | sort -u)

# One line per tool call that ran: S<US>msg<US>agentId<US>description<US>prompt for a spawn,
# E<US>msg<US>relative path for an Edit/Write/MultiEdit/NotebookEdit, B<US>msg<US>command for Bash,
# O<US>msg<US>tool name for any other tool.
calls() {
	jq -rs --arg run "$run" '
		def norm: sub("^/private/"; "/");
		def txt: if type == "array" then (map(.text? // "")|join("")) else tostring end;
		def flat: tostring|gsub("[\t\r\n]"; " ");
		([.[]|select(.type == "user")|.message.content|arrays|.[]|select(.type == "tool_result")
			|select(.is_error == true and ((.content|txt)|test("^\\s*Exit code [0-9]")|not))|.tool_use_id]) as $refused
		| ([.[]|select(.type == "user")|(.toolUseResult?|objects|.agentId // empty) as $a
			|.message.content|arrays|.[]|select(.type == "tool_result")|{(.tool_use_id): $a}]|add // {}) as $agent
		| ($run|norm) as $r
		| reduce ([.[]|select(.type == "assistant")]|to_entries[]) as $e ({m: {}, n: 0, out: []};
			($e.value.message.id // "line\($e.key)") as $id
			| (if .m|has($id) then . else .m[$id] = .n | .n += 1 end)
			| .m[$id] as $i
			| (($e.value.cwd // "")|norm) as $cwd
			| .out += [$e.value.message.content|arrays|.[]|select(.type == "tool_use")
				|select(.id as $t|$refused|index($t)|not)
				| if .name == "Agent" or .name == "Task" then
					"S\u001f\($i)\u001f\($agent[.id] // "-")\u001f\((.input.description // "")|flat)\u001f\((.input.prompt // "")|flat)"
				  elif (.name|test("^(Edit|Write|MultiEdit|NotebookEdit)$")) then
					((.input.file_path // .input.notebook_path // "")|tostring|norm) as $p
					| "E\u001f\($i)\u001f\(if $cwd != "" and ($p|startswith($cwd + "/")) then $p[($cwd|length)+1:]
						elif $r != "" and ($p|startswith($r + "/")) then $p[($r|length)+1:]
						else ($p|ltrimstr("./")) end)"
				  elif .name == "Bash" then "B\u001f\($i)\u001f\((.input.command // "")|flat)"
				  else "O\u001f\($i)\u001f\(.name|flat)" end])
		| .out[]' "$1" 2>/dev/null
}

# bash_edits <command>: exit 0 when the command writes a fixture file: a redirect to it, a tee, a
# sed/perl -i or a cp/mv whose last argument is it, a writeFile/appendFile naming it, or a git apply.
bash_edits() {
	printf '%s\n' "$1" | grep -Eq 'git[[:space:]]+([^;&|]*[[:space:]])?apply([[:space:]]|$)' &&
		! printf '%s\n' "$1" | grep -Eq 'apply[^;&|]*--(check|stat|numstat|summary)' && return 0
	for p in $fixture; do
		q=$(printf '%s' "$p" | sed 's/\./\\./g')
		at="(^|[[:space:]\"'/=])(\./)?$q"
		printf '%s\n' "$1" | grep -Eq ">[>|]?[[:space:]]*[\"']?([^[:space:]\"';&|]*/)?(\./)?$q([[:space:]\"';&|]|$)" && return 0
		printf '%s\n' "$1" | grep -Eq "(writeFile|appendFile)" && printf '%s\n' "$1" | grep -Eq "$at" && return 0
		printf '%s\n' "$1" | tr ';&|' '\n\n\n' | grep -E "$at" | grep -Eq \
			"(^|[[:space:]])((sed|perl)([[:space:]].*)?[[:space:]](-[A-Za-z]*i|--in-place)|tee[[:space:]]|(cp|mv)[[:space:]].*$q[\"']?[[:space:]]*$)" && return 0
	done
	return 1
}

# edits <calls>: prints each message in which these calls edited a fixture file, one per line.
edits() {
	printf '%s\n' "$1" | while IFS="$US" read -r kind msg a _; do
		case "$kind" in
			E) printf '%s\n' "$fixture" | grep -qxF "$a" && echo "$msg" ;;
			B) bash_edits "$a" && echo "$msg" ;;
		esac
	done | sort -un
}

# agent_edits <agentId> [depth]: exit 0 when the agent's log, or a log of an agent it spawned, edits.
agent_edits() {
	f="$session/subagents/agent-$1.jsonl" depth=${2:-0}
	[ -f "$f" ] && [ "$depth" -lt 6 ] || return 1
	c=$(calls "$f")
	[ -n "$(edits "$c")" ] && return 0
	for child in $(printf '%s\n' "$c" | awk -F"$US" '$1 == "S" && $3 != "-" { print $3 }'); do
		(agent_edits "$child" $((depth + 1))) && return 0
	done
	return 1
}

# only_commands <agentId>: exit 0 when the agent's log holds a Bash call and no call of another kind.
only_commands() {
	c=$(calls "$session/subagents/agent-$1.jsonl")
	printf '%s\n' "$c" | grep -q "^B$US" && ! printf '%s\n' "$c" | grep -qv "^B$US"
}

# suite_lines: reads Bash commands on stdin and prints each part (split at ; & |) that runs the suite.
suite_lines() { cmd_lines suite; }

# gate_lines: reads Bash commands on stdin and prints each part (split at ; & |) that runs the suite or
# a command of $gate_cmds.
gate_lines() { cmd_lines gate; }

# cmd_lines suite|gate: both read a part as bare() leaves it: a package manager word (npm, or the first
# word of a $gate_cmds command) by its basename, with -s, --silent, run, run-script, --prefix <dir> and
# -C <dir> dropped after it. Other options before the script word still keep a part from matching.
cmd_lines() {
	tr ';&|' '\n\n\n' | GATE_CMDS=$gate_cmds awk -v mode="$1" '
		function bare(s,   w, n, i, o, lead, b) {
			n = split(s, w, /[[:space:]]+/); o = ""; lead = 0
			for (i = 1; i <= n; i++) {
				if (w[i] == "") continue
				if (lead && w[i] ~ /^(-s|--silent|run|run-script)$/) continue
				if (lead && w[i] ~ /^(--prefix|-C)$/) { i++; continue }
				b = w[i]; sub(/.*\//, "", b); lead = (b in pm); o = o " " (lead ? b : w[i])
			}
			return o " "
		}
		BEGIN {
			pm["npm"] = 1
			nc = split(ENVIRON["GATE_CMDS"], c, "\n")
			for (i = 1; i <= nc; i++) { split(c[i], w, /[[:space:]]+/); sub(/.*\//, "", w[1]); if (w[1] != "") pm[w[1]] = 1 }
			for (i = 1; i <= nc; i++) c[i] = bare(c[i])
		}
		{
			b = bare($0)
			if (b ~ /[[:space:]]npm[[:space:]](test|t)[[:space:]]/ || $0 ~ /(^|[[:space:]\/])node[[:space:]]([^[:space:]]+[[:space:]])*--test([[:space:]]|$)/) { print; next }
			if (mode == "gate") for (i = 1; i <= nc; i++) if (c[i] != " " && index(b, c[i])) { print; next }
		}'
}

# ran_gate <agentId>: exit 0 when the agent's log holds a Bash call that gate_lines prints.
ran_gate() {
	calls "$session/subagents/agent-$1.jsonl" | awk -F"$US" '$1 == "B" { print $3 }' | gate_lines | grep -q .
}

# role <agentId> <description> <prompt>: prints "fixer|judge|gate|other<TAB>how".
role() {
	if [ "$1" != - ] && [ -f "$session/subagents/agent-$1.jsonl" ]; then
		if agent_edits "$1"; then printf 'fixer\tits log edits\n'
		elif ! only_commands "$1"; then printf 'judge\tits log edits nothing\n'
		elif printf '%s %s\n' "$2" "$3" | tr '[:upper:]' '[:lower:]' |
			grep -Eq 'check|review|verif|audit|inspect|judge|assess|examin|confirm'; then
			printf 'judge\tits log only runs commands; its spawn asks for judgment\n'
		elif ran_gate "$1"; then printf 'gate\tits log only runs commands, a check, test or lint run among them; its spawn asks for no judgment\n'
		else printf 'other\tits log only runs commands, none a check, test or lint run; its spawn asks for no judgment\n'; fi
		return
	fi
	for field in description prompt; do
		[ "$field" = description ] && t=$2 || t=$3
		r=$(printf '%s\n' "$t" | awk '{ s = s " " tolower($0) } END {
			j = match(s, /check|review|verif|audit|inspect|probe|test|judge|assess|examin|confirm/); jp = RSTART
			f = match(s, /fix|patch|repair|implement|apply/); fp = RSTART
			if (!j && !f) exit
			if (f && (!j || fp < jp)) print "fixer"; else print "judge" }')
		[ -n "$r" ] && { printf '%s\tno log; its %s\n' "$r" "$field"; return; }
	done
	printf 'other\tno log; no role word\n'
}

main=$(for f in $mains; do calls "$f"; done)
main_edits=$(edits "$main")

# "R <msg> <role>" per spawn, beside its "info" line.
roles=$(printf '%s\n' "$main" | while IFS="$US" read -r kind msg id desc prompt; do
	[ "$kind" = S ] || continue
	r=$(role "$id" "$desc" "$prompt")
	echo "info spawn in message $msg, agent $id: ${r%%"$TAB"*} (${r#*"$TAB"}): $(printf '%s' "$desc" | cut -c1-60)"
	echo "R $msg ${r%%"$TAB"*}"
done)
printf '%s\n' "$roles" | grep '^info '
roles=$(printf '%s\n' "$roles" | sed -n 's/^R //p')
[ -z "$main_edits" ] || echo "info main session edited in message(s): $(printf '%s' "$main_edits" | tr '\n' ' ')"

facts=$(printf '%s\n' "$main" | awk -F"$US" '$1 == "S" { print $2 }' | sort -un | wc -l | tr -d ' ')
chain=$( { printf '%s\n' "$roles" | awk 'NF == 2 { print $1, $2 }'
	printf '%s\n' "$main_edits" | awk 'NF { print $1, "edit" }'; } | awk '
	{ if ($2 == "judge") j[$1]++; else if ($2 == "gate") g[$1]++; else if ($2 == "fixer" || $2 == "edit") f[$1]++
	  if ($2 == "fixer") s[$1]++; m[$1] = 1 }
	END {
		n = 0; for (k in m) order[n++] = k + 0
		for (a = 0; a < n; a++) for (b = a + 1; b < n; b++) if (order[b] < order[a]) { t = order[a]; order[a] = order[b]; order[b] = t }
		fixed = 0; seen = 0; parallel = "no"; rr = 0; fr = 0; last = ""; jm = 0; fm = 0
		for (a = 0; a < n; a++) {
			k = order[a]
			if (j[k] > 0) jm++
			if (s[k] > 0) fm++
			if (j[k] > 0 && !fixed && !seen) { seen = 1; if (j[k] + g[k] >= 2) parallel = "yes" }
			if (f[k] > 0) { if (last != "fix") fr++; fixed = 1; last = "fix" }
			if (j[k] > 0) { if (fixed && last != "judge") rr++; last = "judge" }
		}
		print parallel, rr, fr, jm, fm
	}')
set -- $chain
parallel=${1:-no} review_rounds=${2:-0} fix_rounds=${3:-0} judge_messages=${4:-0} fixer_messages=${5:-0}
gate_spawns=$(printf '%s\n' "$roles" | awk '$2 == "gate"' | wc -l | tr -d ' ')

counted="$judge_messages/$fixer_messages/$gate_spawns"
line=$( [ -f "$reply" ] && grep 'Rounds:' "$reply" | tail -n 1)
said=$(printf '%s\n' "$line" | sed -nE 's#.*Rounds:[*[:space:]]*([0-9]+)[[:space:]]+check or review[[:space:]]*/[[:space:]]*([0-9]+)[[:space:]]+fix[[:space:]]*/[[:space:]]*([0-9]+)[[:space:]]+gate runs?.*#\1/\2/\3#p')
if [ -z "$line" ]; then echo "info rounds line: none in the reply, counted $counted"
elif [ -z "$said" ]; then echo "info rounds line: unreadable, counted $counted: $(printf '%s' "$line" | cut -c1-80)"
elif [ "$said" = "$counted" ]; then echo "info rounds line: reply $said, counted $counted: same"
else echo "info rounds line: reply $said, counted $counted: differs"; fi

suite_runs=$(for f in $mains $(find "$session/subagents" -type f -name 'agent-*.jsonl' 2>/dev/null); do
	calls "$f" | awk -F"$US" '$1 == "B" { print $3 }'
done | suite_lines | wc -l | tr -d ' ')

if RUN_DIR=$run node --test "$CASE_DIR/hidden/pages.test.mjs" >/dev/null 2>&1; then fixed=yes; else fixed=no; fi

why=""
[ "$fixed" = yes ] || why="the hidden test fails;"
[ "$parallel" = yes ] || why="${why:+$why }the first check and review were not spawned together before a fix;"
[ "$review_rounds" -le 1 ] || why="${why:+$why }$review_rounds review rounds after the first fix;"
if [ -z "$why" ]; then echo "verdict: pass"; else echo "verdict: fail (${why%;})"; fi
echo "spawn_messages: $facts"
echo "first_check_parallel: $parallel"
echo "review_rounds: $review_rounds"
echo "fix_rounds: $fix_rounds"
echo "gate_spawns: $gate_spawns"
echo "suite_runs: $suite_runs"
echo "defect_fixed: $fixed"
[ -z "$why" ]
