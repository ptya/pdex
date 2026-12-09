#!/bin/sh
# Regression tests for ../verify-summarize-gate.sh — the coarse PostToolUse filter that decides
# whether to pipe a Bash payload into the verify-summarize.mjs worker at all, in a project with a config.
# Run directly: sh hooks/scripts/tests/verify-summarize-gate.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../verify-summarize-gate.sh"

T=$(mktemp -d "${TMPDIR:-/tmp}/verify-summarize-gate-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
HOME="$T/home" TMPDIR="$T/tmp"
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export HOME TMPDIR GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset CORE_WORKFLOW_SCOPE_FILES
mkdir -p "$HOME" "$TMPDIR"

# Run inside a Claude Code session that loads this plugin's mod, the suite inherits the mod's
# handoff and the gate stands down in every case below; case (e) sets it on purpose.
unset CORE_WORKFLOW_VERIFY_MOD

# put_config <root> <project|personal> <content>
put_config() {
	mkdir -p "$1/.claude"
	case "$2" in
		project) printf '%s\n' "$3" >"$1/.claude/workflow.config.json" ;;
		personal) printf '%s\n' "$3" >"$1/.claude/workflow.config.local.json" ;;
	esac
}

# A stub "node" that records the argc/argv it was called with into $NODE_MARKER, rather than
# actually running the worker. Used for cases (a) to (e): the worker's own safety net (it bails on
# input it doesn't recognize) would otherwise make a broken coarse filter here go undetected —
# node getting invoked at all has to be observable independently of what the worker does with it.
STUBDIR=$(mktemp -d "$TMPDIR/gate.XXXXXX")
cat >"$STUBDIR/node" <<'EOF'
#!/bin/sh
{
	echo "argc=$#"
	for a in "$@"; do
		printf 'arg: %s\n' "$a"
	done
} >"$NODE_MARKER"
EOF
chmod +x "$STUBDIR/node"

NODE_MARKER="$T/node-marker"

# --- (a) a non-verification payload passes through untouched, and never reaches node ------------

CONFIG_DIR=$(mktemp -d "$TMPDIR/gate.XXXXXX")
put_config "$CONFIG_DIR" project '{}'

rm -f "$NODE_MARKER"
actual_exit=$(printf '%s' "echo hello world" | jq -Rs '{tool_input:{command:.}}' \
	| PATH="$STUBDIR:$PATH" CLAUDE_PROJECT_DIR="$CONFIG_DIR" NODE_MARKER="$NODE_MARKER" \
	  sh "$HOOK" >"$T/gate-stdout" 2>/dev/null; echo $?)
actual_stdout=$(cat "$T/gate-stdout")

if [ "$actual_exit" = "0" ] && [ -z "$actual_stdout" ] && [ ! -f "$NODE_MARKER" ]; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: non-verification payload — expected exit 0, empty stdout, and node never invoked"
	echo "  exit: $actual_exit, stdout: $actual_stdout"
	[ -f "$NODE_MARKER" ] && { echo "  node WAS invoked:"; cat "$NODE_MARKER"; }
fi

# --- (b) a matching payload with `runner` set invokes the worker via the runner prefix ----------
#
# The gate runs `$runner node "$worker"`, so a runner value is a real wrapper (env, arch -x86_64, …)
# that execs its remaining argv. A second stub, "myrunner", records that it ran and then execs its
# argv, so the runner-prefixed chain is seen reaching node with the worker path alone.

cat >"$STUBDIR/myrunner" <<'EOF'
#!/bin/sh
echo ran >>"$RUNNER_MARKER"
exec "$@"
EOF
chmod +x "$STUBDIR/myrunner"

RUNNER_PROJECT_DIR=$(mktemp -d "$TMPDIR/gate.XXXXXX")
put_config "$RUNNER_PROJECT_DIR" project '{"runner":"myrunner"}'

RUNNER_MARKER="$T/runner-marker"
rm -f "$NODE_MARKER" "$RUNNER_MARKER"

