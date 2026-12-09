#!/bin/sh
# skills/lead/scripts/agent-time.sh — measures the agents a session spawned, from the session log
# and the agents' own logs.
#
# What this file pins, and why each class is here:
#   * EVERY KEY'S VALUE, IN ORDER, AND NOTHING ELSE ON STDOUT. The full run is compared as one block,
#     so a key that moves, a value that drifts or an extra line all fail the same assertion.
#   * THE FIXTURE SEPARATES THE DEFINITIONS. Four agents: a `write` agent alone, a `read` and a `run`
#     agent that overlap, a `read` agent alone after them. Agent time, busy time and alone time then
#     all differ, the group sequence has a joined token, and only one group counts as a round.
#   * A REPEATED TEST RUN NEEDS NO EDIT BETWEEN, FROM ANY AGENT, A NESTED AGENT OR THE MAIN SESSION.
#     The test file runs three times: the second run follows an edit a nested agent made, the third
#     an edit the MAIN session made. A count that ignores either edit answers 1, not 0.
#   * A TEST RUN EXECUTES THE FILE. The last agent greps `tests/other.test.sh`, runs it with
#     `bash -x`, then runs it with `sh`. The grep is no run: a count of every call that names a test
#     file answers 7 runs, not 6.
#   * A BASH CALL THAT CHANGES FILES IS AN EDIT. Between those two runs of `tests/other.test.sh` the
#     only call is a `sed -i`; a count that sees only the edit tools makes the second run a repeat.
#   * OF A NESTED AGENT, ONLY ITS EDITS COUNT. An agent spawned by an agent of the session logs in the
#     same folder, edits between the first two test runs and reads a file whole. Counting it as an
#     agent changes `agents:` and the re-reads; ignoring its edit makes the second run a repeat.
#   * WHAT A TEST RUN AND AN EDIT ARE, CASE BY CASE. Each probe is a session built in WORK whose one
#     agent makes the given Bash calls; it pins test_runs/test_runs_repeated for one case of --help:
#     a glued redirection, an option with an argument, a syntax check, an edit earlier or later in
#     the call of a run, a git stash that changes no file, a git subcommand that is not listed, an
#     in-place option in a flag cluster (perl -pi), and quotes, sh -c strings, here-documents,
#     comments and arithmetic $(( )) and (( )) read as the shell reads them. A here-document body
#     four times as long must take under eight times the CPU time, since a lexer that scans it
#     whole grows with its square.
#   * THREE RULES THE MAIN FIXTURE LEAVES OPEN. `rules.jsonl` spawns three agents, each kind `read`.
#     The first reads one path twice: no file read again, since the earlier read is its own. The
#     second is spawned at the second the first ends: two groups, since touching spans do not
#     overlap. The second only greps and the third only globs: a kind that ignores Grep and Glob
#     makes them `run`.
#   * A FILE READ AGAIN NEEDS AN EARLIER READ, WHOLE OR IN PART, BY ANOTHER AGENT. `docs/shared.md` is
#     read whole by one agent, then whole and in a slice by two later ones. `src/widget.sh` is read in
#     a slice by one agent and whole by a later one; `docs/notes.md` in a slice by one agent and in a
#     slice by a later one. Four calls, three paths; a count that needs the earlier read whole
#     answers two calls, one path.
#   * A FILE WITH NO FINAL NEWLINE STAYS ITS OWN. The metas end without one, as real ones do; read as
#     one stream, each would join the next and no agent would be linked to its spawn.
#   * VALUES OF A LOG ARE DATA. A spawn description and a read path carry `$(touch …)`: nothing runs,
#     and neither reaches stdout.
#   * --help NAMES EVERY KEY A REAL RUN PRINTS. The key list is read off the run, so a key added
#     without help text fails here.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGIN=$(cd "$TESTS_DIR/../../.." && pwd)   # plugins/core-workflow
SCRIPT="$PLUGIN/skills/lead/scripts/agent-time.sh"
FIX="$TESTS_DIR/fixtures/agent-time"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/agent-time-test.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

fixture_manifest() {
	( cd "$FIX" && find . | LC_ALL=C sort && find . -type f -exec cksum {} \; | LC_ALL=C sort )
}
FIXTURES_BEFORE=$(fixture_manifest)

record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "$3" ] && echo "  $3"
	fi
}

