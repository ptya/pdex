#!/bin/sh
# Shared assertion helper for hooks/scripts/tests/*.test.sh files.
# Not a standalone test — sourced by each *.test.sh via `. "$(dirname "$0")/_lib.sh"`.

pass=0
fail=0

# assert_exit <description> <hook-script-path> <shell-command-string> <expected-exit-code>
assert_exit() {
	description="$1"
	hook="$2"
	command_input="$3"
	expected_exit="$4"

	json="$(printf '%s' "$command_input" | jq -Rs '{tool_input: {command: .}}')"
	actual_exit=$(printf '%s' "$json" | sh "$hook" >"${TMPDIR:-/tmp}/hook-test-out.$$" 2>&1; echo $?)
	output=$(cat "${TMPDIR:-/tmp}/hook-test-out.$$")
	rm -f "${TMPDIR:-/tmp}/hook-test-out.$$"

	if [ "$actual_exit" = "$expected_exit" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $description"
		echo "  command:  $command_input"
		echo "  expected exit $expected_exit, got $actual_exit"
		[ -n "$output" ] && echo "  output:   $output"
	fi
}

# assert_exit_with_project <description> <hook-script-path> <project-dir> <shell-command-string> <expected-exit-code>
# Like assert_exit, but also sets CLAUDE_PROJECT_DIR — for hooks that read
# $CLAUDE_PROJECT_DIR/.claude/workflow.config.json.
assert_exit_with_project() {
	description="$1"
	hook="$2"
	project_dir="$3"
	command_input="$4"
	expected_exit="$5"

	json="$(printf '%s' "$command_input" | jq -Rs '{tool_input: {command: .}}')"
	actual_exit=$(printf '%s' "$json" | CLAUDE_PROJECT_DIR="$project_dir" sh "$hook" >"${TMPDIR:-/tmp}/hook-test-out.$$" 2>&1; echo $?)
	output=$(cat "${TMPDIR:-/tmp}/hook-test-out.$$")
	rm -f "${TMPDIR:-/tmp}/hook-test-out.$$"

	if [ "$actual_exit" = "$expected_exit" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $description"
		echo "  command:  $command_input"
		echo "  expected exit $expected_exit, got $actual_exit"
		[ -n "$output" ] && echo "  output:   $output"
	fi
}

# assert_hook_json <description> <hook-script-path> <input-json> <expected-exit-code>
# Feeds arbitrary hook-input JSON on stdin — for hooks that branch on
# .tool_name and read tool-specific inputs (file_path, path, …), not just
# .tool_input.command.
assert_hook_json() {
	description="$1"
	hook="$2"
	input_json="$3"
	expected_exit="$4"

	actual_exit=$(printf '%s' "$input_json" | sh "$hook" >"${TMPDIR:-/tmp}/hook-test-out.$$" 2>&1; echo $?)
	output=$(cat "${TMPDIR:-/tmp}/hook-test-out.$$")
	rm -f "${TMPDIR:-/tmp}/hook-test-out.$$"

	if [ "$actual_exit" = "$expected_exit" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $description"
		echo "  input:    $input_json"
		echo "  expected exit $expected_exit, got $actual_exit"
		[ -n "$output" ] && echo "  output:   $output"
	fi
}

# assert_stdout_with_project <description> <hook-script-path> <project-dir> <shell-command-string> <expected-stdout-substring>
# For hooks whose decision is carried by a JSON payload on stdout rather than by
# the exit code (a PreToolUse "ask" and a plain allow are both exit 0). Pass an
# empty expected substring to assert stdout is empty.
assert_stdout_with_project() {
	description="$1"
	hook="$2"
	project_dir="$3"
	command_input="$4"
	expected_substring="$5"

	json="$(printf '%s' "$command_input" | jq -Rs '{tool_input: {command: .}}')"
	actual_stdout=$(printf '%s' "$json" | CLAUDE_PROJECT_DIR="$project_dir" sh "$hook" 2>/dev/null)

	ok=0
	if [ -z "$expected_substring" ]; then
		[ -z "$actual_stdout" ] && ok=1
	else
		case "$actual_stdout" in
			*"$expected_substring"*) ok=1 ;;
		esac
	fi

	if [ "$ok" = "1" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $description"
		echo "  command:  $command_input"
		echo "  expected stdout to contain: ${expected_substring:-<empty>}"
		echo "  actual stdout:              ${actual_stdout:-<empty>}"
	fi
}

# --- Channel-separating helpers, for hooks whose contract is a stdout JSON envelope ---
# The stderr capture file is created here, in the sourcing shell: a path assigned inside a
# function reached via $(…) dies with that subshell, leaving a file nothing removes.
LIB_ERR_FILE="${TMPDIR:-/tmp}/hook-test-stderr.$$"
: > "$LIB_ERR_FILE"

# run_hook <hook-script-path> <stdin-string> [project-dir]
# Runs the hook as `sh <path>` (never by the execute bit — a 644 hook would pass its tests
# while dying on every real tool call; hooks-wiring.test.sh asserts the mode separately).
# Sets HOOK_OUT (stdout), HOOK_ERR (stderr) and HOOK_RC. With no third argument,
# CLAUDE_PROJECT_DIR is removed from the environment for the run.
run_hook() {
	if [ -n "${3:-}" ]; then
		HOOK_OUT=$(printf '%s' "$2" | CLAUDE_PROJECT_DIR="$3" sh "$1" 2>"$LIB_ERR_FILE")
	else
		HOOK_OUT=$(printf '%s' "$2" | env -u CLAUDE_PROJECT_DIR sh "$1" 2>"$LIB_ERR_FILE")
	fi
	HOOK_RC=$?
	HOOK_ERR=$(cat "$LIB_ERR_FILE" 2>/dev/null)
}

# check <expected> <actual> <label> — exact string equality.
check() {
	if [ "$1" = "$2" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $3"
		echo "  expected: ${1:-<empty>}"
		echo "  actual:   ${2:-<empty>}"
	fi
}

# check_contains <needle> <haystack> <label>
check_contains() {
	case "$2" in
		*"$1"*) pass=$((pass + 1)) ;;
		*)
			fail=$((fail + 1))
			echo "FAIL: $3"
			echo "  missing: $1"
			echo "  in:      ${2:-<empty>}"
			;;
	esac
}

# check_absent <needle> <haystack> <label> — passes vacuously on empty output, so always
# pair it with a check_contains on the same text.
check_absent() {
	case "$2" in
		*"$1"*)
			fail=$((fail + 1))
			echo "FAIL: $3"
			echo "  unexpected: $1"
			;;
		*) pass=$((pass + 1)) ;;
	esac
}

# check_no_side_effect <sentinel-path> <label> — for injection cases: a hook that ran the
# injected command and then exited 0 passes an exit-code-only assertion.
check_no_side_effect() {
	if [ ! -e "$1" ] && [ ! -L "$1" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $2"
		echo "  side effect exists: $1"
	fi
}

# require_min_assertions <floor> — call just before report_and_exit. An assertion that
# stops running is invisible: the file still prints "all N passed" with a smaller N.
require_min_assertions() {
	ran=$((pass + fail))
	if [ "$ran" -lt "$1" ]; then
		fail=$((fail + 1))
		echo "FAIL: only $ran assertions ran; floor is $1 — did a case stop running?"
	fi
}

# report_and_exit — call at the end of each *.test.sh
report_and_exit() {
	rm -f "$LIB_ERR_FILE"
	echo "$(basename "$0"): $pass passed, $fail failed"
	[ "$fail" -eq 0 ]
}