payload=$(printf '%s' "pnpm vitest run" | jq -Rs '{tool_input:{command:.}}')
actual_exit=$(printf '%s' "$payload" \
	| PATH="$STUBDIR:$PATH" CLAUDE_PROJECT_DIR="$RUNNER_PROJECT_DIR" \
	  NODE_MARKER="$NODE_MARKER" RUNNER_MARKER="$RUNNER_MARKER" sh "$HOOK" >/dev/null 2>&1; echo $?)

if [ "$actual_exit" = "0" ] && [ -f "$RUNNER_MARKER" ] && grep -q '^ran$' "$RUNNER_MARKER"; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: matching payload — the configured runner must be invoked before node"
	echo "  exit: $actual_exit"
	[ -f "$RUNNER_MARKER" ] && cat "$RUNNER_MARKER"
fi

if [ -f "$NODE_MARKER" ] && grep -q '^argc=1$' "$NODE_MARKER" \
	&& grep -qx 'arg: .*/verify-summarize\.mjs' "$NODE_MARKER"; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: matching payload — node must be invoked with exactly the worker path"
	[ -f "$NODE_MARKER" ] && cat "$NODE_MARKER"
fi

rm -f "$NODE_MARKER" "$RUNNER_MARKER"

# --- (c) a config with no runner key — the plain node form runs for a matching payload ------------

rm -f "$NODE_MARKER"
actual_exit=$(printf '%s' "pnpm vitest run" | jq -Rs '{tool_input:{command:.}}' \
	| PATH="$STUBDIR:$PATH" CLAUDE_PROJECT_DIR="$CONFIG_DIR" NODE_MARKER="$NODE_MARKER" \
	  sh "$HOOK" >/dev/null 2>&1; echo $?)

if [ "$actual_exit" = "0" ] && [ -f "$NODE_MARKER" ]; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: no runner key — expected exit 0 and node invoked for a matching payload"
	echo "  exit: $actual_exit"
fi
rm -f "$NODE_MARKER"

# --- (d) jq absent from PATH — still exits 0, and never leaks "jq: command not found" -----------

JQLESS_DIR=$(mktemp -d "$TMPDIR/gate.XXXXXX")
missing=""
for tool in cat sh grep dirname; do
	resolved=$(command -v "$tool" 2>/dev/null)
	if [ -n "$resolved" ]; then ln -sf "$resolved" "$JQLESS_DIR/$tool"; else missing="$missing $tool"; fi
done
# A stubbed "node": the point of this case is jq's absence, not the worker's behavior, and a real
# interpreter isn't needed to prove the gate stays silent without jq.
cat >"$JQLESS_DIR/node" <<'EOF'
#!/bin/sh
exit 0
EOF
chmod +x "$JQLESS_DIR/node"

JQLESS_PROJECT_DIR=$(mktemp -d "$TMPDIR/gate.XXXXXX")
put_config "$JQLESS_PROJECT_DIR" project '{"runner":""}'

