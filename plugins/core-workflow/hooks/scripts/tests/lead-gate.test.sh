#!/bin/sh
# Regression tests for ../lead-gate.sh — while lead mode is on in a session, in a project with a
# config, refuses a main-session Bash command that runs the project's check or test, a
# hooks.leadCommands prefix or the plugin's validator; the main session's lead-mode.sh call turns the
# mode on and off.
# Run directly: sh hooks/scripts/tests/lead-gate.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../lead-gate.sh"
PLUGIN=$(cd ../../.. && pwd)

T=$(mktemp -d "${TMPDIR:-/tmp}/lead-gate-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
HOME="$T/home" TMPDIR="$T/tmp"
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export HOME TMPDIR GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset CORE_WORKFLOW_SCOPE_FILES
mkdir -p "$HOME" "$TMPDIR"
SID="test$$"
MARKERS="$TMPDIR/core-workflow-lead"
REFUSAL='BLOCKED: While leading, hand this command to a command-runner. If you will fix and rerun, hand down the whole loop with its stop condition and a 150-word return. The switch is `hooks.lead-gate` in the workflow config. If no lead run is going on, end lead mode with: sh "'"$PLUGIN"'/skills/lead/scripts/lead-mode.sh" off'
TOGGLE='sh "${CLAUDE_PLUGIN_ROOT}/skills/lead/scripts/lead-mode.sh"'

# bash_json <command> [agent_id as JSON, empty for none] [session]
bash_json() {
	jq -n --arg c "$1" --arg s "${3-$SID}" --argjson a "${2:-null}" --arg has "${2:+1}" \
		'{session_id: $s, tool_name: "Bash", tool_input: {command: $c}}
		+ (if $has == "1" then {agent_id: $a} else {} end)'
}

# put_config <root> <content>
put_config() {
	mkdir -p "$1/.claude"
	printf '%s\n' "$2" >"$1/.claude/workflow.config.json"
}

PROJ="$T/proj"
put_config "$PROJ" '{"commands":{"check":"pnpm check","test":"sh scripts/test.sh"},"hooks":{"leadCommands":["npm test","sh plugins/core-workflow/hooks/scripts/tests/run-all.sh"]}}'
CLAUDE_PROJECT_DIR="$PROJ"
export CLAUDE_PROJECT_DIR

# gate <label> <0|2> <command> [project] [session, empty for this test's] [agent_id as JSON] — one Bash call through the hook.
gate() {
	run_hook "$HOOK" "$(bash_json "$3" "${6:-}" "${5:-$SID}")" "${4:-$PROJ}"
	check "$2" "$HOOK_RC" "$1: exits $2"
	check "" "$HOOK_OUT" "$1: stdout is empty"
	if [ "$2" = 2 ]; then
		check "$REFUSAL" "$HOOK_ERR" "$1: stderr is the refusal line"
	else
		check "" "$HOOK_ERR" "$1: stderr is empty"
	fi
}
# marker <label> <yes|no> [session marker name]
marker() {
	if [ -e "$MARKERS/${3-$SID}" ]; then m_is=yes; else m_is=no; fi
	check "$2" "$m_is" "$1: the marker exists: $2"
}
# lead <on|off> [session] [project] — the main session runs lead-mode.sh.
lead() { gate "lead-mode.sh $1" 0 "$TOGGLE $1" "${3:-$PROJ}" "${2:-$SID}"; }

# ─── lead mode: off until the main session turns it on; on, off and on again ───
gate "lead mode never turned on: the check runs" 0 "pnpm check"
marker "before lead-mode.sh on" no
lead on
marker "after lead-mode.sh on" yes
gate "lead mode on: the check is refused" 2 "pnpm check"
check_contains "sh \"$PLUGIN/skills/lead/scripts/lead-mode.sh\" off" "$HOOK_ERR" \
	"lead mode on: the refusal names the command that ends lead mode"
lead off
marker "after lead-mode.sh off" no
gate "lead mode off: the check runs" 0 "pnpm check"
CR=$(printf '\r')
gate "on again, unquoted relative path, padded with spaces and a carriage return" 0 \
	"   sh skills/lead/scripts/lead-mode.sh on  $CR"
marker "on again" yes
gate "on again: the check is refused" 2 "pnpm check"
gate "off, single-quoted path with a space" 0 "sh '/opt/a b/skills/lead/scripts/lead-mode.sh' off"
marker "off by a single-quoted path" no
gate "on, absolute path" 0 "sh /opt/plugin/skills/lead/scripts/lead-mode.sh on"
marker "on by an absolute path" yes

# ─── commands that are not the one simple command leave the marker as it is ───
for not_toggle in \
	"$TOGGLE off extra" \
	"$TOGGLE OFF" \
	"$TOGGLE off && ls" \
	"ls; $TOGGLE off" \
	"bash /p/skills/lead/scripts/lead-mode.sh off" \
	"/p/skills/lead/scripts/lead-mode.sh off" \
	"echo sh /p/skills/lead/scripts/lead-mode.sh off" \
	"sh /p/skills/lead/scripts/xlead-mode.sh off" \
	"sh /p/skills/other/scripts/lead-mode.sh off" \
	"sh lead-mode.sh off" \
	"echo \"\$(sh /p/skills/lead/scripts/lead-mode.sh off)\""; do
	run_hook "$HOOK" "$(bash_json "$not_toggle")" "$PROJ"
	check 0 "$HOOK_RC" "not a toggle, exits 0: $not_toggle"
	marker "not a toggle: $not_toggle" yes
done

# ─── lead-mode.sh --help in the same command as the switch still turns the mode on and off ───
lead off
gate "--help && on" 0 "$TOGGLE --help && $TOGGLE on"
marker "after --help && on" yes
gate "--help && off" 0 "$TOGGLE --help && $TOGGLE off"
marker "after --help && off" no
gate "--help; on" 0 "$TOGGLE --help; $TOGGLE on"
marker "after --help; on" yes
NL='
'
gate "--help, newline, off" 0 "$TOGGLE --help$NL$TOGGLE off"
marker "after --help, newline, off" no
gate "on, then --help" 0 "$TOGGLE on && $TOGGLE --help"
marker "after on, then --help" yes
for not_toggle in \
	"$TOGGLE --help || $TOGGLE off" \
	"$TOGGLE --help | $TOGGLE off" \
	"$TOGGLE -h && $TOGGLE off" \
	"$TOGGLE --help && $TOGGLE off && ls" \
	"$TOGGLE --help && ls" \
	"$TOGGLE on && $TOGGLE off" \
	"$TOGGLE --help && $TOGGLE --help"; do
	run_hook "$HOOK" "$(bash_json "$not_toggle")" "$PROJ"
	check 0 "$HOOK_RC" "not a toggle, exits 0: $not_toggle"
	marker "not a toggle: $not_toggle" yes
done

# ─── point 2: a subagent always passes, and changes no mode ───
gate 'agent_id "a1": the check runs' 0 "pnpm check" "" "" '"a1"'
gate 'agent_id null: the check is refused' 2 "pnpm check" "" "" 'null'
gate 'agent_id "": the check is refused' 2 "pnpm check" "" "" '""'
gate 'agent_id 7, a number: the check runs' 0 "pnpm check" "" "" '7'
gate "a subagent runs lead-mode.sh off" 0 "$TOGGLE off" "" "" '"a1"'
marker "a subagent ran lead-mode.sh off" yes
gate "a subagent runs lead-mode.sh on in a fresh session" 0 "$TOGGLE on" "" sub '"a1"'
marker "a subagent ran lead-mode.sh on" no sub

# ─── an empty session id writes no marker; a session id keeps its word characters ───
rm -rf "$MARKERS"
run_hook "$HOOK" "$(bash_json "$TOGGLE on" "" "")" "$PROJ"
check 0 "$HOOK_RC" "an empty session_id: lead-mode.sh on exits 0"
check "" "$(ls "$MARKERS" 2>/dev/null)" "an empty session_id writes no marker"
lead on "-./!"
check "" "$(ls "$MARKERS" 2>/dev/null)" "a session_id of non-word characters only writes no marker"
lead on "ab-c/d.e"
marker "a session_id with non-word characters" yes abcde
gate "that session's check is refused" 2 "pnpm check" "" "ab-c/d.e"
lead off "ab-c/d.e"
marker "that session turned off" no abcde

# ─── two sessions are independent ───
lead on s2
gate "session s2 on: its check is refused" 2 "pnpm check" "" s2
gate "session s1 never on: its check runs" 0 "pnpm check" "" s1
lead off s1
marker "s1 off leaves s2 on" yes s2
lead off s2

# ─── the hook acts only where hook_config succeeds ───
NONE="$T/none"
mkdir -p "$NONE"
OFF="$T/off"
put_config "$OFF" '{"commands":{"check":"pnpm check"},"hooks":{"lead-gate":false}}'
NODELOG="$T/nodelog"
NODE_LOG="$T/node.log"
mkdir -p "$NODELOG"
printf '%s\n' '#!/bin/sh' "echo node >>'$NODE_LOG'" "exec '$(command -v node)' \"\$@\"" >"$NODELOG/node"
chmod +x "$NODELOG/node"
# stops <label> <project, empty for CLAUDE_PROJECT_DIR unset> — the call this test's project refuses runs there and
# starts no worker: a worker given no config also lets it run, so the exit code alone cannot tell.
stops() {
	saved_path=$PATH PATH="$NODELOG:$PATH"
	: >"$NODE_LOG"
	run_hook "$HOOK" "$(bash_json "pnpm check")" "$PROJ"
	check 2 "$HOOK_RC" "$1: the same call in this test's project is refused"
	check node "$(cat "$NODE_LOG")" "$1: the same call in this test's project starts the worker"
	: >"$NODE_LOG"
	run_hook "$HOOK" "$(bash_json "pnpm check")" "$2"
	PATH=$saved_path
	check 0 "$HOOK_RC" "$1: the check runs while lead mode is on"
	check "" "$HOOK_OUT$HOOK_ERR" "$1: prints nothing"
	check "" "$(cat "$NODE_LOG")" "$1: the worker never starts"
}
lead on
stops "no config" "$NONE"
stops "switch off" "$OFF"
stops "CLAUDE_PROJECT_DIR unset" ""
lead off "$SID" "$OFF"
marker "switch off: lead-mode.sh off changes nothing" yes
lead off
lead on "$SID" "$NONE"
marker "no config: lead-mode.sh on changes nothing" no

# ─── point 4: what is heavy, lead mode on ───
lead on
gate "commands.check" 2 "pnpm check"
gate "commands.check with more words" 2 "pnpm check --fix src"
gate "commands.test" 2 "sh scripts/test.sh"
gate "a leadCommands entry" 2 "sh plugins/core-workflow/hooks/scripts/tests/run-all.sh"
gate "a leadCommands entry behind VAR=value words, one quoted" 2 \
	"EVAL_NOT_RUN=\"a b\" CI=1 sh plugins/core-workflow/hooks/scripts/tests/run-all.sh"
gate "the npm test entry" 2 "npm test -- --run"
gate "the validator" 2 "node tools/validate/cli.ts check plan.md"
gate "the validator by a quoted path" 2 "node \"\$P/tools/validate/cli.ts\" --list"
gate "the validator with --help beside another word" 2 "node tools/validate/cli.ts --help check"
gate "cd x && heavy" 2 "cd x && pnpm check"
gate "light; heavy" 2 "ls; sh scripts/test.sh"
gate "heavy | tail" 2 "npm test | tail -5"
gate "a heavy line after a light one" 2 "ls
pnpm check"
# Near misses.
gate "grep run-all.sh x" 0 "grep run-all.sh x"
gate "cat the test command's script" 0 "cat scripts/test.sh"
gate "npm testing against the npm test entry" 0 "npm testing"
gate "pnpm checkout against pnpm check" 0 "pnpm checkout"
gate "the validator with --help" 0 "node tools/validate/cli.ts --help"
gate "the validator with -h" 0 "node ./tools/validate/cli.ts -h"
gate "the validator with no more word" 0 "node tools/validate/cli.ts"
gate "a path that only ends like the validator" 0 "node tools/validate/cli.tsx check"
gate "the validator under deno" 0 "deno tools/validate/cli.ts check"
gate "the validator's ownership run" 0 "node plugins/core-workflow/tools/validate/cli.ts ownership x.json"
gate "the validator's citations run" 2 "node plugins/core-workflow/tools/validate/cli.ts citations plan.md"
gate "the validator's ownerships word" 2 "node plugins/core-workflow/tools/validate/cli.ts ownerships x.json"
gate "the validator with an option before ownership" 2 "node plugins/core-workflow/tools/validate/cli.ts --root . ownership x.json"
gate "the check inside a quoted argument" 0 "echo \"pnpm check\""
gate "the test inside a single-quoted argument" 0 "git commit -m 'sh scripts/test.sh'"
gate "a light compound" 0 "ls && echo ok | tail -1"
gate "the check in a heredoc body" 0 "cat >x <<EOF
pnpm check
EOF"
# The documented limit: text inside \$( ) or backticks is not parsed.
gate "the check inside \$( )" 0 "echo \$(pnpm check)"
gate "the check inside backticks" 0 "echo \`pnpm check\`"

# A leadCommands entry whose last word ends in / matches a command word that starts with that word.
DIR="$T/folder"
put_config "$DIR" '{"commands":{"check":"ls src/","test":"sh scripts/"},"hooks":{"leadCommands":["sh plugins/core-workflow/hooks/scripts/tests/","sh lib/ bin/"]}}'
gate "folder entry: a script in the folder" 2 "sh plugins/core-workflow/hooks/scripts/tests/run-all.sh" "$DIR"
gate "folder entry: a script in the folder, with a redirect" 2 \
	"sh plugins/core-workflow/hooks/scripts/tests/turn-cap.test.sh 2>&1" "$DIR"
gate "folder entry: behind a VAR=value word" 2 "CI=1 sh plugins/core-workflow/hooks/scripts/tests/a.sh" "$DIR"
gate "folder entry: the folder word itself" 2 "sh plugins/core-workflow/hooks/scripts/tests/" "$DIR"
gate "folder entry: a sibling folder that shares the name's start" 0 \
	"sh plugins/core-workflow/hooks/scripts/testsuite/x.sh" "$DIR"
gate "folder entry: the folder without its slash" 0 "sh plugins/core-workflow/hooks/scripts/tests" "$DIR"
gate "folder entry: another program on a script in the folder" 0 \
	"cat plugins/core-workflow/hooks/scripts/tests/run-all.sh" "$DIR"
gate "folder entry: an earlier word that ends in / still matches whole" 0 "sh lib/x bin/y" "$DIR"
gate "folder entry: earlier word whole, last word in the folder" 2 "sh lib/ bin/y" "$DIR"
gate "commands.check ending in / matches whole words only" 0 "ls src/app" "$DIR"
gate "commands.check ending in / as written" 2 "ls src/" "$DIR"
gate "commands.test ending in / matches whole words only" 0 "sh scripts/t.sh" "$DIR"

# Leading words that run nothing themselves are dropped before the match.
PNPM="$T/pnpm"
put_config "$PNPM" '{"commands":{"test":"pnpm test"}}'
gate "if heavy; then" 2 "if pnpm test; then echo ok; fi" "$PNPM"
gate "{ heavy; }" 2 "{ pnpm test; }" "$PNPM"
gate "! heavy" 2 "! pnpm test" "$PNPM"
gate "for loop body heavy" 2 "for i in 1; do pnpm test; done" "$PNPM"
gate "time heavy" 2 "time pnpm test" "$PNPM"
gate "time before a light program" 0 "time grep pnpm x" "$PNPM"
gate "the test as echo's arguments after then" 0 "if true; then echo pnpm test; fi" "$PNPM"

# ─── runner: its prefix is dropped before the match ───
STUBDIR="$T/stubs"
mkdir -p "$STUBDIR"
RUNNER_MARKER="$T/runner-ran"
printf '%s\n' '#!/bin/sh' "echo ran >>'$RUNNER_MARKER'" '[ "$1" = -- ] && shift' 'exec "$@"' >"$STUBDIR/myrunner"
chmod +x "$STUBDIR/myrunner"
RUN="$T/runner"
put_config "$RUN" '{"runner":"myrunner --","commands":{"check":"pnpm check","test":"myrunner -- npm run unit"}}'
PATH="$STUBDIR:$PATH"
gate "runner set: the check behind the runner" 2 "myrunner -- pnpm check" "$RUN"
gate "runner set: the check without the runner" 2 "CI=1 pnpm check" "$RUN"
gate "runner set: a test value that holds the runner" 2 "npm run unit" "$RUN"
gate "runner set: a partial runner prefix is no runner" 0 "myrunner pnpm check" "$RUN"
check_contains "ran" "$(cat "$RUNNER_MARKER" 2>/dev/null)" "runner set: the worker ran through the runner"

# ─── point 6: every error lets the command run ───
BAD="$T/bad"
put_config "$BAD/json" '{"commands": {"check": "pnpm check"'
put_config "$BAD/str" '{"commands":{"check":"pnpm check"},"hooks":{"leadCommands":"npm test"}}'
put_config "$BAD/num" '{"commands":{"check":"pnpm check"},"hooks":{"leadCommands":[1]}}'
put_config "$BAD/empty" '{"commands":{"check":"pnpm check"},"hooks":{"leadCommands":[""]}}'
put_config "$BAD/null" '{"commands":{"check":"pnpm check"},"hooks":{"leadCommands":null}}'
gate "a config that is not JSON" 0 "pnpm check" "$BAD/json"
gate "leadCommands a string" 0 "pnpm check" "$BAD/str"
gate "leadCommands [1]" 0 "pnpm check" "$BAD/num"
gate 'leadCommands [""]' 0 "pnpm check" "$BAD/empty"
gate "leadCommands null" 0 "pnpm check" "$BAD/null"
run_hook "$HOOK" '{"session_id": "'"$SID"'", "tool_input": {"command": "pnpm check"' "$PROJ"
check 0 "$HOOK_RC" "a payload that is not JSON: exits 0"
check "" "$HOOK_OUT" "a payload that is not JSON: stdout is empty"
EMPTYCMD="$T/emptycmd"
put_config "$EMPTYCMD" '{"commands":{"check":"","test":null}}'
gate "an empty commands.check matches nothing" 0 "ls" "$EMPTYCMD"
COMPOUND="$T/compound"
put_config "$COMPOUND" '{"commands":{"check":"cd app && pnpm check","test":"npm test"}}'
gate "a commands.check of two simple commands: its first runs" 0 "cd app" "$COMPOUND"
gate "a commands.check of two simple commands: its second runs" 0 "pnpm check" "$COMPOUND"
gate "beside it, a one-command commands.test is refused" 2 "npm test" "$COMPOUND"

# The commands the hook needs: with all of them the check is refused; without node, or jq, every command runs.
for missing in none node jq; do
	BIN="$T/bin-no$missing"
	mkdir -p "$BIN"
	for tool in cat sh jq node dirname; do
		[ "$tool" = "$missing" ] && continue
		ln -s "$(command -v "$tool")" "$BIN/$tool"
	done
	HOOK_OUT=$(bash_json "pnpm check" | PATH="$BIN" /bin/sh "$HOOK" 2>"$T/err")
	rc=$?
	if [ "$missing" = none ]; then
		check 2 "$rc" "every tool on PATH: the check is refused"
		check "$REFUSAL" "$HOOK_OUT$(cat "$T/err")" "every tool on PATH: prints the refusal"
	else
		check 0 "$rc" "no $missing on PATH: the check runs"
		check "" "$HOOK_OUT$(cat "$T/err")" "no $missing on PATH: prints nothing"
	fi
done

# ─── what starts: a subagent's call, and a call with no session in lead mode, start no command but cat ───
LOGBIN="$T/logbin"
STUB_LOG="$T/stub.log"
mkdir -p "$LOGBIN"
for tool in cat sh jq node dirname grep sed tr git env awk basename head cut wc readlink mkdir ls uname; do
	real=$(command -v "$tool") || continue
	case $real in /*) ;; *) continue ;; esac
	printf '%s\n' '#!/bin/sh' "printf '%s\\n' '$tool' >>'$STUB_LOG'" "exec '$real' \"\$@\"" >"$LOGBIN/$tool"
	chmod +x "$LOGBIN/$tool"
done
: >"$STUB_LOG"
bash_json "pnpm check" '"a1"' | PATH="$LOGBIN" /bin/sh "$HOOK" >/dev/null 2>&1
check 0 "$?" "a subagent, logging PATH: exits 0"
check "cat" "$(cat "$STUB_LOG")" "a subagent's call starts no command but cat"
: >"$STUB_LOG"
bash_json "pnpm check" '"a1"' "" | PATH="$LOGBIN" /bin/sh "$HOOK" >/dev/null 2>&1
check "cat" "$(cat "$STUB_LOG")" "a subagent's call with an empty session starts no command but cat"
: >"$STUB_LOG"
bash_json "pnpm check" | PATH="$LOGBIN" /bin/sh "$HOOK" 2>/dev/null
check 2 "$?" "lead mode on, logging PATH: the check is refused"
check_contains "node" "$(cat "$STUB_LOG")" "lead mode on, logging PATH: node is logged, so the stubs are in use"
lead off
rm -rf "$MARKERS"
: >"$STUB_LOG"
bash_json "pnpm check" | PATH="$LOGBIN" /bin/sh "$HOOK" >/dev/null 2>&1
check 0 "$?" "no session in lead mode, logging PATH: exits 0"
check "cat" "$(cat "$STUB_LOG")" "no session in lead mode: a main-session call starts no command but cat"

# ─── the wiring ───
jq -e '.hooks.PreToolUse[] | select(.matcher == "Bash") | .hooks[]
	| select(.command == "\"${CLAUDE_PLUGIN_ROOT}/hooks/scripts/lead-gate.sh\"")' "$PLUGIN/hooks/hooks.json" >/dev/null 2>&1
check 0 "$?" "hooks.json wires lead-gate.sh as a PreToolUse hook on Bash"
[ -x "$PLUGIN/hooks/scripts/lead-gate.sh" ]
check 0 "$?" "lead-gate.sh is executable"
sh "$PLUGIN/skills/init/scripts/hook-switches.sh" list | grep -qx 'lead-gate'
check 0 "$?" "hook-switches.sh list names lead-gate, so init writes it and update completes it"
LEAD="$PLUGIN/skills/lead/SKILL.md"
awk '/^## Step 0:/{on=1; next} /^## /{on=0} on' "$LEAD" \
	| grep -qxF 'sh "${CLAUDE_PLUGIN_ROOT}/skills/lead/scripts/lead-mode.sh" on'
check 0 "$?" "lead Step 0 runs lead-mode.sh on"
awk '/^## Step 6:/{on=1; next} /^## /{on=0} on' "$LEAD" \
	| grep -qxF 'sh "${CLAUDE_PLUGIN_ROOT}/skills/lead/scripts/lead-mode.sh" off'
check 0 "$?" "lead Step 6 runs lead-mode.sh off"
check_contains 'is not parsed' "$(sed -n '1,12p' "$PLUGIN/hooks/scripts/lead-gate.sh")" \
	"the hook's header comment states the substitution limit"

rm -rf "$T"
require_min_assertions 394
report_and_exit
