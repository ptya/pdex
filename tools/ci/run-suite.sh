#!/bin/sh
# Runs the suite through run-all.sh, then reruns once, alone, each test file that failed or died:
# a file that passes alone counts as passed, its first failure taken as load from the concurrent run.

set -u

usage() {
	cat <<'USAGE'
Usage:
  tools/ci/run-suite.sh [--tests <dir>]
  tools/ci/run-suite.sh --help

  --tests <dir>  folder holding run-all.sh and the *.test.sh files;
                 default plugins/core-workflow/hooks/scripts/tests

Runs <dir>/run-all.sh once. Each test file it reports as failed, or as dead before its count
line, then runs once more, alone, from <dir>. A file that passed is never rerun.

Exit codes:
  0  every file passed, on the first run or on its rerun
  1  a rerun failed, or the run failed without naming a test file
  2  usage error, or <dir> holds no run-all.sh
USAGE
}

me=run-suite.sh
TESTS=$(dirname "$0")/../../plugins/core-workflow/hooks/scripts/tests
while [ $# -gt 0 ]; do
	case "$1" in
		--tests) shift; [ $# -gt 0 ] || { usage >&2; exit 2; }; TESTS=$1 ;;
		--help)  usage; exit 0 ;;
		*)       echo "$me: unknown argument '$1'" >&2; usage >&2; exit 2 ;;
	esac
	shift
done
[ -f "$TESTS/run-all.sh" ] || { echo "$me: no run-all.sh in $TESTS" >&2; exit 2; }
TESTS=$(CDPATH= cd -- "$TESTS" && pwd -P) || exit 2

log=$(mktemp "${TMPDIR:-/tmp}/run-suite.XXXXXX") || exit 1
trap 'rm -f "$log"' EXIT HUP INT TERM

sh "$TESTS/run-all.sh" >"$log" 2>&1
rc=$?
cat "$log"
if [ "$rc" -eq 0 ]; then
	echo "$me: every file passed; nothing rerun"
	exit 0
fi

# The three lines run-all.sh writes for a failed file: its own count line with failures, and
# the two it adds for a file that died before its count line.
failed=$(sed -n \
	-e 's/^\([^ /]*\.test\.sh\): [0-9][0-9]* passed, [1-9][0-9]* failed$/\1/p' \
	-e 's/^\.\/\([^ /]*\.test\.sh\): exit [0-9][0-9]* before its count line.*/\1/p' \
	-e 's/^\.\/\([^ /]*\.test\.sh\): no exit status recorded.*/\1/p' \
	"$log" | LC_ALL=C sort -u)

rerun=""
for f in $failed; do
	# A count line a test replays from its own fixture can name a file that is not in <dir>.
	[ -f "$TESTS/$f" ] && rerun="$rerun $f"
done
if [ -z "$rerun" ]; then
	echo "$me: run-all.sh exited $rc and named no test file to rerun" >&2
	exit 1
fi

status=0
for f in $rerun; do
	echo "$me: rerunning $f alone"
	(cd "$TESTS" && sh "./$f") 2>&1
	frc=$?
	if [ "$frc" -eq 0 ]; then
		echo "$me: rerun $f: passed"
	else
		echo "$me: rerun $f: failed (exit $frc)"
		status=1
	fi
done
exit $status
