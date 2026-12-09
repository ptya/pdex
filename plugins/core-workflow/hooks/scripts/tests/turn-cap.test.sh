#!/bin/sh
# Regression tests for ../turn-cap.sh — in a project with a config, caps the tool calls one subagent
# may make, with a short Edit/Write grace for its notes; the main session is never counted.
# Run directly: sh hooks/scripts/tests/turn-cap.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../turn-cap.sh"

T=$(mktemp -d "${TMPDIR:-/tmp}/turn-cap-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
HOME="$T/home" TMPDIR="$T/tmp"
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export HOME TMPDIR GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset CORE_WORKFLOW_SCOPE_FILES CORE_WORKFLOW_TURN_CAP
mkdir -p "$HOME" "$TMPDIR"
SID="test$$"
SLOTS="$TMPDIR/core-workflow-turn-cap"

# call_json <tool> [agent] [command]
call_json() {
	if [ -n "${2:-}" ]; then
		jq -n --arg s "$SID" --arg t "$1" --arg a "$2" --arg c "${3:-ls}" \
			'{session_id: $s, tool_name: $t, tool_input: {command: $c}, agent_id: $a}'
	else
		jq -n --arg s "$SID" --arg t "$1" --arg c "${3:-ls}" \
			'{session_id: $s, tool_name: $t, tool_input: {command: $c}}'
	fi
}
# typed_json <agent> <agent_type as JSON>
typed_json() {
	jq -n --arg s "$SID" --arg a "$1" --argjson ty "$2" \
		'{session_id: $s, tool_name: "Bash", tool_input: {command: "ls"}, agent_id: $a, agent_type: $ty}'
}
slot_count() { ls "$SLOTS/$SID-$1" 2>/dev/null | wc -l | tr -d ' '; }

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
# expect_acts <label> <project> <agent> — one call claims the agent's first slot.
expect_acts() {
	run_hook "$HOOK" "$(call_json Bash "$3")" "$2"
	check 0 "$HOOK_RC" "$1: exits 0"
	check 1 "$(slot_count "$3")" "$1: the hook claims a slot"
}
# expect_idle <label> <project, or empty for none> <agent>
expect_idle() {
	run_hook "$HOOK" "$(call_json Bash "$3")" "$2"
	check 0 "$HOOK_RC" "$1: exits 0"
	check "" "$HOOK_ERR" "$1: stderr is empty"
	check 0 "$(slot_count "$3")" "$1: no slot is claimed"
}
# calls_before_block <payload> <project> <max> — prints how many calls exit 0 before the first that
# does not, at most max.
calls_before_block() {
	cb_n=0
	while [ "$cb_n" -lt "$3" ]; do
		printf '%s' "$1" | CLAUDE_PROJECT_DIR="$2" sh "$HOOK" >/dev/null 2>&1 || break
		cb_n=$((cb_n + 1))
	done
	printf '%s\n' "$cb_n"
}

# ─── the hook acts only in a project with a config, found through the lookup ───
expect_idle "a project with neither config" "$NONE" s1
expect_acts "a project config" "$PROJ" s2
expect_acts "a personal config only" "$PERS" s3
expect_acts "a linked worktree whose main checkout holds the personal config" "$WT" s4
expect_idle "CLAUDE_PROJECT_DIR unset" "" s5

# ─── the switch: only the JSON value false turns the hook off ───
SW="$T/sw"
put_config "$SW/off" project '{"hooks":{"turn-cap":false}}'
put_config "$SW/str" project '{"hooks":{"turn-cap":"false"}}'
put_config "$SW/zero" project '{"hooks":{"turn-cap":0}}'
put_config "$SW/null" project '{"hooks":{"turn-cap":null}}'
put_config "$SW/other" project '{"hooks":{"screenshot-cap":false,"no-workflow-messages":false}}'
put_config "$SW/arr" project '{"hooks":[false]}'
put_config "$SW/bad" project '{"hooks": {"turn-cap": false'
expect_idle "hooks.turn-cap false" "$SW/off" w1
expect_acts 'hooks.turn-cap "false"' "$SW/str" w2
expect_acts "hooks.turn-cap 0" "$SW/zero" w3
expect_acts "hooks.turn-cap null" "$SW/null" w4
expect_acts "other hooks set to false" "$SW/other" w5
expect_acts "a hooks that is not an object" "$SW/arr" w6
expect_acts "a config that is not JSON" "$SW/bad" w7

# ─── the commands the hook needs ───
NONODE="$T/bin-nonode"
bin_without "$NONODE" node
run_path "$NONODE" "$PROJ" "$(call_json Bash p1)"
check 0 "$HOOK_RC" "no node on PATH: exits 0"
check "" "$HOOK_ERR" "no node on PATH: stderr is empty"
check 0 "$(slot_count p1)" "no node on PATH: no slot is claimed"
NOJQ="$T/bin-nojq"
bin_without "$NOJQ" jq
run_path "$NOJQ" "$PROJ" "$(call_json Bash p2)"
check 0 "$HOOK_RC" "no jq on PATH: exits 0"
check "" "$HOOK_ERR" "no jq on PATH: stderr is empty"
check 0 "$(slot_count p2)" "no jq on PATH: no slot is claimed"

STUBDIR="$T/stubs"
mkdir -p "$STUBDIR"
RUNNER_MARKER="$T/runner-ran"
printf '%s\n' '#!/bin/sh' "echo ran >>'$RUNNER_MARKER'" 'exec "$@"' >"$STUBDIR/myrunner"
chmod +x "$STUBDIR/myrunner"
put_config "$T/runner" project '{"runner":"myrunner"}'
put_config "$T/norunner" project '{"runner":"c2a-no-such-runner --flag"}'
run_path "$STUBDIR:$PATH" "$T/runner" "$(call_json Bash r1)"
check 0 "$HOOK_RC" "a runner on PATH: exits 0"
check 1 "$(slot_count r1)" "a runner on PATH: the hook claims a slot"
check "ran" "$(cat "$RUNNER_MARKER" 2>/dev/null)" "a runner on PATH: the runner was run"
run_path "$STUBDIR:$PATH" "$T/norunner" "$(call_json Bash r2)"
check 0 "$HOOK_RC" "a runner not installed: exits 0"
check "" "$HOOK_ERR" "a runner not installed: stderr is empty"
check 0 "$(slot_count r2)" "a runner not installed: no slot is claimed"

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
run_path "$LOGBIN" "$NONE" "$(call_json Bash l1)"
check 0 "$HOOK_RC" "no config, logging PATH: exits 0"
check "" "$(grep -xE 'jq|node' "$STUB_LOG")" "no config, logging PATH: neither jq nor node starts"
: >"$STUB_LOG"
# With CLAUDE_PROJECT_DIR unset, or empty, the wrapper stops before it starts sh for the lookup.
(unset CLAUDE_PROJECT_DIR; printf '%s' "$(call_json Bash l3 a1)" | PATH="$LOGBIN" /bin/sh "$HOOK" >/dev/null 2>&1)
run_path "$LOGBIN" "" "$(call_json Bash l3 a1)"
check "" "$(grep -x sh "$STUB_LOG")" "CLAUDE_PROJECT_DIR unset or empty, logging PATH: sh is not started"
: >"$STUB_LOG"
run_path "$LOGBIN" "$PROJ" "$(call_json Bash l2)"
check 1 "$(slot_count l2)" "a config, logging PATH: the hook claims a slot"
check_contains "node" "$(cat "$STUB_LOG")" "a config, logging PATH: node is logged, so the stubs are in use"
: >"$STUB_LOG"
run_path "$LOGBIN" "$PROJ" "$(call_json Bash)"
check 0 "$HOOK_RC" "a main-session call, logging PATH: exits 0"
check "cat" "$(cat "$STUB_LOG")" "a main-session call starts no command but cat"

# The main session's call needs nothing but `cat`: Node never starts for it.
NONODE_DIR=$(mktemp -d "$TMPDIR/nonode.XXXXXX") || exit 1
ln -s "$(command -v cat)" "$NONODE_DIR/cat"
nonode_rc=$(call_json Bash | PATH="$NONODE_DIR" /bin/sh "$HOOK" >/dev/null 2>&1; echo $?)
check 0 "$nonode_rc" "a main-session call runs with no node on PATH"

# ─── cap 3, then a grace of 5 slots for Edit, Write and MultiEdit ───
CORE_WORKFLOW_TURN_CAP=3
export CORE_WORKFLOW_TURN_CAP
BASE3='BLOCKED: Turn cap reached: 3 tool calls in this agent. Hand back now with what is done and what is left; the hand-back call (SubagentHandback) still runs.'
SWITCH='The switch is `hooks.turn-cap` in the workflow config.'
printf '%s\n' "$BASE3 5 Edit or Write calls are left for notes. $SWITCH" >"$T/refusal-left5"
printf '%s\n' "$BASE3 1 Edit or Write call is left for notes. $SWITCH" >"$T/refusal-left1"
printf '%s\n' "$BASE3 No Edit or Write call is left for notes. $SWITCH" >"$T/refusal-spent"
assert_hook_json "a1 call 1 (Read) runs"  "$HOOK" "$(call_json Read a1)" 0
assert_hook_json "a1 call 2 (Bash) runs"  "$HOOK" "$(call_json Bash a1)" 0
assert_hook_json "a1 call 3 (Grep) runs"  "$HOOK" "$(call_json Grep a1)" 0

call_json Bash a1 | sh "$HOOK" 2>"$T/stderr-left" >/dev/null
check 2 "$?" "a1 call 4 (Bash) is blocked at the cap"
cmp -s "$T/refusal-left5" "$T/stderr-left"
check 0 "$?" "the first block says 5 calls are left for notes, byte for byte"
left_err=$(cat "$T/stderr-left")
check_contains "Turn cap reached: 3 tool calls" "$left_err" "stderr names the cap in force"
check_contains "SubagentHandback" "$left_err" "the refusal names the hand-back call"
check 1 "$(printf '%s\n' "$left_err" | wc -l | tr -d ' ')" "the refusal is one line"
check_absent "notes file" "$left_err" "the refusal names no notes file"
check_absent "CLAUDE.md" "$left_err" "the refusal names no CLAUDE.md"

# A refused call spends no grace slot: the five grace slots go to Edit, Write and MultiEdit alone.
assert_hook_json "a1 Edit past the cap runs (grace)"       "$HOOK" "$(call_json Edit a1)"      0
assert_hook_json "a1 Read past the cap is blocked"         "$HOOK" "$(call_json Read a1)"      2
assert_hook_json "a1 Write past the cap runs (grace)"      "$HOOK" "$(call_json Write a1)"     0
assert_hook_json "a1 MultiEdit past the cap runs (grace)"  "$HOOK" "$(call_json MultiEdit a1)" 0
assert_hook_json "a1 Bash past the cap is blocked"         "$HOOK" "$(call_json Bash a1)"      2
assert_hook_json "a1 fourth notes call (Edit) runs"        "$HOOK" "$(call_json Edit a1)"      0
assert_hook_json "a1 fifth notes call (Write) runs"        "$HOOK" "$(call_json Write a1)"     0
check 8 "$(slot_count a1)" "a1: the cap and the grace slots are taken, refused calls took none"

call_json Edit a1 | sh "$HOOK" 2>"$T/stderr-spent" >/dev/null
check 2 "$?" "a1 Edit after the grace is spent is blocked"
cmp -s "$T/refusal-spent" "$T/stderr-spent"
check 0 "$?" "the refusal once the grace is spent says no Edit or Write call is left, byte for byte"
spent_err=$(cat "$T/stderr-spent")
check_absent "notes file" "$spent_err" "the spent refusal names no notes file"
check_absent "CLAUDE.md" "$spent_err" "the spent refusal names no CLAUDE.md"

for n in 1 2 3; do call_json Read a3 | sh "$HOOK" >/dev/null 2>&1; done
for n in 4 5 6 7; do call_json Write a3 | sh "$HOOK" >/dev/null 2>&1; done
call_json Bash a3 | sh "$HOOK" 2>"$T/stderr-left1" >/dev/null
check 2 "$?" "a3 Bash after four notes calls is blocked with 1 grace call left"
cmp -s "$T/refusal-left1" "$T/stderr-left1"
check 0 "$?" "the block with 1 left says 1 more call, byte for byte"
left1_err=$(cat "$T/stderr-left1")
check_absent "notes file" "$left1_err" "the 1-left refusal names no notes file"
check_absent "CLAUDE.md" "$left1_err" "the 1-left refusal names no CLAUDE.md"

assert_hook_json "a2 in the same session has its own count" "$HOOK" "$(call_json Bash a2)" 0

# ─── cap 3: the hand-back always runs and claims no slot ───
# expect_handback <label> <agent> <slots before and after>
expect_handback() {
	run_hook "$HOOK" "$(call_json SubagentHandback "$2")" "$PROJ"
	check 0 "$HOOK_RC" "$1: the hand-back exits 0"
	check "" "$HOOK_ERR$HOOK_OUT" "$1: the hand-back prints nothing"
	check "$3" "$(slot_count "$2")" "$1: the hand-back claims no slot"
}
for n in 1 2; do call_json Bash h1 | sh "$HOOK" >/dev/null 2>&1; done
expect_handback "h1 before the cap" h1 2
assert_hook_json "h1 Bash after the hand-back is call 3 and runs" "$HOOK" "$(call_json Bash h1)" 0
assert_hook_json "h1 next Bash is blocked at the cap" "$HOOK" "$(call_json Bash h1)" 2
for n in 1 2 3; do call_json Bash h2 | sh "$HOOK" >/dev/null 2>&1; done
expect_handback "h2 first call past the cap" h2 3
for n in 1 2; do call_json Write h2 | sh "$HOOK" >/dev/null 2>&1; done
expect_handback "h2 in the grace" h2 5
for n in 1 2 3 4; do call_json Write h2 | sh "$HOOK" >/dev/null 2>&1; done
check 8 "$(slot_count h2)" "h2: the grace is spent"
expect_handback "h2 after the grace is spent" h2 8

# ─── cap 3: ten refused calls leave all five grace slots ───
for n in 1 2 3 4 5 6 7 8 9 10 11 12 13; do call_json Bash g1 | sh "$HOOK" >/dev/null 2>&1; done
check 3 "$(slot_count g1)" "g1: ten refused Bash calls claim no slot"
check 5 "$(calls_before_block "$(call_json Write g1)" "$PROJ" 10)" "g1: after ten refused calls, five Write calls run"

i=0
while [ "$i" -lt 8 ]; do
	assert_hook_json "main session call $i never capped" "$HOOK" "$(call_json Bash)" 0
	assert_hook_json "main session call $i whose command is agent_id never capped" \
		"$HOOK" "$(call_json Bash '' agent_id)" 0
	i=$((i + 1))
done

# A slot that cannot be written is a hook error, never a reached cap.
mkdir -p "$SLOTS/${SID}-ro"
chmod 500 "$SLOTS/${SID}-ro"
run_hook "$HOOK" "$(call_json Bash ro)" "$PROJ"
check 1 "$HOOK_RC" "an unwritable slot dir exits 1, not 2"
chmod 700 "$SLOTS/${SID}-ro"

# ─── hooks.capExemptAgentTypes, cap 3 ───
put_config "$T/ex" project '{"hooks":{"capExemptAgentTypes":["Explore"]}}'
put_config "$T/exstr" project '{"hooks":{"capExemptAgentTypes":"Explore"}}'
put_config "$T/exnum" project '{"hooks":{"capExemptAgentTypes":[1]}}'
check 10 "$(calls_before_block "$(typed_json e1 '"Explore"')" "$T/ex" 10)" "an exempt agent_type passes far past the cap"
check 0 "$(slot_count e1)" "an exempt agent_type claims no slot"
check 3 "$(calls_before_block "$(typed_json e2 '"explore"')" "$T/ex" 10)" "agent_type explore is capped"
check 3 "$(calls_before_block "$(typed_json e3 '"general-purpose"')" "$T/ex" 10)" "agent_type general-purpose is capped"
check 3 "$(calls_before_block "$(call_json Bash e4)" "$T/ex" 10)" "a payload with no agent_type is capped"
check 3 "$(calls_before_block "$(typed_json e5 '"Explore"')" "$T/exstr" 10)" "a capExemptAgentTypes string exempts nobody"
check 3 "$(calls_before_block "$(typed_json e6 '"1"')" "$T/exnum" 10)" 'a capExemptAgentTypes of [1] does not exempt "1"'
check 3 "$(calls_before_block "$(typed_json e7 '1')" "$T/exnum" 10)" "a capExemptAgentTypes of [1] does not exempt 1"
# The config's path reaches the worker as one argument, a space in it included.
put_config "$T/sp ace" project '{"hooks":{"capExemptAgentTypes":["Explore"]}}'
check 10 "$(calls_before_block "$(typed_json e8 '"Explore"')" "$T/sp ace" 10)" "a project path with a space: an exempt agent_type passes far past the cap"
check 0 "$(slot_count e8)" "a project path with a space: an exempt agent_type claims no slot"

# ─── CORE_WORKFLOW_TURN_CAP counts only as a positive whole number ───
CAP_WARNING='turn-cap: CORE_WORKFLOW_TURN_CAP must be a positive whole number; using 60'
for bad in 0 abc -3 2.5 " 3"; do
	CORE_WORKFLOW_TURN_CAP=$bad
	run_hook "$HOOK" "$(call_json Bash "bad$bad")" "$PROJ"
	check 0 "$HOOK_RC" "CORE_WORKFLOW_TURN_CAP=$bad: the first call runs"
	check "$CAP_WARNING" "$HOOK_ERR" "CORE_WORKFLOW_TURN_CAP=$bad: one stderr line names the default"
done
CORE_WORKFLOW_TURN_CAP=3
run_hook "$HOOK" "$(call_json Bash good3)" "$PROJ"
check "" "$HOOK_ERR" "CORE_WORKFLOW_TURN_CAP=3 prints no stderr line"

# ─── the default cap is 60, unset or empty; the 51st call alone prints the warning ───
WARN60='Turn cap: 9 tool calls are left after this one before the cap of 60. Finish the current step. At the cap the report still goes through: the hand-back call (SubagentHandback) still runs.'
for dflt in unset empty; do
	if [ "$dflt" = unset ]; then unset CORE_WORKFLOW_TURN_CAP; else CORE_WORKFLOW_TURN_CAP=; export CORE_WORKFLOW_TURN_CAP; fi
	DFLT_JSON=$(call_json Bash "dflt$dflt")
	i=0
	noisy=0
	warn_out=
	while [ "$i" -lt 60 ]; do
		run_hook "$HOOK" "$DFLT_JSON" "$PROJ"
		[ "$HOOK_RC" = "0" ] && [ -z "$HOOK_ERR" ] || break
		if [ "$i" = 50 ]; then warn_out=$HOOK_OUT; elif [ -n "$HOOK_OUT" ]; then noisy=$((noisy + 1)); fi
		i=$((i + 1))
	done
	check 60 "$i" "CORE_WORKFLOW_TURN_CAP $dflt: sixty calls pass, with nothing on stderr"
	check 0 "$noisy" "CORE_WORKFLOW_TURN_CAP $dflt: calls 1 to 50 and 52 to 60 print nothing on stdout"
	check 1 "$(printf '%s' "$warn_out" | jq -s length 2>/dev/null)" "CORE_WORKFLOW_TURN_CAP $dflt: the 51st call prints one JSON object"
	check '["hookSpecificOutput"]' "$(printf '%s' "$warn_out" | jq -c keys 2>/dev/null)" "CORE_WORKFLOW_TURN_CAP $dflt: the warning holds hookSpecificOutput alone"
	check PreToolUse "$(printf '%s' "$warn_out" | jq -r .hookSpecificOutput.hookEventName 2>/dev/null)" "CORE_WORKFLOW_TURN_CAP $dflt: the warning's event name"
	check "$WARN60" "$(printf '%s' "$warn_out" | jq -r .hookSpecificOutput.additionalContext 2>/dev/null)" "CORE_WORKFLOW_TURN_CAP $dflt: the warning's text, byte for byte"
	run_hook "$HOOK" "$DFLT_JSON" "$PROJ"
	check 2 "$HOOK_RC" "CORE_WORKFLOW_TURN_CAP $dflt: the sixty-first Bash is blocked"
	check_contains "Turn cap reached: 60 tool calls" "$HOOK_ERR" "CORE_WORKFLOW_TURN_CAP $dflt: stderr names the default cap"
done

# ─── the hand-back at call 30, default cap ───
unset CORE_WORKFLOW_TURN_CAP
i=0
while [ "$i" -lt 29 ]; do call_json Bash hb30 | sh "$HOOK" >/dev/null 2>&1; i=$((i + 1)); done
expect_handback "hb30 at call 30" hb30 29
assert_hook_json "hb30 the next Bash runs" "$HOOK" "$(call_json Bash hb30)" 0
check 30 "$(slot_count hb30)" "hb30: the next Bash claims slot 30"

# ─── the warning: none for a cap of 10 or less, none for an exempt agent_type ───
# expect_no_warning <label> <payload> <project> <calls>
expect_no_warning() {
	nw_i=0
	nw_out=
	while [ "$nw_i" -lt "$4" ]; do
		run_hook "$HOOK" "$2" "$3"
		nw_out=$nw_out$HOOK_OUT
		nw_i=$((nw_i + 1))
	done
	check "" "$nw_out" "$1"
}
CORE_WORKFLOW_TURN_CAP=10
export CORE_WORKFLOW_TURN_CAP
expect_no_warning "a cap of 10: no call prints on stdout" "$(call_json Bash cap10)" "$PROJ" 10
CORE_WORKFLOW_TURN_CAP=11
run_hook "$HOOK" "$(call_json Bash cap11)" "$PROJ"
check "" "$HOOK_OUT" "a cap of 11: the first call prints nothing"
run_hook "$HOOK" "$(call_json Bash cap11)" "$PROJ"
check PreToolUse "$(printf '%s' "$HOOK_OUT" | jq -r .hookSpecificOutput.hookEventName 2>/dev/null)" "a cap of 11: the second call warns"
expect_no_warning "an exempt agent_type, cap 11: no call prints on stdout" "$(typed_json ex11 '"Explore"')" "$T/ex" 3

# ─── cap 3: ten parallel calls let exactly three through ───
CORE_WORKFLOW_TURN_CAP=3
export CORE_WORKFLOW_TURN_CAP
PAR_OUT="$TMPDIR/par"
mkdir -p "$PAR_OUT"
PAR_JSON=$(call_json Bash par)
i=0
while [ "$i" -lt 10 ]; do
	( printf '%s' "$PAR_JSON" | sh "$HOOK" >/dev/null 2>&1; echo $? > "$PAR_OUT/$i" ) &
	i=$((i + 1))
done
wait
zeros=$(cat "$PAR_OUT"/* | grep -c '^0$')
twos=$(cat "$PAR_OUT"/* | grep -c '^2$')
check 3 "$zeros" "exactly three of ten parallel calls exit 0"
check 7 "$twos" "the other seven exit 2"

# ─── cap 3: twenty parallel calls, ten Bash and ten Write, let exactly 3 + 5 through ───
PAR2_OUT="$TMPDIR/par2"
mkdir -p "$PAR2_OUT"
i=0
while [ "$i" -lt 20 ]; do
	if [ "$i" -lt 10 ]; then par_tool=Bash; else par_tool=Write; fi
	( call_json "$par_tool" par2 | sh "$HOOK" >/dev/null 2>&1; echo $? > "$PAR2_OUT/$i" ) &
	i=$((i + 1))
done
wait
check 8 "$(cat "$PAR2_OUT"/* | grep -c '^0$')" "exactly eight of twenty parallel calls exit 0"
check 12 "$(cat "$PAR2_OUT"/* | grep -c '^2$')" "the other twelve exit 2"
check 8 "$(slot_count par2)" "twenty parallel calls claim eight slots"

rm -rf "$T"
require_min_assertions 159
report_and_exit
