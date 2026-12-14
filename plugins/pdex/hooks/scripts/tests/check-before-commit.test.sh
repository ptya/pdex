#!/bin/sh
# Regression tests for ../check-before-commit.sh — the commitGate modes and the
# command-detection boundary.
# Run directly: sh hooks/scripts/tests/check-before-commit.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../check-before-commit.sh"

# write_config <dir> <check-cmd> [mode]  — mode omitted means "no commitGate key"
write_config() {
	mkdir -p "$1/.claude"
	if [ -n "$3" ]; then
		jq -n --arg c "$2" --arg m "$3" '{runner:"", commitGate:$m, commands:{check:$c}}' \
			>"$1/.claude/workflow.config.json"
	else
		jq -n --arg c "$2" '{runner:"", commands:{check:$c}}' \
			>"$1/.claude/workflow.config.json"
	fi
}

COMMIT='git commit -m "a message"'
ASK='"permissionDecision":"ask"'

# --- no config / no check command: never gate --------------------------------

NO_CONFIG=$(mktemp -d)
assert_exit_with_project "no config at all — non-commit passes through" "$HOOK" "$NO_CONFIG" \
	"git status" 0
assert_exit_with_project "no config at all — even git commit passes through (init not run yet)" "$HOOK" "$NO_CONFIG" \
	"$COMMIT" 0

NULL_CHECK=$(mktemp -d)
mkdir -p "$NULL_CHECK/.claude"
jq -n '{runner:"", commands:{}}' >"$NULL_CHECK/.claude/workflow.config.json"
assert_exit_with_project "config with no check command set — commit passes through" "$HOOK" "$NULL_CHECK" \
	"$COMMIT" 0

# --- off is the default ------------------------------------------------------
#
# The executor skills (lead/debug) run commands.check as their
# definition of done, so the gate re-verifying it by default was pure repetition.

DEFAULT=$(mktemp -d)
write_config "$DEFAULT" "exit 1" # no commitGate key at all
assert_exit_with_project "commitGate absent defaults to off — a failing check does not block" "$HOOK" "$DEFAULT" \
	"$COMMIT" 0
assert_stdout_with_project "default off is silent — no ask payload" "$HOOK" "$DEFAULT" \
	"$COMMIT" ""

OFF=$(mktemp -d)
write_config "$OFF" "exit 1" "off"
assert_exit_with_project "off — commit allowed even with a failing check" "$HOOK" "$OFF" \
	"$COMMIT" 0

# --- block -------------------------------------------------------------------

BLOCK_OK=$(mktemp -d)
write_config "$BLOCK_OK" "true" "block"
assert_exit_with_project "block — commit allowed when the check succeeds" "$HOOK" "$BLOCK_OK" \
	"$COMMIT" 0

BLOCK_FAIL=$(mktemp -d)
write_config "$BLOCK_FAIL" "echo DIAG-ON-STDOUT; false" "block"
assert_exit_with_project "block — commit blocked when the check fails" "$HOOK" "$BLOCK_FAIL" \
	"$COMMIT" 2

# The whole point of capturing 2>&1: only stderr reaches the model on exit 2,
# and linters/compilers write diagnostics to stdout. Without the capture the
# model sees "it failed" and re-runs the check by hand — two full runs per
# failure.
stderr_only=$(printf '%s' "$COMMIT" | jq -Rs '{tool_input:{command:.}}' |
	CLAUDE_PROJECT_DIR="$BLOCK_FAIL" sh "$HOOK" 2>&1 >/dev/null)
case "$stderr_only" in
	*DIAG-ON-STDOUT*)
		pass=$((pass + 1))
		;;
	*)
		fail=$((fail + 1))
		echo "FAIL: block — the check's stdout diagnostics must be relayed to stderr for the model"
		echo "  stderr was: $stderr_only"
		;;
esac

# A failing check with no output must not promise a tail that isn't there.
BLOCK_SILENT=$(mktemp -d)
write_config "$BLOCK_SILENT" "exit 3" "block"
silent_stderr=$(printf '%s' "$COMMIT" | jq -Rs '{tool_input:{command:.}}' |
	CLAUDE_PROJECT_DIR="$BLOCK_SILENT" sh "$HOOK" 2>&1 >/dev/null)
case "$silent_stderr" in
	*"Above is the tail"*)
		fail=$((fail + 1))
		echo "FAIL: block — a silent failing check must not point at a nonexistent tail"
		echo "  stderr was: $silent_stderr"
		;;
	*"no output"*)
		pass=$((pass + 1))
		;;
	*)
		fail=$((fail + 1))
		echo "FAIL: block — expected a 'no output' message, got: $silent_stderr"
		;;
