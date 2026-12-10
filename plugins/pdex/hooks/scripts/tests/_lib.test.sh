#!/bin/sh
# Regression tests for ./_lib.sh, the helpers every test file here sources.
# Run directly: sh hooks/scripts/tests/_lib.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

T=$(mktemp -d "${TMPDIR:-/tmp}/lib-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT HUP INT TERM
mkdir "$T/tmp" "$T/project"

# A stub hook that lists the folder TMPDIR names: a helper's output file shows while the hook runs.
printf '%s\n' '#!/bin/sh' 'cat >/dev/null' 'ls "$TMPDIR"' >"$T/list-tmpdir.sh"

# listed_by <helper> <args...> — in a subshell, so its counts stay out of this file's: prints what
# the stub hook listed under the private TMPDIR, then what that folder holds once the helper returns.
listed_by() {
	(
		TMPDIR="$T/tmp"
		export TMPDIR
		"$@" >/dev/null
		printf '%s\n' "$output"
		ls "$TMPDIR"
	)
}

# counts_of <helper> <args...> — runs one assertion helper in a subshell; prints "<pass> <fail>".
counts_of() {
	(
		pass=0 fail=0
		"$@" >/dev/null
		echo "$pass $fail"
	)
}

# --- The output file of the exit-code helpers lives under TMPDIR, the test's private folder ---
check "hook-test-out.$$" "$(listed_by assert_exit "stub" "$T/list-tmpdir.sh" "ls" 0)" \
	"assert_exit writes its output file under TMPDIR and removes it"
check "hook-test-out.$$" "$(listed_by assert_exit_with_project "stub" "$T/list-tmpdir.sh" "$T/project" "ls" 0)" \
	"assert_exit_with_project writes its output file under TMPDIR and removes it"
check "hook-test-out.$$" "$(listed_by assert_hook_json "stub" "$T/list-tmpdir.sh" '{}' 0)" \
	"assert_hook_json writes its output file under TMPDIR and removes it"

# --- check_no_side_effect: any entry at the sentinel path is a side effect ---
ln -s "$T/missing" "$T/dangling"
touch "$T/file"
check "0 1" "$(counts_of check_no_side_effect "$T/dangling" "x")" \
	"check_no_side_effect fails on a symbolic link to a missing path"
check "0 1" "$(counts_of check_no_side_effect "$T/file" "x")" \
	"check_no_side_effect fails on a file"
check "1 0" "$(counts_of check_no_side_effect "$T/missing" "x")" \
	"check_no_side_effect passes on a missing path"

require_min_assertions 6
report_and_exit