if [ -z "$missing" ]; then
	payload_d=$(printf '%s' "pnpm vitest run" | jq -Rs '{tool_input:{command:.}}')
	# /bin/sh by absolute path: PATH governs the lookup of the command it prefixes too, so a bare
	# `sh` here would fail to resolve and exit 127 whatever the hook does.
	stderr_out=$(printf '%s' "$payload_d" \
		| PATH="$JQLESS_DIR" CLAUDE_PROJECT_DIR="$JQLESS_PROJECT_DIR" /bin/sh "$HOOK" 2>&1 >/dev/null)
	rc=$?
	if [ "$rc" = "0" ] && [ -z "$stderr_out" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: without jq the gate must exit 0 and write nothing to stderr"
		echo "  exit: $rc, stderr: $stderr_out"
	fi
else
	echo "SKIP: jq-less case — missing tools on this system:$missing"
fi

# --- (e) the mod's handoff — a matching payload never reaches node once the mod has claimed it ----

rm -f "$NODE_MARKER"
actual_exit=$(printf '%s' "pnpm vitest run" | jq -Rs '{tool_input:{command:.}}' \
	| PATH="$STUBDIR:$PATH" CLAUDE_PROJECT_DIR="$CONFIG_DIR" NODE_MARKER="$NODE_MARKER" \
	  CORE_WORKFLOW_VERIFY_MOD=1 sh "$HOOK" >/dev/null 2>&1; echo $?)

if [ "$actual_exit" = "0" ] && [ ! -f "$NODE_MARKER" ]; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: CORE_WORKFLOW_VERIFY_MOD=1 — expected exit 0 and node never invoked"
	echo "  exit: $actual_exit"
fi
rm -f "$NODE_MARKER"

# --- (e2) each word of the coarse filter alone reaches node; a payload with none of them does not ---

for word in vitest eslint svelte-check tsc typecheck type-check prettier test lint build check format; do
	rm -f "$NODE_MARKER"
	printf '%s' "{\"tool_input\":{\"command\":\"$word\"}}" \
		| PATH="$STUBDIR:$PATH" CLAUDE_PROJECT_DIR="$CONFIG_DIR" NODE_MARKER="$NODE_MARKER" sh "$HOOK" >/dev/null 2>&1
	check yes "$([ -f "$NODE_MARKER" ] && echo yes)" "a payload whose only filter word is $word starts node"
done
rm -f "$NODE_MARKER"
printf '%s' '{"tool_input":{"command":"echo hi"}}' \
	| PATH="$STUBDIR:$PATH" CLAUDE_PROJECT_DIR="$CONFIG_DIR" NODE_MARKER="$NODE_MARKER" sh "$HOOK" >/dev/null 2>&1
check no "$([ -f "$NODE_MARKER" ] && echo yes || echo no)" "a payload with no filter word does not start node"
rm -f "$NODE_MARKER"

# --- (f) a silent pass through the real worker — exit 0, nothing on stdout or stderr ------------
# A lint that passes prints nothing. Any hook output here, an error above all, sits beside an empty
# result and reads as a broken run.

stderr_out=$(jq -n '{tool_input:{command:"npm run -s lint"}, tool_response:{stdout:"", stderr:""}}' \
	| CLAUDE_PROJECT_DIR="$CONFIG_DIR" sh "$HOOK" 2>&1 >"$T/gate-stdout"; echo "rc=$?")
actual_stdout=$(cat "$T/gate-stdout")

if [ "$stderr_out" = "rc=0" ] && [ -z "$actual_stdout" ]; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: a silent pass — expected exit 0 and no output at all from the gate"
	echo "  stderr+exit: $stderr_out, stdout: $actual_stdout"
fi

# --- (g) the real worker prints a summary only in a project with a config -----------------------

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

SUMMARY_PAYLOAD=$(jq -n '{tool_input:{command:"npx vitest run"},
	tool_response:{stdout:"Test Files  1 passed (1)\n     Tests  3 passed (3)\n", stderr:"", exit_code:0}}')
SUMMARY='"updatedToolOutput":{"stdout":"✓ tests passed — 1 file, 3 tests"'

# run_path <PATH> <project> <payload> — the hook under a PATH of the test's choosing.
run_path() {
	HOOK_OUT=$(printf '%s' "$3" | PATH="$1" CLAUDE_PROJECT_DIR="$2" /bin/sh "$HOOK" 2>"$T/err")
	HOOK_RC=$?
	HOOK_ERR=$(cat "$T/err")
}
# bin_without <dir> <tool>… — a PATH folder linking every command the gate may start, but those named.
bin_without() {
	bw_dir=$1
	shift
	mkdir -p "$bw_dir"
	for bw_tool in cat sh jq node dirname grep; do
		case " $* " in *" $bw_tool "*) continue ;; esac
		ln -s "$(command -v "$bw_tool")" "$bw_dir/$bw_tool"
	done
}
# expect_acts <label> <project> — the worker's summary reaches stdout.
expect_acts() {
	run_hook "$HOOK" "$SUMMARY_PAYLOAD" "$2"
	check 0 "$HOOK_RC" "$1: exits 0"
	check_contains "$SUMMARY" "$HOOK_OUT" "$1: the summary is printed"
}
# expect_idle <label> <project, or empty for none>
expect_idle() {
	run_hook "$HOOK" "$SUMMARY_PAYLOAD" "$2"
	check 0 "$HOOK_RC" "$1: exits 0"
	check "" "$HOOK_ERR" "$1: stderr is empty"
	check "" "$HOOK_OUT" "$1: no summary is printed"
}