esac

# --- a malformed mode must fail loudly, not pick one silently ----------------

BADMODE=$(mktemp -d)
write_config "$BADMODE" "true" "blocked"
assert_stdout_with_project "a typo'd commitGate asks instead of silently picking a mode" "$HOOK" "$BADMODE" \
	"$COMMIT" "$ASK"
assert_stdout_with_project "…and names the offending value" "$HOOK" "$BADMODE" \
	"$COMMIT" "blocked"
assert_exit_with_project "asking is exit 0, never a block" "$HOOK" "$BADMODE" \
	"$COMMIT" 0

# The documented exception: with no check command, no mode does anything, so a
# typo'd gate stays silent rather than prompting about a field with no effect.
BADMODE_NULL=$(mktemp -d)
mkdir -p "$BADMODE_NULL/.claude"
jq -n '{runner:"", commitGate:"blocked", commands:{}}' >"$BADMODE_NULL/.claude/workflow.config.json"
assert_stdout_with_project "typo'd gate + null check — silent, nothing to gate" "$HOOK" "$BADMODE_NULL" \
	"$COMMIT" ""

# --- command detection: the check must not run for non-commits ---------------
#
# Asserted by side effect, not just exit code — a false positive here used to
# run the full check command (minutes) before refusing a read-only search.

FP=$(mktemp -d)
SENTINEL="$FP/check-ran"
write_config "$FP" "touch '$SENTINEL'" "block"

assert_no_sentinel() {
	if [ -f "$SENTINEL" ]; then
		fail=$((fail + 1))
		echo "FAIL: $1 — the check command ran for a command that is not a commit"
		rm -f "$SENTINEL"
	else
		pass=$((pass + 1))
	fi
}

for probe in \
	'rg "git commit" docs/' \
	'git log --grep="git commit" -5' \
	'echo remember to git commit later' \
	'grep -rn "git commit" .' \
	'git config --get alias.commit' \
	'git commit --help' \
	'git commit -h' \
	'git help commit' \
	'git log --grep commit -5' \
	'git branch --contains commit' \
	'git show HEAD --stat # commit' \
	'git rev-list --all --grep commit' \
	'git diff HEAD --stat commit'; do
	assert_exit_with_project "not a commit: $probe" "$HOOK" "$FP" "$probe" 0
	assert_no_sentinel "$probe"
done

# ...and real invocations must still be caught. The `-c key="value"` entries at
# the end are the ones that used to slip through: quoting the value splits git's
# single argument into two tokens, `-c` consumes only the first, and the
# placeholder standing in for the quoted half landed in subcommand position — so
# `git -c core.hooksPath="/dev/null" commit`, the exact bypass this gate exists
# to stop, committed ungated.
rm -f "$SENTINEL"
for real in \
	'git commit -m "x"' \
	'git -C . commit -m "x"' \
	'git add -A && git commit -m "mentions git commit in the body"' \
	'/usr/bin/git commit --amend --no-edit' \
	'git -c user.name=x -c user.email=y commit -m "x"' \
	'git --git-dir /tmp/r/.git commit -m "x"' \
	'git --git-dir=/tmp/r/.git commit -m "x"' \
	'git --no-pager commit -m "x"' \
	'GIT_AUTHOR_NAME=x git commit -m "y"' \
	'(git commit -m x)' \
	'(git commit)' \
	'{ git commit -m x; }' \
	'if true; then git commit -m x; fi' \
	'git -C "/path with space" commit -m x' \
	'git -C "$(pwd)" commit -m x' \
	'git --git-dir "/p q" commit -m x' \
	'git --work-tree "/w t" --git-dir "/g d" commit -m x' \
	'git -c core.hooksPath="/dev/null" commit -m x' \
	"git -c core.hooksPath='/dev/null' commit -m x" \
	'git -c user.name="A B" commit -m x' \
	'git --exec-path="/usr/lib/git-core" commit -m x'; do
	printf '%s' "$real" | jq -Rs '{tool_input:{command:.}}' |
		CLAUDE_PROJECT_DIR="$FP" sh "$HOOK" >/dev/null 2>&1
	if [ -f "$SENTINEL" ]; then
		pass=$((pass + 1))
		rm -f "$SENTINEL"
	else
		fail=$((fail + 1))
		echo "FAIL: real commit not detected: $real"
	fi
done