# run <args…> — AT_OUT is stdout, AT_ERR stderr, AT_STATUS the exit code. Run from WORK, so a
# value of a log that reached a shell would create its file there.
AT_OUT=""
AT_ERR=""
AT_STATUS=0
run() {
	( cd "$WORK" && sh "$SCRIPT" "$@" ) >"$WORK/.stdout" 2>"$WORK/.stderr"
	AT_STATUS=$?
	AT_OUT=$(cat "$WORK/.stdout")
	AT_ERR=$(cat "$WORK/.stderr")
}

expect_exit() {
	[ "$AT_STATUS" = "$2" ]
	record "$1" $? "expected exit $2, got $AT_STATUS; stdout: $AT_OUT; stderr: $AT_ERR"
}

expect_stdout() {
	[ "$AT_OUT" = "$2" ]
	record "$1" $? "expected stdout:
$2
  got:
$AT_OUT"
}

expect_line() {
	printf '%s\n' "$AT_OUT" | grep -qxF "$2"
	record "$1" $? "expected an exact stdout line: $2; stdout: $AT_OUT"
}

expect_in() {
	case "$2" in
		*"$3"*) pass=$((pass + 1)) ;;
		*) fail=$((fail + 1)); echo "FAIL: $1"; echo "  expected to contain: $3" ;;
	esac
}

# --- The script itself ---

[ -f "$SCRIPT" ]
record "agent-time.sh exists at skills/lead/scripts/" $?
[ -x "$SCRIPT" ]
record "agent-time.sh is executable" $?
head -1 "$SCRIPT" 2>/dev/null | grep -q '^#!/bin/sh$'
record "agent-time.sh has a POSIX sh shebang" $?
sh -n "$SCRIPT" 2>/dev/null
record "agent-time.sh parses as POSIX sh" $?

# --- The whole window: every key, in order ---

FULL='agents: 4
agents_write: 1
agents_read: 2
agents_run: 1
agent_seconds: 2280
busy_seconds: 1980
alone_seconds: 1680
alone_share: 74
groups: write read+run read
rounds: 1
test_runs: 6
test_runs_repeated: 0
reads_again: 4
reads_again_paths: 3'

run "$FIX/session.jsonl"
expect_exit "a session with spawns exits 0" 0
expect_stdout "every key is printed with its value, in order, and nothing else" "$FULL"
expect_line "a call that only names a test file is no test run; bash -x with an option runs one" "test_runs: 6"
expect_line "runs after a sed -i, a nested agent's Edit or the main session's Edit are not repeats" \
	"test_runs_repeated: 0"
expect_in "a spawn with no agent log is named on stderr" "$AT_ERR" "1 spawn"

# The exec bit may not survive an install, so `sh <path>` and the direct call agree.
( cd "$WORK" && "$SCRIPT" "$FIX/session.jsonl" ) >"$WORK/direct.txt" 2>/dev/null
[ "$(cat "$WORK/direct.txt")" = "$FULL" ]
record "invocable directly with the same report" $?

# --- Values of a log never reach a shell or stdout ---

[ ! -e "$WORK/PWNED-desc" ] && [ ! -e "$WORK/PWNED-path" ] && [ ! -e "$TESTS_DIR/PWNED-desc" ] \
	&& [ ! -e "$TESTS_DIR/PWNED-path" ]
record "no description or path of a log was executed" $?
case "$AT_OUT$AT_ERR" in
	*touch*|*shared.md*|*notes.md*|*widget*|*Review*) false ;;
	*) true ;;
esac
record "no description, path or prompt of a log is printed" $?

# --- The window: --since and --until bound by spawn time ---

run "$FIX/session.jsonl" --since 2026-01-01T10:12:00Z
expect_exit "--since exits 0" 0
expect_stdout "--since keeps the agents spawned at or after it" 'agents: 3
agents_write: 0
agents_read: 2
agents_run: 1
agent_seconds: 1680
busy_seconds: 1380
alone_seconds: 1080
alone_share: 64
groups: read+run read
rounds: 0
test_runs: 5
test_runs_repeated: 0
reads_again: 3
reads_again_paths: 3'

run "$FIX/session.jsonl" --since 2026-01-01T11:12+01:00
expect_line "--since with a zone offset and no seconds is the same instant" "agents: 3"
expect_line "…with the same group sequence" "groups: read+run read"