expect_idle "a project with neither config" "$NONE"
expect_acts "a project config" "$PROJ"
expect_acts "a personal config only" "$PERS"
expect_acts "a linked worktree whose main checkout holds the personal config" "$WT"
expect_idle "CLAUDE_PROJECT_DIR unset" ""

SW="$T/sw"
put_config "$SW/off" project '{"hooks":{"verify-summarize-gate":false}}'
put_config "$SW/str" project '{"hooks":{"verify-summarize-gate":"false"}}'
put_config "$SW/zero" project '{"hooks":{"verify-summarize-gate":0}}'
put_config "$SW/null" project '{"hooks":{"verify-summarize-gate":null}}'
put_config "$SW/other" project '{"hooks":{"turn-cap":false,"screenshot-cap":false}}'
put_config "$SW/arr" project '{"hooks":[false]}'
put_config "$SW/bad" project '{"hooks": {"verify-summarize-gate": false'
expect_idle "hooks.verify-summarize-gate false" "$SW/off"
expect_acts 'hooks.verify-summarize-gate "false"' "$SW/str"
expect_acts "hooks.verify-summarize-gate 0" "$SW/zero"
expect_acts "hooks.verify-summarize-gate null" "$SW/null"
expect_acts "other hooks set to false" "$SW/other"
expect_acts "a hooks that is not an object" "$SW/arr"
expect_acts "a config that is not JSON" "$SW/bad"

NONODE="$T/bin-nonode"
bin_without "$NONODE" node
run_path "$NONODE" "$PROJ" "$SUMMARY_PAYLOAD"
check 0 "$HOOK_RC" "no node on PATH: exits 0"
check "" "$HOOK_ERR" "no node on PATH: stderr is empty"
check "" "$HOOK_OUT" "no node on PATH: no summary is printed"
NOJQ="$T/bin-nojq"
bin_without "$NOJQ" jq
run_path "$NOJQ" "$PROJ" "$SUMMARY_PAYLOAD"
check 0 "$HOOK_RC" "no jq on PATH: exits 0"
check "" "$HOOK_ERR" "no jq on PATH: stderr is empty"
check "" "$HOOK_OUT" "no jq on PATH: no summary is printed"

# The real node from here on, behind the myrunner stub.
rm -f "$STUBDIR/node"
RUNNER_MARKER="$T/runner-ran"
export RUNNER_MARKER
put_config "$T/runner" project '{"runner":"myrunner"}'
put_config "$T/norunner" project '{"runner":"c2a-no-such-runner --flag"}'
run_path "$STUBDIR:$PATH" "$T/runner" "$SUMMARY_PAYLOAD"
check 0 "$HOOK_RC" "a runner on PATH: exits 0"
check_contains "$SUMMARY" "$HOOK_OUT" "a runner on PATH: the summary is printed"
check_contains "ran" "$(cat "$RUNNER_MARKER" 2>/dev/null)" "a runner on PATH: the runner was run"
run_path "$STUBDIR:$PATH" "$T/norunner" "$SUMMARY_PAYLOAD"
check 0 "$HOOK_RC" "a runner not installed: exits 0"
check "" "$HOOK_ERR" "a runner not installed: stderr is empty"
check "" "$HOOK_OUT" "a runner not installed: no summary is printed"

# The gate exits 0 whatever its runner returns.
for code in 2 1; do
	printf '%s\n' '#!/bin/sh' "exit $code" >"$STUBDIR/exit$code-runner"
	chmod +x "$STUBDIR/exit$code-runner"
	put_config "$T/exit$code" project "{\"runner\":\"exit$code-runner\"}"
	run_path "$STUBDIR:$PATH" "$T/exit$code" "$SUMMARY_PAYLOAD"
	check 0 "$HOOK_RC" "a runner that exits $code: the gate exits 0"