# The heredoc form commits commonly use.
rm -f "$SENTINEL"
heredoc='git commit -m "$(cat <<'"'"'EOF'"'"'
subject line

body that talks about how to git commit things
EOF
)"'
printf '%s' "$heredoc" | jq -Rs '{tool_input:{command:.}}' |
	CLAUDE_PROJECT_DIR="$FP" sh "$HOOK" >/dev/null 2>&1
if [ -f "$SENTINEL" ]; then
	pass=$((pass + 1))
	rm -f "$SENTINEL"
else
	fail=$((fail + 1))
	echo "FAIL: heredoc commit form not detected"
fi

# --- heredoc BODIES are data being written, not commands ----------------------
#
# A doc or script whose body shows a `git commit` example is not a commit. Under
# `block` this ran the whole check command and could then refuse the write.

assert_detected() {
	rm -f "$SENTINEL"
	printf '%s' "$2" | jq -Rs '{tool_input:{command:.}}' |
		CLAUDE_PROJECT_DIR="$FP" sh "$HOOK" >/dev/null 2>&1
	if [ -f "$SENTINEL" ]; then
		pass=$((pass + 1))
		rm -f "$SENTINEL"
	else
		fail=$((fail + 1))
		echo "FAIL: $1 — real commit not detected"
	fi
}

doc_heredoc='cat > notes.md <<EOF
git commit -m x is how you commit
EOF'
assert_exit_with_project "not a commit: a heredoc body documenting git commit" "$HOOK" "$FP" \
	"$doc_heredoc" 0
assert_no_sentinel "heredoc body documenting git commit"

script_heredoc="cat > release.sh <<'SH'
git commit -m \"release\"
SH"
assert_exit_with_project "not a commit: a heredoc body writing a script that commits" "$HOOK" "$FP" \
	"$script_heredoc" 0
assert_no_sentinel "heredoc body writing a committing script"

# The other direction: stripping the body must not swallow what follows it.
assert_detected "a real commit on the line after a heredoc block" 'cat > f.txt <<EOF
data
EOF
git commit -m x'

# A `<<WORD` inside a quoted string is prose, not an opener. Reading it as one
# sets a delimiter that never arrives, and every later line — including the real
# commit — disappears with the body.
assert_detected "a quoted <<WORD in prose must not hide the commit below it" 'echo "docs mention <<EOF here"
git commit -m x'

# `<<<` is a herestring, not a heredoc: `<<` + `<x` would set a delimiter of `x`.
assert_detected "a herestring on the commit line" 'git commit -F - <<<message'

# --- misc ---------------------------------------------------------------------

assert_exit_with_project "empty command" "$HOOK" "$BLOCK_OK" "" 0

# Fast passthrough — a non-commit command must not spend time on config or the
# check command.
start=$(date +%s)
printf '%s' '{"tool_input":{"command":"git status"}}' | CLAUDE_PROJECT_DIR="$BLOCK_OK" sh "$HOOK" >/dev/null 2>&1
elapsed=$(($(date +%s) - start))
if [ "$elapsed" -gt 2 ]; then
	fail=$((fail + 1))
	echo "FAIL: non-commit passthrough took ${elapsed}s (expected < 2s) — did commit detection stop short-circuiting?"
else
	pass=$((pass + 1))
fi

rm -rf "$NO_CONFIG" "$NULL_CHECK" "$DEFAULT" "$OFF" "$BLOCK_OK" "$BLOCK_FAIL" "$BLOCK_SILENT" \
	"$BADMODE" "$BADMODE_NULL" "$FP"

