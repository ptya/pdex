#!/bin/sh
# tools/ci/run-suite.sh — the CI suite run that reruns, once and alone, each file that failed.
#
# What this file pins:
#   * A FILE THAT FAILS ONCE AND THEN PASSES leaves the run green and is named as rerun.
#   * A FILE THAT ALWAYS FAILS fails the run; a file that died before its count line is rerun.
#   * EACH FAILED FILE RUNS EXACTLY TWICE, and a passing file exactly once.
# Each case is a fixture folder with its own copy of run-all.sh, which runs the files beside it.
# It no-ops where the tool is absent, as in a consumer's copy of the plugin.
# Run directly: sh hooks/scripts/tests/run-suite.test.sh

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$TESTS_DIR/../../../../.." && pwd -P)
TOOL="$ROOT/tools/ci/run-suite.sh"

if [ ! -f "$TOOL" ]; then
	report_and_exit
	exit $?
fi

record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "${3:-}" ] && echo "  $3"
	fi
}

T=$(mktemp -d "${TMPDIR:-/tmp}/run-suite-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT HUP INT TERM

# fixture <case> — a tests folder for one case, holding a copy of run-all.sh.
fixture() {
	mkdir -p "$T/$1/tests" "$T/$1/runs" || exit 1
	cp "$TESTS_DIR/run-all.sh" "$T/$1/tests/run-all.sh" || exit 1
}

# stub <case> <name> <kind> — a test file that counts its runs in <case>/runs/<name>. flaky fails
# its first run only; dies exits 3 before its count line on its first run only.
stub() {
	runs="$T/$1/runs/$2"
	{
		echo '#!/bin/sh'
		echo "echo run >>'$runs'"
		echo "n=\$(wc -l <'$runs' | tr -d ' ')"
		case "$3" in
			pass)  echo "echo '$2: 1 passed, 0 failed'" ;;
			fail)  echo "echo '$2: 0 passed, 1 failed'; exit 1" ;;
			flaky) echo "[ \"\$n\" -gt 1 ] || { echo '$2: 0 passed, 1 failed'; exit 1; }"
			       echo "echo '$2: 1 passed, 0 failed'" ;;
			dies)  echo "[ \"\$n\" -gt 1 ] || { echo 'setting up'; exit 3; }"
			       echo "echo '$2: 1 passed, 0 failed'" ;;
		esac
	} >"$T/$1/tests/$2"
}

runs() { wc -l <"$T/$1/runs/$2" 2>/dev/null | tr -d ' '; }

# ── 1. The interface ────────────────────────────────────────────────────────────────────────────
sh -n "$TOOL" 2>/dev/null
record "the tool parses under sh -n" $?
sh "$TOOL" --help >/dev/null 2>&1
check 0 $? "--help exits 0"
sh "$TOOL" --bogus >/dev/null 2>&1
check 2 $? "an unknown argument is a usage error"
sh "$TOOL" --tests "$T/none" >/dev/null 2>&1
check 2 $? "a --tests folder without run-all.sh is refused"

# ── 2. Every file passes ────────────────────────────────────────────────────────────────────────
fixture green
stub green a.test.sh pass
stub green b.test.sh pass
out=$(sh "$TOOL" --tests "$T/green/tests" 2>&1)
check 0 $? "a green run exits 0"
check_contains "nothing rerun" "$out" "a green run says nothing was rerun"
check_absent "rerunning" "$out" "a green run reruns no file"
check "1 1" "$(runs green a.test.sh) $(runs green b.test.sh)" "each passing file runs once"

# ── 3. A file that fails once, then passes ──────────────────────────────────────────────────────
fixture flaky
stub flaky a.test.sh flaky
stub flaky b.test.sh pass
out=$(sh "$TOOL" --tests "$T/flaky/tests" 2>&1)
check 0 $? "a file that passes on its rerun leaves the run green: $out"
check_contains "rerun a.test.sh: passed" "$out" "the rerun file is named with its second result"
check_absent "rerunning b.test.sh" "$out" "the passing file beside it is not rerun"
check "2" "$(runs flaky a.test.sh)" "the failed file runs exactly twice"
check "1" "$(runs flaky b.test.sh)" "the passing file beside it runs once"

# ── 4. A file that always fails ─────────────────────────────────────────────────────────────────
fixture red
stub red a.test.sh fail
stub red b.test.sh pass
out=$(sh "$TOOL" --tests "$T/red/tests" 2>&1)
check 1 $? "a file that fails its rerun fails the run"
check_contains "rerun a.test.sh: failed (exit 1)" "$out" "the failed rerun is named with its exit"
check "2" "$(runs red a.test.sh)" "the always-failing file runs exactly twice"
check "1" "$(runs red b.test.sh)" "the passing file beside it runs once"

# ── 5. A file that dies before its count line, then passes ──────────────────────────────────────
fixture dies
stub dies a.test.sh dies
stub dies b.test.sh pass
out=$(sh "$TOOL" --tests "$T/dies/tests" 2>&1)
check 0 $? "a file that died before its count line and passes on its rerun leaves the run green: $out"
check_contains "rerun a.test.sh: passed" "$out" "the file that died is rerun"
check "2" "$(runs dies a.test.sh)" "the file that died runs exactly twice"

# ── 6. A failed run that names no file in the folder ────────────────────────────────────────────
fixture ghost
printf '%s\n' '#!/bin/sh' "echo 'elsewhere.test.sh: 0 passed, 1 failed'" 'exit 1' >"$T/ghost/tests/a.test.sh"
out=$(sh "$TOOL" --tests "$T/ghost/tests" 2>&1)
check 1 $? "a failed run is not green when the file it names cannot be rerun: $out"

require_min_assertions 21
report_and_exit