run "$FIX/session.jsonl" --until 2026-01-01T10:12:00Z
expect_exit "--until exits 0" 0
expect_line "--until keeps the agents spawned before it" "agents: 1"
expect_line "…their groups" "groups: write"
expect_line "…their time" "agent_seconds: 600"
expect_line "…alone the whole time" "alone_share: 100"

run "$FIX/session.jsonl" --since 2026-01-01T10:12:00Z --until 2026-01-01T10:30:00Z
expect_line "--since and --until together keep the agents spawned between them" "agents: 2"
expect_line "…as one overlapping group" "groups: read+run"

run "$FIX/session.jsonl" --since 2026-01-02T00:00:00Z
expect_exit "a window with no agent exits 0" 0
expect_line "…counting none" "agents: 0"
expect_line "…with no group" "groups: "

# --- Exit codes ---

run "$WORK/no-such.jsonl"
expect_exit "a missing session log exits 2" 2
expect_stdout "…printing nothing on stdout" ""

cp "$FIX/session.jsonl" "$WORK/locked.jsonl"
chmod 000 "$WORK/locked.jsonl"
if [ -r "$WORK/locked.jsonl" ]; then
	echo "$(basename "$0"): skipping the unreadable-log assertion (mode 000 is still readable here)"
else
	run "$WORK/locked.jsonl"
	expect_exit "an unreadable session log exits 2" 2
fi
chmod 644 "$WORK/locked.jsonl"

run "$FIX/nospawn.jsonl"
expect_exit "a session log with no agent spawn exits 3" 3
expect_stdout "…printing agents: 0 and nothing else" "agents: 0"

run
expect_exit "no session log is a usage error" 64
run "$FIX/session.jsonl" --nope
expect_exit "an unknown option is a usage error" 64
run "$FIX/session.jsonl" --since
expect_exit "--since with no value is a usage error" 64
run "$FIX/session.jsonl" --since yesterday
expect_exit "--since that is no ISO time is a usage error" 64
run "$FIX/session.jsonl" --until 2026-01-01T10:12:00
expect_exit "an ISO time with no zone is a usage error" 64
run "$FIX/session.jsonl" "$FIX/nospawn.jsonl"
expect_exit "two session logs are a usage error" 64
cp "$FIX/nospawn.jsonl" "$WORK/-s.jsonl"
run -- -s.jsonl
expect_exit "after --, a path that starts with - is the session log" 3
expect_stdout "…and is read" "agents: 0"
run -- "$FIX/nospawn.jsonl" --nope
expect_exit "after --, a second word is a second session log" 64
expect_in "…named so on stderr" "$AT_ERR" "one session log only"

# A PATH with every tool the script needs before its jq check, and no jq.
NOJQ="$WORK/nojq-bin"
mkdir -p "$NOJQ"
ln -s "$(command -v basename)" "$NOJQ/basename"
! PATH=$NOJQ command -v jq >/dev/null 2>&1
record "fixture: the no-jq PATH holds no jq" $?
( cd "$WORK" && PATH=$NOJQ /bin/sh "$SCRIPT" "$FIX/session.jsonl" ) >"$WORK/.stdout" 2>"$WORK/.stderr"
AT_STATUS=$?
AT_OUT=$(cat "$WORK/.stdout")
AT_ERR=$(cat "$WORK/.stderr")
expect_exit "jq missing exits 4, apart from a usage error" 4
expect_stdout "…printing nothing on stdout" ""
expect_in "…naming jq on stderr" "$AT_ERR" "jq is required"
( cd "$WORK" && PATH=$NOJQ /bin/sh "$SCRIPT" ) >/dev/null 2>&1
AT_STATUS=$?
expect_exit "a usage error with jq missing is still the usage error" 64

# --- Test runs and edits, case by case ---

# probe <command>… — builds a session in its own folder under WORK whose one agent makes these Bash
# calls a minute apart, runs the script on it, and sets PROBE to <test_runs>/<test_runs_repeated>.
PROBES=0
PROBE=""
probe() {
	PROBES=$((PROBES + 1))
	pd="$WORK/probe$PROBES"
	mkdir -p "$pd/s/subagents"
	jq -nc '{type: "assistant", timestamp: "2026-01-01T10:00:00.000Z", message: {role: "assistant",
		content: [{type: "tool_use", id: "toolu_P1", name: "Agent", input: {description: "Probe"}}]}}' >"$pd/s.jsonl"
	printf '{"toolUseId":"toolu_P1"}' >"$pd/s/subagents/agent-p1.meta.json"
	pm=0
	for pc in "$@"; do
		pm=$((pm + 1))
		jq -nc --arg c "$pc" --arg t "$(printf '2026-01-01T10:%02d:00.000Z' "$pm")" '{type: "assistant",
			timestamp: $t, message: {role: "assistant",
			content: [{type: "tool_use", id: "toolu_p", name: "Bash", input: {command: $c}}]}}'
	done >"$pd/s/subagents/agent-p1.jsonl"
	run "$pd/s.jsonl"
	PROBE="$(printf '%s\n' "$AT_OUT" | sed -n 's/^test_runs: //p')/$(printf '%s\n' "$AT_OUT" | sed -n 's/^test_runs_repeated: //p')"
}

