#!/bin/sh
# Regression tests for ../lib-hook-config.sh — when a hook wrapper acts, and that every stop prints
# nothing — driven through ../no-workflow-messages.sh, which runs no check of its own before it.
# "Acts" is a node stub that logs its start and execs the real node, whose worker refuses the message.
# Run directly: sh hooks/scripts/tests/hook-config.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

SCRIPTS=$(cd .. && pwd -P)
HOOK="$SCRIPTS/no-workflow-messages.sh"
REAL_NODE=$(command -v node)
DASH=$(command -v dash 2>/dev/null)

T=$(mktemp -d "${TMPDIR:-/tmp}/hook-config-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
HOME="$T/home" TMPDIR="$T/tmp"
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export HOME TMPDIR GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset PDEX_SCOPE_FILES CLAUDE_PROJECT_DIR
mkdir -p "$HOME" "$TMPDIR"

mkdir -p "$T/sess/subagents/workflows/wf_1"
: >"$T/sess/subagents/workflows/wf_1/agent-a123.jsonl"
PAYLOAD=$(jq -n --arg t "$T/sess.jsonl" '{tool_name: "SendMessage", tool_input: {to: "a123"}, transcript_path: $t}')
REFUSAL='BLOCKED: a123 was spawned by workflow wf_1. Messaging it resumes a copy next to the workflow'"'"'s own check and re-fix. Let the workflow'"'"'s loop handle it, or fix a shared-file break yourself. The switch is `hooks.no-workflow-messages` in the workflow config.'

# put_config <root> <project|personal> <content>
put_config() {
	mkdir -p "$1/.claude"
	case "$2" in
		project) printf '%s\n' "$3" >"$1/.claude/workflow.config.json" ;;
		personal) printf '%s\n' "$3" >"$1/.claude/workflow.config.local.json" ;;
	esac
}

STUBS="$T/stubs"
mkdir -p "$STUBS"
NODE_LOG="$T/node.log"
RUN_LOG="$T/run.log"
printf '%s\n' '#!/bin/sh' "printf '%s\\n' \"\$*\" >>'$NODE_LOG'" "exec '$REAL_NODE' \"\$@\"" >"$STUBS/node"
# offmyrun is what a narrowed off) arm would read as the runner of "myrun" with the switch false.
# A runner stub logs each argument on its own line, then execs from the word node on.
for rs in myrun off offmyrun; do
	printf '%s\n' '#!/bin/sh' "for a in \"\$@\"; do printf '%s\\n' \"\$a\"; done >>'$RUN_LOG'" \
		'while [ "$#" -gt 0 ] && [ "$1" != node ]; do shift; done' 'exec "$@"' >"$STUBS/$rs"