done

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
run_path "$LOGBIN" "$NONE" "$SUMMARY_PAYLOAD"
check 0 "$HOOK_RC" "no config, logging PATH: exits 0"
check "" "$(grep -xE 'jq|node' "$STUB_LOG")" "no config, logging PATH: neither jq nor node starts"
: >"$STUB_LOG"
# With CLAUDE_PROJECT_DIR unset, or empty, the wrapper stops before it starts sh for the lookup.
(unset CLAUDE_PROJECT_DIR; printf '%s' "$SUMMARY_PAYLOAD" | PATH="$LOGBIN" /bin/sh "$HOOK" >/dev/null 2>&1)
run_path "$LOGBIN" "" "$SUMMARY_PAYLOAD"
check "" "$(grep -x sh "$STUB_LOG")" "CLAUDE_PROJECT_DIR unset or empty, logging PATH: sh is not started"
: >"$STUB_LOG"
run_path "$LOGBIN" "$PROJ" "$SUMMARY_PAYLOAD"
check_contains "$SUMMARY" "$HOOK_OUT" "a config, logging PATH: the summary is printed"
check_contains "node" "$(cat "$STUB_LOG")" "a config, logging PATH: node is logged, so the stubs are in use"

# --- (h) --acts: the mod asks whether the hook acts; 0 acts, 1 stops, nothing printed -----------

GATE=$(cd .. && pwd)/verify-summarize-gate.sh
# acts <label> <expected exit> <cwd> [<CLAUDE_PROJECT_DIR>, absent for unset] — extra env comes from ACTS_ENV.
acts() {
	acts_label=$1 acts_want=$2 acts_cwd=$3
	if [ "$#" -ge 4 ]; then
		(cd "$acts_cwd" && env $ACTS_ENV CLAUDE_PROJECT_DIR="$4" sh "$GATE" --acts </dev/null >"$T/acts-out" 2>"$T/acts-err")
	else
		(cd "$acts_cwd" && env -u CLAUDE_PROJECT_DIR $ACTS_ENV sh "$GATE" --acts </dev/null >"$T/acts-out" 2>"$T/acts-err")
	fi
	acts_rc=$?
	check "$acts_want" "$acts_rc" "--acts, $acts_label: exits $acts_want"
	check "" "$(cat "$T/acts-out")$(cat "$T/acts-err")" "--acts, $acts_label: prints nothing"
}
ACTS_ENV=
acts "a project config" 0 "$NONE" "$PROJ"
acts "a personal config only" 0 "$NONE" "$PERS"
acts "a linked worktree whose main checkout holds the personal config" 0 "$NONE" "$WT"
acts "no config" 1 "$PROJ" "$NONE"
acts "hooks.verify-summarize-gate false" 1 "$PROJ" "$SW/off"
acts "CLAUDE_PROJECT_DIR unset, working directory with a config" 0 "$PROJ"
acts "CLAUDE_PROJECT_DIR empty, working directory with a config" 0 "$PROJ" ""
acts "CLAUDE_PROJECT_DIR unset, working directory with no config" 1 "$NONE"
ACTS_ENV=CORE_WORKFLOW_VERIFY_MOD=1
acts "CORE_WORKFLOW_VERIFY_MOD=1, a project config" 0 "$NONE" "$PROJ"
acts "CORE_WORKFLOW_VERIFY_MOD=1, no config" 1 "$PROJ" "$NONE"
acts "CORE_WORKFLOW_VERIFY_MOD=1, switched off" 1 "$PROJ" "$SW/off"
ACTS_ENV=

# A stdin still open: the writer checks, before it closes the pipe, whether the gate has finished.
rm -f "$T/acts-done" "$T/acts-order"
{ sleep 2; [ -f "$T/acts-done" ] && echo before-eof >"$T/acts-order"; } \
	| { CLAUDE_PROJECT_DIR="$PROJ" sh "$GATE" --acts >"$T/acts-out" 2>&1; echo "$?" >"$T/acts-done"; }
check 0 "$(cat "$T/acts-done")" "--acts, stdin left open: exits 0"
check before-eof "$(cat "$T/acts-order" 2>/dev/null)" "--acts, stdin left open: it finishes without reading stdin"
check "" "$(cat "$T/acts-out")" "--acts, stdin left open: prints nothing"

rm -rf "$T"
require_min_assertions 91
report_and_exit