# ─── the hook acts only in a project with a config, found through the lookup ───
T=$(mktemp -d "${TMPDIR:-/tmp}/check-before-commit-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset PDEX_SCOPE_FILES
HOOK_ABS="$(cd .. && pwd -P)/check-before-commit.sh"
GATED="$T/gate-ran"
COMMIT_JSON=$(printf '%s' "$COMMIT" | jq -Rs '{tool_input: {command: .}}')
NL='
'

# put_config <root> <project|personal> <runner> [hooks object] — a block gate whose check touches $GATED.
put_config() {
	mkdir -p "$1/.claude"
	pc_json=$(jq -n --arg r "$3" --arg c "touch '$GATED'" --argjson h "${4:-null}" \
		'{runner: $r, commitGate: "block", commands: {check: $c}} + (if $h == null then {} else {hooks: $h} end)')
	case "$2" in
		project) printf '%s\n' "$pc_json" >"$1/.claude/workflow.config.json" ;;
		personal) printf '%s\n' "$pc_json" >"$1/.claude/workflow.config.local.json" ;;
	esac
}
# run_gate <project> [PATH] — sets G_OUT, G_ERR, G_RC; clears the sentinel and the runner's log first.
run_gate() {
	rm -f "$GATED"
	: >"$RUN_LOG"
	G_OUT=$(printf '%s' "$COMMIT_JSON" | PATH="${2:-$PATH}" CLAUDE_PROJECT_DIR="$1" /bin/sh "$HOOK_ABS" 2>"$T/err")
	G_RC=$?
	G_ERR=$(cat "$T/err")
}
expect_gates() {
	run_gate "$2" "${3:-}"
	check 0 "$G_RC" "$1: the commit is allowed"
	check "" "$G_ERR" "$1: stderr is empty"
	if [ -f "$GATED" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: $1: the check ran"; fi
}
expect_idle() {
	run_gate "$2" "${3:-}"
	check 0 "$G_RC" "$1: exits 0"
	check "" "$G_OUT" "$1: stdout is empty"
	check "" "$G_ERR" "$1: stderr is empty"
	check_no_side_effect "$GATED" "$1: the check did not run"
}
RUN_LOG="$T/run.log"

mkdir -p "$T/none"
put_config "$T/proj" project ''
put_config "$T/pers" personal ''
MAIN="$T/main"
mkdir -p "$MAIN"
git -C "$MAIN" init -q
git -C "$MAIN" -c user.name=t -c user.email=t@localhost commit -q --allow-empty -m init
git -C "$MAIN" worktree add -q -b wt "$T/wt" 2>/dev/null
put_config "$MAIN" personal ''
put_config "$T/sw-off" project '' '{"check-before-commit":false}'
put_config "$T/sw-str" project '' '{"check-before-commit":"false"}'
put_config "$T/sw-other" project '' '{"enforce-package-manager":false,"lint-format-file":false}'
put_config "$T/sp ace" project ''

expect_idle "a project with neither config" "$T/none"
expect_gates "a project config" "$T/proj"
expect_gates "a personal config only" "$T/pers"
expect_gates "a linked worktree whose main checkout holds the personal config" "$T/wt"
expect_idle "hooks.check-before-commit false" "$T/sw-off"
expect_gates 'hooks.check-before-commit "false"' "$T/sw-str"
expect_gates "other hooks set to false" "$T/sw-other"
expect_gates "a project path holding a space" "$T/sp ace"

# A typo'd gate names the file the lookup found.
mkdir -p "$T/badpers/.claude"
jq -n '{commitGate: "blocked", commands: {check: "true"}}' >"$T/badpers/.claude/workflow.config.local.json"
run_gate "$T/badpers"
check_contains "$T/badpers/.claude/workflow.config.local.json" "$G_OUT" "a typo'd gate in a personal config: the ask names that file"

# Every command a logging stub that execs the real one.
LOGBIN="$T/logbin"
STUB_LOG="$T/stub.log"
mkdir -p "$LOGBIN"
for tool in cat sh jq awk grep sed tr git env dirname basename head cut wc readlink mkdir ls uname pwd tail touch; do
	real=$(command -v "$tool") || continue
	case $real in /*) ;; *) continue ;; esac
	printf '%s\n' '#!/bin/sh' "printf '%s\\n' '$tool' >>'$STUB_LOG'" "exec '$real' \"\$@\"" >"$LOGBIN/$tool"
	chmod +x "$LOGBIN/$tool"
done
: >"$STUB_LOG"
expect_idle "no config, logging PATH" "$T/none" "$LOGBIN"
check "cat${NL}sh" "$(cat "$STUB_LOG")" "no config, logging PATH: only cat and the lookup's sh start"
: >"$STUB_LOG"
expect_gates "a config, logging PATH" "$T/proj" "$LOGBIN"
check_contains "awk" "$(cat "$STUB_LOG")" "a config, logging PATH: awk is logged, so the stubs are in use"

# A payload with no commit in it ends the hook after the one read of stdin.
: >"$STUB_LOG"
printf '%s' '{"tool_input":{"command":"git status"}}' | PATH="$LOGBIN" CLAUDE_PROJECT_DIR="$T/proj" /bin/sh "$HOOK_ABS" >/dev/null 2>&1
check "cat" "$(cat "$STUB_LOG")" "git status, a config, logging PATH: no command starts but cat"
# The word at the very end of the payload's command is still a commit.
rm -f "$GATED"
printf '%s' '{"tool_input":{"command":"git commit"}}' | CLAUDE_PROJECT_DIR="$T/proj" /bin/sh "$HOOK_ABS" >/dev/null 2>&1
if [ -f "$GATED" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: a command ending in commit: the check did not run"; fi

# ─── the runner ───
# A runner stub logs each argument on its own line, then execs from the word sh on.
STUBDIR="$T/stubs"
mkdir -p "$STUBDIR"
printf '%s\n' '#!/bin/sh' "for a in \"\$@\"; do printf '%s\\n' \"\$a\"; done >>'$RUN_LOG'" \
	'while [ "$#" -gt 0 ] && [ "$1" != sh ]; do shift; done' 'exec "$@"' >"$STUBDIR/myrunner"
chmod +x "$STUBDIR/myrunner"
put_config "$T/rn-plain" project 'myrunner --flag'
put_config "$T/rn-missing" project 'c2b-no-such-runner --flag'
put_config "$T/rn-glob" project 'myrunner *'
expect_gates 'runner "myrunner --flag"' "$T/rn-plain" "$STUBDIR:$PATH"
check "--flag${NL}sh${NL}-c${NL}touch '$GATED'" "$(cat "$RUN_LOG")" 'runner "myrunner --flag": the runner gets its flag, then sh -c and the check'
put_config "$T/rn-exit" project 'exit'
expect_blocked() {
	run_gate "$2" "$STUBDIR:$PATH"
	check 2 "$G_RC" "$1: the commit is blocked"
	check "" "$G_OUT" "$1: stdout is empty"
	check_contains "starts with '$3', which is no program on PATH" "$G_ERR" "$1: the message names the word"
	check_contains "could not run" "$G_ERR" "$1: the message says the check could not run"
	check_no_side_effect "$GATED" "$1: the check did not run"
}
expect_blocked "a runner not installed" "$T/rn-missing" c2b-no-such-runner
expect_blocked "a runner of exit, a shell builtin" "$T/rn-exit" exit
put_config "$T/rn-assign" project 'NODE_ENV=test'
run_gate "$T/rn-assign" "$STUBDIR:$PATH"
check 2 "$G_RC" "a runner of NODE_ENV=test: the commit is blocked"
check_contains '`runner`' "$G_ERR" "a runner of NODE_ENV=test: the message names runner"
check_contains '`env`' "$G_ERR" "a runner of NODE_ENV=test: the message names env"
mkdir -p "$T/globcwd"
: >"$T/globcwd/a-file"
: >"$T/globcwd/b-file"
cd "$T/globcwd" || exit 1
expect_gates 'runner "myrunner *"' "$T/rn-glob" "$STUBDIR:$PATH"
cd "$OLDPWD" || exit 1
check "*" "$(sed -n 1p "$RUN_LOG")" 'runner "myrunner *": the runner gets a literal *'

# ─── the check runs from the project root, whatever folder the hook starts in ───
CWD_OUT="$T/check-cwd"
mkdir -p "$T/cwdproj/.claude" "$T/cwdproj/packages/web"
jq -n --arg c "pwd > '$CWD_OUT'" '{runner: "", commitGate: "block", commands: {check: $c}}' \
	>"$T/cwdproj/.claude/workflow.config.json"
cd "$T/cwdproj/packages/web" || exit 1
run_gate "$T/cwdproj"
cd "$OLDPWD" || exit 1
check 0 "$G_RC" "started from a sub-folder: the commit is allowed"
check "$T/cwdproj" "$(cat "$CWD_OUT" 2>/dev/null)" "started from a sub-folder: the check ran in the project root"

# A project root that cannot be entered blocks: an sh stub moves the worktree away after the lookup.
git -C "$MAIN" worktree add -q -b wt2 "$T/wt2" 2>/dev/null
REAL_SH=$(command -v sh)
mkdir -p "$T/shstub"
printf '%s\n' '#!/bin/sh' "'$REAL_SH' \"\$@\"" 'rc=$?' \
	"case \"\$*\" in *resolve-config.sh*) mv '$T/wt2' '$T/wt2-gone' ;; esac" 'exit $rc' >"$T/shstub/sh"
chmod +x "$T/shstub/sh"
run_gate "$T/wt2" "$T/shstub:$PATH"
check 2 "$G_RC" "a project root that cannot be entered: the commit is blocked"
check_contains "'$T/wt2'" "$G_ERR" "a project root that cannot be entered: the message names the folder"
check_no_side_effect "$GATED" "a project root that cannot be entered: the check did not run"

rm -rf "$T"
require_min_assertions 135
report_and_exit