expect_probe() {
	[ "$PROBE" = "$2" ]
	record "$1" $? "expected test_runs/test_runs_repeated $2, got $PROBE"
}

probe 'sh a.test.sh' 'true' 'sh a.test.sh'
expect_probe "two runs with no edit between: the second is a repeat (the probe's baseline)" 2/1
probe 'sh a.test.sh' 'sh a.test.sh>/dev/null'
expect_probe "a redirection glued to the path is a test run" 2/1
probe 'sh x.test.sh' 'bash -o pipefail x.test.sh'
expect_probe "an option's argument between bash and the path is no script argument" 2/1
probe 'sh x.test.sh' 'sh +o errexit x.test.sh'
expect_probe "…nor is the argument of a +o option" 2/1
probe 'sh -n x.test.sh' 'bash -n x.test.sh' 'sh -en x.test.sh'
expect_probe "sh -n and bash -n, alone or in a cluster, run nothing" 0/0
probe 'bash -o noexec x.test.sh' 'sh -eo noexec x.test.sh' 'sh +o noexec x.test.sh'
expect_probe "-o noexec, alone or ending a cluster, runs nothing; +o noexec runs the file" 1/0
probe 'echo "x; sh x.test.sh; y"' "echo 'x && sh x.test.sh && y'"
expect_probe "a separator inside quotes splits nothing: a quoted command is no test run" 0/0
probe 'sh -c "sh x.test.sh"' "bash -lc 'cd d && sh x.test.sh'"
expect_probe "the command string of sh -c or bash -c is read as commands" 2/1
probe 'sh -n -c "sh x.test.sh"' 'sh -c'
expect_probe "a syntax check of a -c string runs nothing, nor does a -c with no string" 0/0
probe 'echo "$(sh x.test.sh)"' 'echo "`sh y.test.sh`"'
expect_probe "a command substitution inside double quotes runs" 2/0
probe "$(printf 'cat > f <<'"'"'EOF'"'"'\ndon'"'"'t; sh x.test.sh\nEOF\nsh y.test.sh')" "$(printf '# don'"'"'t\nsh y.test.sh')"
expect_probe "a here-document body and a comment are no commands, and their quotes open nothing" 2/1
probe "$(printf 'x=$((1<<3))\nsh a.test.sh')" "$(printf 'echo "$((1 << 2))"\nsh b.test.sh')" "$(printf '((n<<=1))\nsh c.test.sh')"
expect_probe "a shift inside \$(( )) or (( )) opens no here-document" 3/0
probe 'sh a.test.sh' "$(printf 'n=$((n<<1))\nsed -i %s s/a/b/ f' "''")" 'sh a.test.sh'
expect_probe "an edit on the line after a shift still changes files" 2/0
probe "$(printf 'x=$(( (1+2) << 1 ))\nsh a.test.sh')" "$(printf 'cat <<E\n$((1<<2))\nE\nsh a.test.sh')"
expect_probe "an arithmetic expansion ends at its matching parentheses, and one in a here-document body is body text" 2/1
probe 'x=$((1+$(sh a.test.sh)))' 'echo "$(( `sh a.test.sh` << 2 ))"'
expect_probe "a command substitution inside an arithmetic expansion runs" 2/1
probe 'echo $((cd d; sh a.test.sh) )' '((cd d; sh a.test.sh) )'
expect_probe "a \$( ( or ( ( that closes with no )) is read as commands, as bash reads it" 2/1
probe "$(printf 'if ((1<<2)); then\n  sh a.test.sh\nfi')" "$(printf 'while ((n<<1 < 9)); do n=$((n+1)); done\nsh b.test.sh')" \
	"$(printf '! ((1<<2))\nsh c.test.sh')" "$(printf 'time ((x=1<<2))\nsh d.test.sh')" \
	"$(printf 'until ((1<<2)); do :; done\nsh e.test.sh')" "$(printf '{ ((x=1<<2)); }\nsh f.test.sh')" \
	"$(printf 'if :; then ((x=1<<2)); else ((x=1<<3)); fi\nsh g.test.sh')" \
	"$(printf 'if false; then :; elif ((x=1<<2)); then :; fi\nsh h.test.sh')" \
	"$(printf 'for ((i=0; i<1<<2; i++)); do :; done\nsh i.test.sh')"
