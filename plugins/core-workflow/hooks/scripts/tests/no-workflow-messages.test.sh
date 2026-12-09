#!/bin/sh
# Regression tests for ../no-workflow-messages.sh — in a project with a config, blocks a SendMessage
# to an agent a workflow spawned and lets every other target through.
# Run directly: sh hooks/scripts/tests/no-workflow-messages.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../no-workflow-messages.sh"

T=$(mktemp -d "${TMPDIR:-/tmp}/no-workflow-messages.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
HOME="$T/home" TMPDIR="$T/tmp"
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export HOME TMPDIR GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset CORE_WORKFLOW_SCOPE_FILES
mkdir -p "$HOME" "$TMPDIR"

BASE="$T/base"
mkdir -p "$BASE/sess/subagents/workflows/wf_1"
: > "$BASE/sess/subagents/workflows/wf_1/agent-a123.jsonl"
: > "$BASE/sess/subagents/workflows/wf_1/agent-.jsonl"
TRANSCRIPT="$BASE/sess.jsonl"

send_json() { jq -n --arg to "$1" --arg t "$TRANSCRIPT" '{tool_name: "SendMessage", tool_input: {to: $to}, transcript_path: $t}'; }

# put_config <root> <project|personal> <content>
put_config() {
	mkdir -p "$1/.claude"
	case "$2" in
		project) printf '%s\n' "$3" >"$1/.claude/workflow.config.json" ;;
		personal) printf '%s\n' "$3" >"$1/.claude/workflow.config.local.json" ;;
	esac
}

NONE="$T/none"
mkdir -p "$NONE"
PROJ="$T/proj"
put_config "$PROJ" project '{}'
PERS="$T/pers"
put_config "$PERS" personal '{}'
MAIN="$T/main"
mkdir -p "$MAIN"
git -C "$MAIN" init -q
git -C "$MAIN" -c user.name=t -c user.email=t@localhost commit -q --allow-empty -m init
git -C "$MAIN" worktree add -q -b wt "$T/wt" 2>/dev/null
put_config "$MAIN" personal '{}'
WT="$T/wt"

CLAUDE_PROJECT_DIR="$PROJ"
export CLAUDE_PROJECT_DIR

REFUSAL='BLOCKED: a123 was spawned by workflow wf_1. Messaging it resumes a copy next to the workflow'"'"'s own check and re-fix. Let the workflow'"'"'s loop handle it, or fix a shared-file break yourself. The switch is `hooks.no-workflow-messages` in the workflow config.'

# run_path <PATH> <project> <payload> — the hook under a PATH of the test's choosing.
run_path() {
	HOOK_OUT=$(printf '%s' "$3" | PATH="$1" CLAUDE_PROJECT_DIR="$2" /bin/sh "$HOOK" 2>"$T/err")
	HOOK_RC=$?
	HOOK_ERR=$(cat "$T/err")
}
# bin_without <dir> <tool>… — a PATH folder linking every command the hook may start, but those named.
bin_without() {
	bw_dir=$1
	shift
	mkdir -p "$bw_dir"
	for bw_tool in cat sh jq node dirname; do
		case " $* " in *" $bw_tool "*) continue ;; esac
		ln -s "$(command -v "$bw_tool")" "$bw_dir/$bw_tool"
	done
}
# expect_acts <label> <project> — a message to a workflow's agent is refused.
expect_acts() {
	run_hook "$HOOK" "$(send_json a123)" "$2"
	check 2 "$HOOK_RC" "$1: exits 2"
	check "$REFUSAL" "$HOOK_ERR" "$1: stderr is the refusal"
}
# expect_idle <label> <project, or empty for none>
expect_idle() {
	run_hook "$HOOK" "$(send_json a123)" "$2"
	check 0 "$HOOK_RC" "$1: exits 0"
	check "" "$HOOK_ERR" "$1: stderr is empty"
}

# ─── the hook acts only in a project with a config, found through the lookup ───
expect_idle "a project with neither config" "$NONE"
expect_acts "a project config" "$PROJ"
expect_acts "a personal config only" "$PERS"
expect_acts "a linked worktree whose main checkout holds the personal config" "$WT"
expect_idle "CLAUDE_PROJECT_DIR unset" ""

# ─── the switch: only the JSON value false turns the hook off ───
SW="$T/sw"
put_config "$SW/off" project '{"hooks":{"no-workflow-messages":false}}'
put_config "$SW/str" project '{"hooks":{"no-workflow-messages":"false"}}'
put_config "$SW/zero" project '{"hooks":{"no-workflow-messages":0}}'
put_config "$SW/null" project '{"hooks":{"no-workflow-messages":null}}'
put_config "$SW/other" project '{"hooks":{"turn-cap":false,"screenshot-cap":false}}'
put_config "$SW/arr" project '{"hooks":[false]}'
put_config "$SW/bad" project '{"hooks": {"no-workflow-messages": false'
expect_idle "hooks.no-workflow-messages false" "$SW/off"
expect_acts 'hooks.no-workflow-messages "false"' "$SW/str"
expect_acts "hooks.no-workflow-messages 0" "$SW/zero"
expect_acts "hooks.no-workflow-messages null" "$SW/null"
expect_acts "other hooks set to false" "$SW/other"
expect_acts "a hooks that is not an object" "$SW/arr"
expect_acts "a config that is not JSON" "$SW/bad"

