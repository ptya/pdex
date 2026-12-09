#!/bin/sh
# Regression tests for ../screenshot-cap.sh — in a project with a config, caps the images one
# subagent may view; the main session and non-image files are never counted.
# Run directly: sh hooks/scripts/tests/screenshot-cap.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../screenshot-cap.sh"

T=$(mktemp -d "${TMPDIR:-/tmp}/screenshot-cap-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
HOME="$T/home" TMPDIR="$T/tmp"
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export HOME TMPDIR GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset CORE_WORKFLOW_SCOPE_FILES CORE_WORKFLOW_SCREENSHOT_CAP
mkdir -p "$HOME" "$TMPDIR"
SID="test$$"
SLOTS="$TMPDIR/core-workflow-screenshot-cap"

read_json() {
	if [ -n "${2:-}" ]; then
		jq -n --arg s "$SID" --arg f "$1" --arg a "$2" '{session_id: $s, tool_name: "Read", tool_input: {file_path: $f}, agent_id: $a}'
	else
		jq -n --arg s "$SID" --arg f "$1" '{session_id: $s, tool_name: "Read", tool_input: {file_path: $f}}'
	fi
}
# typed_json <agent> <agent_type as JSON>
typed_json() {
	jq -n --arg s "$SID" --arg a "$1" --argjson ty "$2" \
		'{session_id: $s, tool_name: "Read", tool_input: {file_path: "/s/t.png"}, agent_id: $a, agent_type: $ty}'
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
# expect_acts <label> <project> <agent> — one image view claims the agent's first slot.
expect_acts() {
	run_hook "$HOOK" "$(read_json /s/a.png "$3")" "$2"
	check 0 "$HOOK_RC" "$1: exits 0"
	check 1 "$(slot_count "$3")" "$1: the hook claims a slot"
}
# expect_idle <label> <project, or empty for none> <agent>
expect_idle() {
	run_hook "$HOOK" "$(read_json /s/a.png "$3")" "$2"
	check 0 "$HOOK_RC" "$1: exits 0"
	check "" "$HOOK_ERR" "$1: stderr is empty"
	check 0 "$(slot_count "$3")" "$1: no slot is claimed"
}
# views_before_block <payload> <project> <max> — prints how many views exit 0 before the first that
# does not, at most max.
views_before_block() {
	vb_n=0
	while [ "$vb_n" -lt "$3" ]; do
		printf '%s' "$1" | CLAUDE_PROJECT_DIR="$2" sh "$HOOK" >/dev/null 2>&1 || break
		vb_n=$((vb_n + 1))
	done
	printf '%s\n' "$vb_n"
}

# ─── the hook acts only in a project with a config, found through the lookup ───
expect_idle "a project with neither config" "$NONE" s1
expect_acts "a project config" "$PROJ" s2
expect_acts "a personal config only" "$PERS" s3
expect_acts "a linked worktree whose main checkout holds the personal config" "$WT" s4
expect_idle "CLAUDE_PROJECT_DIR unset" "" s5

# ─── the switch: only the JSON value false turns the hook off ───
SW="$T/sw"
put_config "$SW/off" project '{"hooks":{"screenshot-cap":false}}'
put_config "$SW/str" project '{"hooks":{"screenshot-cap":"false"}}'
put_config "$SW/zero" project '{"hooks":{"screenshot-cap":0}}'
put_config "$SW/null" project '{"hooks":{"screenshot-cap":null}}'
put_config "$SW/other" project '{"hooks":{"turn-cap":false,"no-workflow-messages":false}}'
put_config "$SW/arr" project '{"hooks":[false]}'
put_config "$SW/bad" project '{"hooks": {"screenshot-cap": false'
expect_idle "hooks.screenshot-cap false" "$SW/off" w1
expect_acts 'hooks.screenshot-cap "false"' "$SW/str" w2
expect_acts "hooks.screenshot-cap 0" "$SW/zero" w3
expect_acts "hooks.screenshot-cap null" "$SW/null" w4
expect_acts "other hooks set to false" "$SW/other" w5
expect_acts "a hooks that is not an object" "$SW/arr" w6
expect_acts "a config that is not JSON" "$SW/bad" w7

# ─── the commands the hook needs ───
NONODE="$T/bin-nonode"
bin_without "$NONODE" node
run_path "$NONODE" "$PROJ" "$(read_json /s/a.png p1)"
check 0 "$HOOK_RC" "no node on PATH: exits 0"
check "" "$HOOK_ERR" "no node on PATH: stderr is empty"
check 0 "$(slot_count p1)" "no node on PATH: no slot is claimed"
NOJQ="$T/bin-nojq"
bin_without "$NOJQ" jq
run_path "$NOJQ" "$PROJ" "$(read_json /s/a.png p2)"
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
run_path "$STUBDIR:$PATH" "$T/runner" "$(read_json /s/a.png r1)"
check 0 "$HOOK_RC" "a runner on PATH: exits 0"
check 1 "$(slot_count r1)" "a runner on PATH: the hook claims a slot"
check "ran" "$(cat "$RUNNER_MARKER" 2>/dev/null)" "a runner on PATH: the runner was run"
run_path "$STUBDIR:$PATH" "$T/norunner" "$(read_json /s/a.png r2)"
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
run_path "$LOGBIN" "$NONE" "$(read_json /s/a.png l1)"
check 0 "$HOOK_RC" "no config, logging PATH: exits 0"
check "" "$(grep -xE 'jq|node' "$STUB_LOG")" "no config, logging PATH: neither jq nor node starts"
: >"$STUB_LOG"
# With CLAUDE_PROJECT_DIR unset, or empty, the wrapper stops before it starts sh for the lookup.
(unset CLAUDE_PROJECT_DIR; printf '%s' "$(read_json /s/a.png l3)" | PATH="$LOGBIN" /bin/sh "$HOOK" >/dev/null 2>&1)
run_path "$LOGBIN" "" "$(read_json /s/a.png l3)"
check "" "$(grep -x sh "$STUB_LOG")" "CLAUDE_PROJECT_DIR unset or empty, logging PATH: sh is not started"
: >"$STUB_LOG"
run_path "$LOGBIN" "$PROJ" "$(read_json /s/a.png l2)"
check 1 "$(slot_count l2)" "a config, logging PATH: the hook claims a slot"
check_contains "node" "$(cat "$STUB_LOG")" "a config, logging PATH: node is logged, so the stubs are in use"
: >"$STUB_LOG"
run_path "$LOGBIN" "$PROJ" "$(read_json /s/a.png)"
check 0 "$HOOK_RC" "a main-session view, logging PATH: exits 0"
check "cat" "$(cat "$STUB_LOG")" "a main-session view starts no command but cat"

# ─── cap 2: per agent, images only ───
CORE_WORKFLOW_SCREENSHOT_CAP=2
export CORE_WORKFLOW_SCREENSHOT_CAP
assert_hook_json "a1 first image allowed"            "$HOOK" "$(read_json /s/a.png a1)"    0
assert_hook_json "a1 non-image does not count"       "$HOOK" "$(read_json /s/notes.md a1)" 0
assert_hook_json "a1 second image (upper-case ext)"  "$HOOK" "$(read_json /s/B.JPG a1)"    0
assert_hook_json "a1 third image blocked"            "$HOOK" "$(read_json /s/c.png a1)"    2
assert_hook_json "a2 has its own count"              "$HOOK" "$(read_json /s/c.png a2)"    0
for i in 1 2 3 4; do
	assert_hook_json "main session image $i never capped" "$HOOK" "$(read_json /s/d.png)"  0
done
assert_hook_json "a1 non-image still allowed past the cap" "$HOOK" "$(read_json /s/notes.md a1)" 0

read_json /s/c.png a1 | sh "$HOOK" 2>"$T/stderr-cap" >/dev/null
check 2 "$?" "an over-cap view exits 2"
printf '%s\n' 'BLOCKED: Image cap reached: 2 images viewed in this agent. Prove layout facts with a script (overflow check, contrast gate) instead. The switch is `hooks.screenshot-cap` in the workflow config.' >"$T/refusal2"
cmp -s "$T/refusal2" "$T/stderr-cap"
check 0 "$?" "the refusal is the text, byte for byte"
cap_err=$(cat "$T/stderr-cap")
check_contains "Image cap reached: 2 images" "$cap_err" "stderr names the cap in force"
check_absent "notes file" "$cap_err" "the refusal names no notes file"
check_absent "CLAUDE.md" "$cap_err" "the refusal names no CLAUDE.md"

# ─── hooks.capExemptAgentTypes, cap 2 ───
put_config "$T/ex" project '{"hooks":{"capExemptAgentTypes":["Explore"]}}'
put_config "$T/exstr" project '{"hooks":{"capExemptAgentTypes":"Explore"}}'
put_config "$T/exnum" project '{"hooks":{"capExemptAgentTypes":[1]}}'
check 8 "$(views_before_block "$(typed_json e1 '"Explore"')" "$T/ex" 8)" "an exempt agent_type passes far past the cap"
check 0 "$(slot_count e1)" "an exempt agent_type claims no slot"
check 2 "$(views_before_block "$(typed_json e2 '"explore"')" "$T/ex" 8)" "agent_type explore is capped"
check 2 "$(views_before_block "$(typed_json e3 '"general-purpose"')" "$T/ex" 8)" "agent_type general-purpose is capped"
check 2 "$(views_before_block "$(read_json /s/t.png e4)" "$T/ex" 8)" "a payload with no agent_type is capped"
check 2 "$(views_before_block "$(typed_json e5 '"Explore"')" "$T/exstr" 8)" "a capExemptAgentTypes string exempts nobody"
check 2 "$(views_before_block "$(typed_json e6 '"1"')" "$T/exnum" 8)" 'a capExemptAgentTypes of [1] does not exempt "1"'
check 2 "$(views_before_block "$(typed_json e7 '1')" "$T/exnum" 8)" "a capExemptAgentTypes of [1] does not exempt 1"
# The config's path reaches the worker as one argument, a space in it included.
put_config "$T/sp ace" project '{"hooks":{"capExemptAgentTypes":["Explore"]}}'
check 8 "$(views_before_block "$(typed_json e8 '"Explore"')" "$T/sp ace" 8)" "a project path with a space: an exempt agent_type passes far past the cap"
check 0 "$(slot_count e8)" "a project path with a space: an exempt agent_type claims no slot"

# ─── the default cap is 12 ───
unset CORE_WORKFLOW_SCREENSHOT_CAP
i=0
while [ "$i" -lt 12 ]; do
	run_hook "$HOOK" "$(read_json /s/e.png dflt)" "$PROJ"
	[ "$HOOK_RC" = "0" ] || break
	i=$((i + 1))
done
check 12 "$i" "twelve images pass under the default cap"
run_hook "$HOOK" "$(read_json /s/e.png dflt)" "$PROJ"
check 2 "$HOOK_RC" "the thirteenth image is blocked under the default cap"

# An empty or non-number cap means the default cap.
for bad in empty abc; do
	case $bad in empty) CORE_WORKFLOW_SCREENSHOT_CAP= ;; *) CORE_WORKFLOW_SCREENSHOT_CAP=$bad ;; esac
	export CORE_WORKFLOW_SCREENSHOT_CAP
	check 12 "$(views_before_block "$(read_json /s/e.png "cap$bad")" "$PROJ" 13)" "a cap of $bad: twelve images pass"
	run_hook "$HOOK" "$(read_json /s/e.png "cap$bad")" "$PROJ"
	check 2 "$HOOK_RC" "a cap of $bad: the thirteenth image is blocked"
	check_contains "Image cap reached: 12 images" "$HOOK_ERR" "a cap of $bad: the refusal names the default cap"
done
unset CORE_WORKFLOW_SCREENSHOT_CAP

# ─── cap 3: ten parallel reads let exactly three through ───
CORE_WORKFLOW_SCREENSHOT_CAP=3
export CORE_WORKFLOW_SCREENSHOT_CAP
PAR_OUT="$TMPDIR/par"
mkdir -p "$PAR_OUT"
PAR_JSON=$(read_json /s/x.png par)
i=0
while [ "$i" -lt 10 ]; do
	( printf '%s' "$PAR_JSON" | sh "$HOOK" >/dev/null 2>&1; echo $? > "$PAR_OUT/$i" ) &
	i=$((i + 1))
done
wait
zeros=$(cat "$PAR_OUT"/* | grep -c '^0$')
twos=$(cat "$PAR_OUT"/* | grep -c '^2$')
check 3 "$zeros" "exactly three of ten parallel reads exit 0"
check 7 "$twos" "the other seven exit 2"

rm -rf "$T"
require_min_assertions 81
report_and_exit