done
chmod +x "$STUBS"/*
STUB_PATH="$STUBS:$PATH"

# run_case <project> [PATH] [shell] — the hook with CLAUDE_PROJECT_DIR set to <project>.
run_case() {
	: >"$NODE_LOG"
	: >"$RUN_LOG"
	HOOK_OUT=$(printf '%s' "$PAYLOAD" | PATH="${2:-$STUB_PATH}" CLAUDE_PROJECT_DIR="$1" "${3:-/bin/sh}" "$HOOK" 2>"$T/err")
	HOOK_RC=$?
	HOOK_ERR=$(cat "$T/err")
}
node_starts() { grep -c . "$NODE_LOG" | tr -d ' '; }
expect_acts() {
	check 2 "$HOOK_RC" "$1: the worker's exit 2 passes through"
	check "$REFUSAL" "$HOOK_ERR" "$1: stderr is the worker's refusal"
	check 1 "$(node_starts)" "$1: node started once"
}
expect_stops() {
	check 0 "$HOOK_RC" "$1: exits 0"
	check "" "$HOOK_OUT" "$1: stdout is empty"
	check "" "$HOOK_ERR" "$1: stderr is empty"
	check 0 "$(node_starts)" "$1: node never started"
}
# acts <label> <project> / stops <label> <project>
acts() { run_case "$2"; expect_acts "$1"; }
stops() { run_case "$2"; expect_stops "$1"; }

# ─── 1. where the config is ───
mkdir -p "$T/none"
put_config "$T/proj" project '{}'
put_config "$T/pers" personal '{}'
put_config "$T/both-p" project '{"hooks":{"no-workflow-messages":false}}'
put_config "$T/both-p" personal '{}'
put_config "$T/both-l" project '{}'
put_config "$T/both-l" personal '{"hooks":{"no-workflow-messages":false}}'
MAIN="$T/main"
mkdir -p "$MAIN"
git -C "$MAIN" init -q
git -C "$MAIN" -c user.name=t -c user.email=t@localhost commit -q --allow-empty -m init
git -C "$MAIN" worktree add -q -b wt "$T/wt" 2>/dev/null
put_config "$MAIN" personal '{}'
put_config "$MAIN/sub" personal '{}'
mkdir -p "$T/wt/sub"
stops "no config" "$T/none"
acts "a project config" "$T/proj"
acts "a personal config only" "$T/pers"
stops "both, the project one off: the project config wins" "$T/both-p"
acts "both, the personal one off: the project config wins" "$T/both-l"
acts "a linked worktree whose main checkout holds the personal config" "$T/wt"
acts "a subdirectory root inside that worktree, its main twin holding the personal config" "$T/wt/sub"

# ─── 2. the switch: only the JSON value false stops ───
SW="$T/sw"
put_config "$SW/off" project '{"hooks":{"no-workflow-messages":false}}'
put_config "$SW/str" project '{"hooks":{"no-workflow-messages":"false"}}'
put_config "$SW/zero" project '{"hooks":{"no-workflow-messages":0}}'
put_config "$SW/null" project '{"hooks":{"no-workflow-messages":null}}'
put_config "$SW/true" project '{"hooks":{"no-workflow-messages":true}}'
put_config "$SW/other" project '{"hooks":{"turn-cap":false}}'
put_config "$SW/hfalse" project '{"hooks":false}'
put_config "$SW/harr" project '{"hooks":[]}'
put_config "$SW/hstr" project '{"hooks":"x"}'
stops "hooks.no-workflow-messages false" "$SW/off"
acts 'hooks.no-workflow-messages "false"' "$SW/str"
acts "hooks.no-workflow-messages 0" "$SW/zero"
acts "hooks.no-workflow-messages null" "$SW/null"
acts "hooks.no-workflow-messages true" "$SW/true"
acts "another hook's key false" "$SW/other"
acts '"hooks": false' "$SW/hfalse"
acts '"hooks": []' "$SW/harr"
acts '"hooks": "x"' "$SW/hstr"

# ─── 3. a config jq cannot read acts with no runner; only the first JSON value counts ───
CF="$T/cf"
put_config "$CF/bad" project '{"runner":"myrun","hooks":{"no-workflow-messages":false'
mkdir -p "$CF/empty/.claude"
: >"$CF/empty/.claude/workflow.config.json"
put_config "$CF/unread" project '{"runner":"myrun","hooks":{"no-workflow-messages":false}}'
chmod 000 "$CF/unread/.claude/workflow.config.json"
mkdir -p "$CF/dir/.claude/workflow.config.json"
put_config "$CF/two" project '{} {}'
put_config "$CF/two-off" project '{"hooks":{"no-workflow-messages":false}} {}'
put_config "$CF/two-later" project '{} {"hooks":{"no-workflow-messages":false}}'
put_config "$CF/two-runner" project '{} {"runner":"myrun"}'
for cf in bad empty unread; do
	acts "a config that is $cf" "$CF/$cf"
	check "" "$(cat "$RUN_LOG")" "a config that is $cf: no runner is used"
done
stops "a directory at the config's path (the lookup reports none)" "$CF/dir"
acts "a file holding {} {}" "$CF/two"
stops "a file whose first value turns the hook off" "$CF/two-off"
acts "a file whose second value turns the hook off" "$CF/two-later"
acts "a file whose second value sets a runner" "$CF/two-runner"
check "" "$(cat "$RUN_LOG")" "a file whose second value sets a runner: no runner is used"
chmod 600 "$CF/unread/.claude/workflow.config.json"

# ─── 4. CLAUDE_PROJECT_DIR: unset, empty, or holding a line break stops before the lookup's sh ───
LOGBIN="$T/logbin"
STUB_LOG="$T/stub.log"
mkdir -p "$LOGBIN"
for tool in cat sh jq node dirname grep sed tr git env awk basename head cut wc readlink mkdir ls uname pwd; do
	real=$(command -v "$tool") || continue
	case $real in /*) ;; *) continue ;; esac
	printf '%s\n' '#!/bin/sh' "printf '%s\\n' '$tool' >>'$STUB_LOG'" "exec '$real' \"\$@\"" >"$LOGBIN/$tool"
	chmod +x "$LOGBIN/$tool"
done
NL='
'
NLDIR="$T/nl${NL}dir"
put_config "$NLDIR-off" project '{"hooks":{"no-workflow-messages":false}}'
put_config "$NLDIR-none" project '{}'
: >"$STUB_LOG"
: >"$NODE_LOG"
HOOK_OUT=$(printf '%s' "$PAYLOAD" | env -u CLAUDE_PROJECT_DIR PATH="$LOGBIN" /bin/sh "$HOOK" 2>"$T/err")
HOOK_RC=$?
HOOK_ERR=$(cat "$T/err")
expect_stops "CLAUDE_PROJECT_DIR unset"
check "" "$(grep -x sh "$STUB_LOG")" "CLAUDE_PROJECT_DIR unset: sh is not started"
for pd in empty nl-off nl-none; do
	case $pd in empty) pdir= ;; nl-off) pdir="$NLDIR-off" ;; nl-none) pdir="$NLDIR-none" ;; esac
	: >"$STUB_LOG"
	run_case "$pdir" "$LOGBIN"
	expect_stops "CLAUDE_PROJECT_DIR $pd"
	check "" "$(grep -x sh "$STUB_LOG")" "CLAUDE_PROJECT_DIR $pd: sh is not started"
done
: >"$STUB_LOG"
run_case "$T/proj" "$LOGBIN"
check_contains "sh" "$(cat "$STUB_LOG")" "a config, logging PATH: sh is logged, so the stubs are in use"

# ─── 5. the commands a hook needs ───
# bin_with <dir> <tool>… — a PATH folder of links to the named commands only.
bin_with() {
	bw_dir=$1
	shift
	mkdir -p "$bw_dir"
	for bw_tool in "$@"; do ln -s "$(command -v "$bw_tool")" "$bw_dir/$bw_tool"; done
}
bin_with "$T/bin-nojq" cat sh
cp "$STUBS/node" "$T/bin-nojq/node"
run_case "$T/proj" "$T/bin-nojq"
expect_stops "no jq on PATH"
bin_with "$T/bin-nonode" cat sh jq
run_case "$T/proj" "$T/bin-nonode"
expect_stops "no node on PATH and no runner"

# ─── 6. the runner ───
RN="$T/rn"
put_config "$RN/plain" project '{"runner":"myrun"}'
run_case "$RN/plain"
expect_acts 'runner "myrun"'
check "node" "$(sed -n 1p "$RUN_LOG")" 'runner "myrun": the stub ran, node its first argument'

put_config "$RN/flags" project '{"runner":"myrun --flag two"}'
run_case "$RN/flags"
expect_acts 'runner "myrun --flag two"'
check "--flag${NL}two${NL}node" "$(sed -n 1,3p "$RUN_LOG")" 'runner "myrun --flag two": the stub gets --flag, two, then node'

put_config "$RN/glob" project '{"runner":"myrun *"}'
mkdir -p "$T/globcwd"
: >"$T/globcwd/a-file"
: >"$T/globcwd/b-file"
cd "$T/globcwd" || exit 1
run_case "$RN/glob"
cd "$SCRIPTS/tests" || exit 1
expect_acts 'runner "myrun *"'
check "*" "$(sed -n 1p "$RUN_LOG")" 'runner "myrun *": the stub gets a literal *'

bin_with "$T/bin-runner-node" cat sh jq
printf '%s\n' '#!/bin/sh' "printf '%s\\n' \"\$*\" >>'$RUN_LOG'" 'shift' "exec '$REAL_NODE' \"\$@\"" >"$T/bin-runner-node/myrun"
chmod +x "$T/bin-runner-node/myrun"
run_case "$RN/plain" "$T/bin-runner-node"
check 2 "$HOOK_RC" 'runner "myrun" that supplies node, none on PATH: the worker'"'"'s exit 2 passes through'
check "$REFUSAL" "$HOOK_ERR" 'runner "myrun" that supplies node, none on PATH: stderr is the refusal'
check_contains "node " "$(cat "$RUN_LOG")" 'runner "myrun" that supplies node, none on PATH: the runner ran'

put_config "$RN/missing" project '{"runner":"nosuchcmd"}'
stops 'runner "nosuchcmd"' "$RN/missing"

# A runner holding a slash is tested as written, relative to the hook's working directory.
RELCWD="$T/relcwd"
mkdir -p "$RELCWD/adir"
cp "$STUBS/myrun" "$RELCWD/myrun"
cp "$STUBS/myrun" "$RELCWD/notexec"
chmod +x "$RELCWD/myrun"
chmod -x "$RELCWD/notexec"
cd "$RELCWD" || exit 1
put_config "$RN/rel" project '{"runner":"./myrun"}'
run_case "$RN/rel"
expect_acts 'runner "./myrun" in the working directory'
check "node" "$(sed -n 1p "$RUN_LOG")" 'runner "./myrun": the stub ran, node its first argument'
put_config "$RN/relabs" project "{\"runner\":\"$RELCWD/myrun\"}"
run_case "$RN/relabs"
expect_acts 'runner as an absolute path to the stub'
check "node" "$(sed -n 1p "$RUN_LOG")" 'runner as an absolute path: the stub ran'
for rel in nosuch adir notexec; do
	put_config "$RN/rel-$rel" project "{\"runner\":\"./$rel\"}"
	run_case "$RN/rel-$rel"
	expect_stops "runner \"./$rel\""
done
cd "$SCRIPTS/tests" || exit 1

for word in exit eval exec return .; do
	put_config "$RN/w$word" project "{\"runner\":\"$word\"}"
	for sh_path in /bin/sh $DASH; do
		run_case "$RN/w$word" "" "$sh_path"
		expect_stops "runner \"$word\" under $sh_path"
	done
done

put_config "$RN/off" project '{"runner":"off"}'
run_case "$RN/off"
expect_acts 'runner "off"'
check "node" "$(sed -n 1p "$RUN_LOG")" 'runner "off": the stub named off ran'

put_config "$RN/num" project '{"runner":5}'
put_config "$RN/true" project '{"runner":true}'
put_config "$RN/arr" project '{"runner":["myrun"]}'
for rv in num true arr; do
	run_case "$RN/$rv"
	expect_acts "runner of a $rv"
	check "" "$(cat "$RUN_LOG")" "runner of a $rv: no runner is used"
	check "$SCRIPTS/no-workflow-messages.mjs" "$(cat "$NODE_LOG")" "runner of a $rv: node gets the worker alone"
done

# ─── the switch is named after the sourcing wrapper's file, read from $0 ───
PLUG="$T/plug"
mkdir -p "$PLUG/hooks/scripts" "$PLUG/skills/init"
cp -R "$SCRIPTS/../../skills/init/scripts" "$PLUG/skills/init/scripts"
cp "$SCRIPTS/no-workflow-messages.mjs" "$PLUG/hooks/scripts/"
cp "$SCRIPTS/lib-hook-config.sh" "$PLUG/hooks/scripts/" 2>/dev/null
cp "$HOOK" "$PLUG/hooks/scripts/renamed-hook.sh"
put_config "$T/ren-off" project '{"hooks":{"renamed-hook":false}}'
put_config "$T/ren-other" project '{"hooks":{"no-workflow-messages":false}}'
HOOK="$PLUG/hooks/scripts/renamed-hook.sh"
stops "a copy named renamed-hook.sh, hooks.renamed-hook false" "$T/ren-off"
acts "a copy named renamed-hook.sh, hooks.no-workflow-messages false" "$T/ren-other"

HOOK="$SCRIPTS/no-workflow-messages.sh"

# ─── installed: a path holding a slash that is a regular file with the execute bit ───
# A word found only as a file without the execute bit is not installed, under either shell.
bin_with "$T/bin-nx-node" cat sh jq
cp "$STUBS/node" "$T/bin-nx-node/node"
chmod -x "$T/bin-nx-node/node"
bin_with "$T/bin-nx-run" cat sh jq
cp "$STUBS/node" "$T/bin-nx-run/node"
cp "$STUBS/myrun" "$T/bin-nx-run/myrun"
chmod -x "$T/bin-nx-run/myrun"
for sh_path in /bin/sh $DASH; do
	run_case "$T/proj" "$T/bin-nx-node" "$sh_path"
	expect_stops "node without the execute bit, no runner, under $sh_path"
	run_case "$RN/plain" "$T/bin-nx-run" "$sh_path"
	expect_stops "runner word without the execute bit, under $sh_path"
done
# Such a file earlier on PATH than an executable one of the same name does not hide it: the shell runs the later one.
mkdir -p "$T/bin-nx-first"
cp "$STUBS/node" "$STUBS/myrun" "$T/bin-nx-first/"
chmod -x "$T/bin-nx-first/node" "$T/bin-nx-first/myrun"
bin_with "$T/bin-x-later" cat sh jq
cp "$STUBS/node" "$STUBS/myrun" "$T/bin-x-later/"
for sh_path in /bin/sh $DASH; do
	run_case "$T/proj" "$T/bin-nx-first:$T/bin-x-later" "$sh_path"
	expect_acts "node without the execute bit before an executable node, no runner, under $sh_path"
	run_case "$RN/plain" "$T/bin-nx-first:$T/bin-x-later" "$sh_path"
	expect_acts "runner word without the execute bit before an executable one, under $sh_path"
	check "node" "$(sed -n 1p "$RUN_LOG")" "runner word without the execute bit before an executable one, under $sh_path: the later stub ran"
done
mkdir -p "$T/cwd-node"
cp "$STUBS/node" "$T/cwd-node/"
cd "$T/cwd-node" || exit 1
for sh_path in /bin/sh $DASH; do
	run_case "$T/proj" "$T/bin-nx-first::$T/bin-nonode" "$sh_path"
	expect_acts "node without the execute bit before an empty PATH entry, an executable node in the working directory, under $sh_path"
	run_case "$T/proj" ":$T/bin-nonode" "$sh_path"
	expect_acts "a leading empty PATH entry, an executable node in the working directory, under $sh_path"
done
cd "$SCRIPTS/tests" || exit 1

# A command found through a relative PATH entry is installed; the entry resolves in the hook's working directory.
RELP="$T/relpath"
mkdir -p "$RELP/rj" "$RELP/node_modules/.bin" "$RELP/rr"
bin_with "$T/bin-rel-nojq" cat sh
cp "$STUBS/node" "$T/bin-rel-nojq/node"
bin_with "$T/bin-rel-nonode" cat sh jq
ln -s "$(command -v jq)" "$RELP/rj/jq"
cp "$STUBS/node" "$RELP/node_modules/.bin/node"
cp "$T/bin-runner-node/myrun" "$RELP/rr/myrun"
cd "$RELP" || exit 1
for sh_path in /bin/sh $DASH; do
	run_case "$T/proj" "./rj:$T/bin-rel-nojq" "$sh_path"
	expect_acts "jq found only through ./rj, under $sh_path"
	run_case "$T/proj" "node_modules/.bin:$T/bin-rel-nonode" "$sh_path"
	expect_acts "node found only through node_modules/.bin, under $sh_path"
	run_case "$RN/plain" "./rr:$T/bin-rel-nonode" "$sh_path"
	check 2 "$HOOK_RC" "runner found only through ./rr, under $sh_path: the worker's exit 2 passes through"
	check "$REFUSAL" "$HOOK_ERR" "runner found only through ./rr, under $sh_path: stderr is the refusal"
	check_contains "node " "$(cat "$RUN_LOG")" "runner found only through ./rr, under $sh_path: the runner ran"
done
cd "$SCRIPTS/tests" || exit 1

# ─── the switch and the runner, each read exactly ───
put_config "$SW/off-num" project '{"runner":5,"hooks":{"no-workflow-messages":false}}'
put_config "$SW/off-run" project '{"runner":"myrun","hooks":{"no-workflow-messages":false}}'
put_config "$SW/harr-run" project '{"runner":"myrun","hooks":[]}'
put_config "$SW/blank" project '{"runner":"   "}'
stops "the switch false, runner 5" "$SW/off-num"
stops "the switch false, a runner set" "$SW/off-run"
check "" "$(cat "$RUN_LOG")" "the switch false, a runner set: no runner is used"
run_case "$SW/harr-run"
expect_acts '"hooks": [] with a runner'
check "node" "$(sed -n 1p "$RUN_LOG")" '"hooks": [] with a runner: the runner stub ran'
run_case "$SW/blank"
expect_acts 'runner "   "'
check "" "$(cat "$RUN_LOG")" 'runner "   ": no runner is used'
check "$SCRIPTS/no-workflow-messages.mjs" "$(cat "$NODE_LOG")" 'runner "   ": node gets the worker alone'

# The lookup's stderr is not let through.
: >"$T/plain-file"
run_case "$T/plain-file"
expect_stops "CLAUDE_PROJECT_DIR naming a regular file"

# A wrapper started by a bare file name finds the lookup beside it.
cd "$SCRIPTS" || exit 1
HOOK=no-workflow-messages.sh
run_case "$T/proj"
HOOK="$SCRIPTS/no-workflow-messages.sh"
cd "$SCRIPTS/tests" || exit 1
expect_acts "wrapper started as a bare file name from its own folder"

# hook_runner_ready and hook_config leave the caller's -f and positional parameters as they were.
cat >"$PLUG/hooks/scripts/probe.sh" <<'EOF'
case $0 in
*/*) here=${0%/*} ;;
*) here=. ;;
esac
. "$here/lib-hook-config.sh"
set -- a 'b c'
printf '%s\n%s\n' "$-" "$#:$1:$2"
hook_config
hook_runner_ready node
printf '%s\n%s\n' "$-" "$#:$1:$2"
EOF
for flag in "" -f; do
	PROBE_OUT=$(CLAUDE_PROJECT_DIR="$RN/glob" PATH="$STUB_PATH" /bin/sh $flag "$PLUG/hooks/scripts/probe.sh" 2>&1)
	check "$(printf '%s' "$PROBE_OUT" | sed -n 1p)" "$(printf '%s' "$PROBE_OUT" | sed -n 3p)" "probe started with flag '$flag': the shell flags are unchanged"
	check "$(printf '%s' "$PROBE_OUT" | sed -n 2p)" "$(printf '%s' "$PROBE_OUT" | sed -n 4p)" "probe started with flag '$flag': the positional parameters are unchanged"
	case $(printf '%s' "$PROBE_OUT" | sed -n 1p) in
	*f*) probe_has=yes ;;
	*) probe_has=no ;;
	esac
	probe_want=no
	[ -n "$flag" ] && probe_want=yes
	check "$probe_want" "$probe_has" "probe started with flag '$flag': -f is set exactly when the caller set it"
done

# The payload reaches the worker's stdin byte for byte.
bin_with "$T/bin-stdin" cat sh jq
printf '%s\n' '#!/bin/sh' "cat >'$T/stdin.out'" >"$T/bin-stdin/node"
chmod +x "$T/bin-stdin/node"
printf '%s' 'a\cb\nc\\d' >"$T/stdin.expected"
PAYLOAD_RAW=$(cat "$T/stdin.expected")
for sh_path in /bin/sh $DASH; do
	rm -f "$T/stdin.out"
	printf '%s' "$PAYLOAD_RAW" | PATH="$T/bin-stdin" CLAUDE_PROJECT_DIR="$T/proj" "$sh_path" "$HOOK" >/dev/null 2>&1
	cmp -s "$T/stdin.expected" "$T/stdin.out"
	check 0 "$?" "a payload holding backslash-c and backslash-n reaches the worker unchanged, under $sh_path"
done

# ─── hook_main: the main checkout's folder when <dir>'s config is that checkout's personal one ───
# The probe sets HOOK_MAIN beforehand, so an empty result shows hook_main cleared it.
cat >"$PLUG/hooks/scripts/probe-main.sh" <<'EOF'
case $0 in
*/*) here=${0%/*} ;;
*) here=. ;;
esac
. "$here/lib-hook-config.sh"
HOOK_MAIN=stale
hook_main "$1"
printf '%s|%s\n' "$?" "$HOOK_MAIN"
EOF
# main_case <label> <dir> <rc> <HOOK_MAIN> [probe] — the probe's stdout is its one line, its stderr empty.
main_case() {
	MAIN_OUT=$(/bin/sh "${5:-$PLUG/hooks/scripts/probe-main.sh}" "$2" 2>"$T/err")
	check "$3|$4" "$MAIN_OUT" "hook_main, $1: returns $3, HOOK_MAIN '$4', prints only the probe's line"
	check "" "$(cat "$T/err")" "hook_main, $1: stderr is empty"
}
PM="$T/pmain"
mkdir -p "$PM"
git -C "$PM" init -q
put_config "$PM" project '{}'
git -C "$PM" add .claude
git -C "$PM" -c user.name=t -c user.email=t@localhost commit -q -m init
git -C "$PM" worktree add -q -b wt "$T/pwt" 2>/dev/null
put_config "$PM" personal '{}'
NC="$T/nocfg"
mkdir -p "$NC"
git -C "$NC" init -q
git -C "$NC" -c user.name=t -c user.email=t@localhost commit -q --allow-empty -m init
git -C "$NC" worktree add -q -b wt "$T/ncwt" 2>/dev/null
main_case "the main checkout in personal scope" "$MAIN" 1 ""
main_case "a linked worktree whose config is the main checkout's personal one" "$T/wt" 0 "$MAIN"
main_case "a subdirectory inside that worktree, its main twin holding the personal config" "$T/wt/sub" 0 "$MAIN/sub"
main_case "a linked worktree holding the project config, the main checkout a personal one too" "$T/pwt" 1 ""
main_case "a linked worktree with no config in either checkout" "$T/ncwt" 1 ""
main_case "a folder that is no git repository, holding a personal config" "$T/pers" 1 ""
main_case "a regular file, which the lookup refuses on stderr" "$T/plain-file" 1 ""

# A lookup reporting a main: line under another scope is refused: the probe's lookup is a stub.
PS="$T/plug-stub"
mkdir -p "$PS/hooks/scripts" "$PS/skills/init/scripts"
cp "$SCRIPTS/lib-hook-config.sh" "$PLUG/hooks/scripts/probe-main.sh" "$PS/hooks/scripts/"
printf '%s\n' '#!/bin/sh' "printf 'scope: project\\nconfig: /x/c.json\\nmain: /x\\n'" >"$PS/skills/init/scripts/resolve-config.sh"
main_case "a stub lookup printing scope: project with a main: line" "$T/wt" 1 "" "$PS/hooks/scripts/probe-main.sh"

# hook_main leaves hook_config's results as they were, and hook_config's next call gives the same ones.
cat >"$PLUG/hooks/scripts/probe-both.sh" <<'EOF'
case $0 in
*/*) here=${0%/*} ;;
*) here=. ;;
esac
. "$here/lib-hook-config.sh"
hook_config
printf '%s|%s|%s\n' "$?" "$HOOK_CONFIG" "$HOOK_RUNNER"
hook_main "$1"
printf '%s|%s|%s\n' "$?" "$HOOK_CONFIG" "$HOOK_RUNNER"
hook_config
printf '%s|%s|%s\n' "$?" "$HOOK_CONFIG" "$HOOK_RUNNER"
EOF
BOTH_OUT=$(CLAUDE_PROJECT_DIR="$RN/plain" PATH="$STUB_PATH" /bin/sh "$PLUG/hooks/scripts/probe-both.sh" "$T/wt" 2>&1)
check "0|$RN/plain/.claude/workflow.config.json|myrun" "$(printf '%s' "$BOTH_OUT" | sed -n 1p)" \
	"hook_config before hook_main: acts with the config and its runner"
check "0|$RN/plain/.claude/workflow.config.json|myrun" "$(printf '%s' "$BOTH_OUT" | sed -n 2p)" \
	"hook_main returns 0 and leaves HOOK_CONFIG and HOOK_RUNNER as hook_config set them"
check "$(printf '%s' "$BOTH_OUT" | sed -n 1p)" "$(printf '%s' "$BOTH_OUT" | sed -n 3p)" \
	"hook_config after hook_main: the same results as before it"

rm -rf "$T"
require_min_assertions 301
report_and_exit