# ─── the commands the hook needs ───
NONODE="$T/bin-nonode"
bin_without "$NONODE" node
run_path "$NONODE" "$PROJ" "$(send_json a123)"
check 0 "$HOOK_RC" "no node on PATH: exits 0"
check "" "$HOOK_ERR" "no node on PATH: stderr is empty"
NOJQ="$T/bin-nojq"
bin_without "$NOJQ" jq
run_path "$NOJQ" "$PROJ" "$(send_json a123)"
check 0 "$HOOK_RC" "no jq on PATH: exits 0"
check "" "$HOOK_ERR" "no jq on PATH: stderr is empty"

STUBDIR="$T/stubs"
mkdir -p "$STUBDIR"
RUNNER_MARKER="$T/runner-ran"
printf '%s\n' '#!/bin/sh' "echo ran >>'$RUNNER_MARKER'" 'exec "$@"' >"$STUBDIR/myrunner"
chmod +x "$STUBDIR/myrunner"
put_config "$T/runner" project '{"runner":"myrunner"}'
put_config "$T/norunner" project '{"runner":"c2a-no-such-runner --flag"}'
run_path "$STUBDIR:$PATH" "$T/runner" "$(send_json a123)"
check 2 "$HOOK_RC" "a runner on PATH: the message is refused"
check "$REFUSAL" "$HOOK_ERR" "a runner on PATH: stderr is the refusal"
check "ran" "$(cat "$RUNNER_MARKER" 2>/dev/null)" "a runner on PATH: the runner was run"
run_path "$STUBDIR:$PATH" "$T/norunner" "$(send_json a123)"
check 0 "$HOOK_RC" "a runner not installed: exits 0"
check "" "$HOOK_ERR" "a runner not installed: stderr is empty"

# Every command a logging stub that execs the real one.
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
run_path "$LOGBIN" "$NONE" "$(send_json a123)"
check 0 "$HOOK_RC" "no config, logging PATH: exits 0"
check "" "$(grep -xE 'jq|node' "$STUB_LOG")" "no config, logging PATH: neither jq nor node starts"
: >"$STUB_LOG"
# With CLAUDE_PROJECT_DIR unset, or empty, the wrapper stops before it starts sh for the lookup.
(unset CLAUDE_PROJECT_DIR; printf '%s' "$(send_json a123)" | PATH="$LOGBIN" /bin/sh "$HOOK" >/dev/null 2>&1)
run_path "$LOGBIN" "" "$(send_json a123)"
check "" "$(grep -x sh "$STUB_LOG")" "CLAUDE_PROJECT_DIR unset or empty, logging PATH: sh is not started"
: >"$STUB_LOG"
run_path "$LOGBIN" "$PROJ" "$(send_json a123)"
check 2 "$HOOK_RC" "a config, logging PATH: the message is refused"
check_contains "node" "$(cat "$STUB_LOG")" "a config, logging PATH: node is logged, so the stubs are in use"

# ─── a workflow-spawned agent, in every spelling of its name ───
assert_hook_json "to a123 blocked"             "$HOOK" "$(send_json 'a123')"          2
assert_hook_json "to 'a123 [434fb6]' blocked"  "$HOOK" "$(send_json 'a123 [434fb6]')" 2
assert_hook_json "to a123[434fb6] blocked"     "$HOOK" "$(send_json 'a123[434fb6]')"  2
assert_hook_json "to agent-a123 blocked"       "$HOOK" "$(send_json 'agent-a123')"    2
assert_hook_json "to ' A123 ' blocked"         "$HOOK" "$(send_json ' A123 ')"        2

# ─── any other target passes ───
assert_hook_json "unknown agent a999 allowed"          "$HOOK" "$(send_json 'a999')"                 0
assert_hook_json "main allowed"                        "$HOOK" "$(send_json 'main')"                 0
assert_hook_json "named agent allowed"                 "$HOOK" "$(send_json 'core-workflow-review')" 0
assert_hook_json "empty target allowed"                "$HOOK" "$(send_json '')"                     0

# ─── a session with no workflows dir passes ───
NOWF=$(jq -n --arg t "$BASE/other.jsonl" '{tool_name: "SendMessage", tool_input: {to: "a123"}, transcript_path: $t}')
assert_hook_json "session without a workflows dir allowed" "$HOOK" "$NOWF" 0

# ─── the refusal is the text, byte for byte ───
send_json a123 | sh "$HOOK" 2>"$T/stderr-block" >/dev/null
check 2 "$?" "blocked message exits 2"
printf '%s\n' "$REFUSAL" >"$T/refusal"
cmp -s "$T/refusal" "$T/stderr-block"
check 0 "$?" "the refusal is the text, byte for byte"
block_err=$(cat "$T/stderr-block")
check_contains "a123 was spawned by workflow wf_1" "$block_err" "stderr names the agent and the workflow"
check_absent "notes file" "$block_err" "the refusal names no notes file"
check_absent "CLAUDE.md" "$block_err" "the refusal names no CLAUDE.md"

rm -rf "$T"
require_min_assertions 53
report_and_exit