expect_probe "a (( after a reserved word is an arithmetic command: a shift in it opens no here-document" 9/0
# CPU_MS — the CPU time in ms of this shell's finished children; unlike wall time, load barely
# moves it. `times` must run in this shell: a subshell starts with no child time.
child_cpu_ms() {
	times >"$WORK/.times"
	CPU_MS=$(awk 'NR == 2 { t = 0; for (i = 1; i <= NF; i++) { split($i, a, "m"); t += a[1] * 60 + a[2] }
		printf "%d\n", t * 1000 }' "$WORK/.times")
}
# heredoc_probe <lines> — a probe whose first call writes a here-document of that many lines;
# HD_CPU is the CPU time in ms it took.
heredoc_probe() {
	hd_body=$(awk -v n="$1" 'BEGIN { for (i = 0; i < n; i++) printf "x%d=\"$(echo %d | sed s/a/b/)\"; printf %%s \"$x%d\" >>f\n", i, i, i }')
	child_cpu_ms
	hd_start=$CPU_MS
	probe "$(printf 'cat > f <<%sEOF%s\n%s\nEOF\nsh a.test.sh' "'" "'" "$hd_body")" 'sh a.test.sh'
	child_cpu_ms
	HD_CPU=$((CPU_MS - hd_start))
}
# A body four times as long costs a lexer that scans line by line at most four times the CPU time,
# one that scans the whole command at once about sixteen times.
heredoc_probe 500
small_cpu=$HD_CPU
heredoc_probe 2000
expect_probe "a large here-document body is no command" 2/1
[ "$HD_CPU" -lt $((small_cpu * 8)) ]
record "a here-document body four times as long takes under eight times the CPU time" $? \
	"500 lines took ${small_cpu} ms, 2000 lines ${HD_CPU} ms"
probe 'sh a.test.sh' 'echo "x; sed -i s/a/b/ f"' 'sh a.test.sh'
expect_probe "a quoted edit command changes no file" 2/1
probe 'sh a.test.sh' "sh -c \"sed -i '' s/a/b/ f\"" 'sh a.test.sh'
expect_probe "an edit in the command string of sh -c changes files" 2/0
probe 'sh a.test.sh' "sed -i '' s/a/b/ f && sh a.test.sh"
expect_probe "an edit earlier in the run's own Bash call makes it no repeat" 2/0
probe "sh a.test.sh && sed -i '' s/a/b/ f" 'sh a.test.sh'
expect_probe "an edit later in a run's Bash call lies between it and the next run" 2/0
probe "sed -i '' s/a/b/ f; sh a.test.sh; sh a.test.sh" 'sh a.test.sh'
expect_probe "a call running a file twice counts once" 2/1
probe 'sh a.test.sh' 'git stash list' 'git -C /tmp/clone stash show -p' 'sh a.test.sh'
expect_probe "git stash list and git stash show change no file" 2/1
probe 'sh a.test.sh' 'git stash pop' 'sh a.test.sh'
expect_probe "git stash pop changes files" 2/0
probe 'sh a.test.sh' 'git status' 'sh a.test.sh'
expect_probe "git with no listed subcommand changes no file" 2/1
probe 'sh a.test.sh' "perl -pi -e s/a/b/ f" 'sh a.test.sh'
expect_probe "an in-place option in a flag cluster (perl -pi) changes files" 2/0

# --- Groups, kinds and reads again, rule by rule ---

run "$FIX/rules.jsonl"
expect_exit "the rules session exits 0" 0
expect_line "a file read twice by one agent is no file read again" "reads_again: 0"
expect_line "an agent spawned at the instant a group ends starts a new group" "groups: read read read"
expect_line "a Grep-only and a Glob-only agent are read agents" "agents_read: 3"

# --- --help: every key a real run prints, every exit code, every definition ---

run --help
expect_exit "--help exits 0" 0
HELP=$AT_OUT
expect_in "--help prints a usage line" "$HELP" "Usage:"
keys=$(printf '%s\n' "$FULL" | sed 's/:.*//')
run "$FIX/session.jsonl"
real_keys=$(printf '%s\n' "$AT_OUT" | sed 's/:.*//')
[ -n "$real_keys" ]
record "a real run prints keys to check --help against" $?
for key in $real_keys; do
	expect_in "--help names the $key key" "$HELP" "
  $key:"
done
for code in 0 2 3 4 64; do
	expect_in "--help documents exit code $code" "$HELP" "
  $code  "
done
expect_in "--help defines an agent's time" "$HELP" "from its spawn to the last record of its own log"
expect_in "--help defines the write kind" "$HELP" "at least one Edit, Write or NotebookEdit call"
expect_in "--help defines the run kind" "$HELP" "no Read, Grep or Glob call"
expect_in "--help counts an agent with no call of either set as run" "$HELP" "whether or not it ran a command"
expect_in "--help needs an ISO zone of Z or an offset with minutes" "$HELP" "Z or an offset with minutes"
expect_in "--help states the shell-edit limit" "$HELP" "Known limit"
expect_in "--help defines a group" "$HELP" "overlap or chain by overlap"
expect_in "--help starts a new group at the instant a group ends" "$HELP" "spawned at the instant the last of them ends"
expect_in "--help defines a round" "$HELP" "the group right before it held a write agent"
expect_in "--help defines alone time" "$HELP" "exactly one agent runs"
expect_in "--help gives reads_again_paths as a number of paths" "$HELP" "
  reads_again_paths:   the number of distinct paths of those calls
"
expect_in "--help defines the alone share over agent time" "$HELP" "alone_seconds over agent_seconds"
expect_in "--help defines a test run as a call that executes the file" "$HELP" "a Bash call that executes a test file"
expect_in "--help reads an option's argument as no script" "$HELP" "an option's argument too (bash -o pipefail x.test.sh)"
expect_in "--help cuts a glued redirection off the path" "$HELP" "glued to the path is no part of it"
expect_in "--help counts no syntax check" "$HELP" "nor is a syntax check (sh -n, bash -n, bash -o noexec)"
expect_in "--help reads quotes as the shell does" "$HELP" 'a separator inside quotes splits nothing'
expect_in "--help reads the command string of sh -c" "$HELP" 'the command string of sh -c or bash -c is read as commands'
expect_in "--help reads no here-document body or comment as a command" "$HELP" 'A here-document body and a comment are no commands'
expect_in "--help names -- before a session log that starts with -" "$HELP" "
  --                    "
expect_in "--help defines a repeated test run" "$HELP" "with no
    edit between the two runs"
expect_in "--help counts a Bash call that changes files as an edit" "$HELP" "Edit, Write or NotebookEdit call or a Bash call that"
expect_in "--help counts a nested agent's edit calls" "$HELP" "NotebookEdit call by an agent one of those agents spawned"
expect_in "--help orders the commands of one call" "$HELP" "an edit before a run in the same call lies between the two runs"
expect_in "--help names the nested agents' logs it reads" "$HELP" "the agents those agents spawned"
for cmd in cp mv patch 'git apply' 'git checkout' 'git restore' 'git stash' 'sed -i' 'perl -i'; do
	expect_in "--help names the file-changing command $cmd" "$HELP" "
      $cmd
"
done
expect_in "--help names the git stash subcommands that change no file" "$HELP" "
    except these, which change no file:
      git stash list
      git stash show
"
expect_in "--help defines a file read again" "$HELP" "a DIFFERENT agent of the window read at an earlier time, whole or in part"
expect_in "--help states the window bound" "$HELP" "by spawn time"
sh "$SCRIPT" --help 2>"$WORK/.help-err" >/dev/null
[ ! -s "$WORK/.help-err" ]
record "--help writes nothing to stderr" $? "$(cat "$WORK/.help-err")"
[ "$keys" = "$real_keys" ]
record "the real run prints exactly the asserted keys" $?

# --- It writes nothing ---

FIXTURES_AFTER=$(fixture_manifest)
[ "$FIXTURES_BEFORE" = "$FIXTURES_AFTER" ]
record "the fixtures are byte-identical after every run" $?

require_min_assertions 140
report_and_exit
