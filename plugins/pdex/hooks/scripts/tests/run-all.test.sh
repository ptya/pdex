#!/bin/sh
# Regression tests for ./run-all.sh, run as a copy in a scratch folder that holds stub test files.
# Run directly: sh hooks/scripts/tests/run-all.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

T=$(mktemp -d "${TMPDIR:-/tmp}/run-all-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT HUP INT TERM
cp run-all.sh "$T/run-all.sh" || exit 1

printf '%s\n' '#!/bin/sh' 'echo "dies.test.sh: setting up"' 'exit 3' >"$T/dies.test.sh"
printf '%s\n' '#!/bin/sh' 'echo "fails.test.sh: 1 passed, 1 failed"' 'exit 1' >"$T/fails.test.sh"
printf '%s\n' '#!/bin/sh' 'echo "passes.test.sh: 2 passed, 0 failed"' >"$T/passes.test.sh"
# Prints "sigpipe: ignored" when a writer whose reader exits early reports the closed pipe.
cat >"$T/sigpipe.test.sh" <<'STUB'
#!/bin/sh
f=$(mktemp "${TMPDIR:-/tmp}/run-all-sigpipe.XXXXXX") || exit 1
awk 'BEGIN { for (i = 0; i < 200000; i++) print i }' >"$f"
{ sed p "$f" 2>"$f.err"; } | head -n 1 >/dev/null
if [ -s "$f.err" ]; then echo "sigpipe: ignored"; else echo "sigpipe: default"; fi
rm -f "$f" "$f.err"
echo "sigpipe.test.sh: 1 passed, 0 failed"
STUB

# Both modes replay each file's output and must agree about what they add to it.
for serial in 0 1; do
	out=$(RUN_ALL_SERIAL=$serial sh "$T/run-all.sh" 2>&1)
	rc=$?
	check 1 "$rc" "serial=$serial: a failing file fails the run"
	check_contains "./dies.test.sh: exit 3" "$out" \
		"serial=$serial: a file that exits non-zero before its count line is named with its status"
	check_contains "fails.test.sh: 1 passed, 1 failed" "$out" "serial=$serial: a file's own output is replayed"
	check_absent "./fails.test.sh" "$out" "serial=$serial: a file that printed its count line gets no added line"
	check_absent "./passes.test.sh" "$out" "serial=$serial: a passing file gets no added line"
	check_contains "sigpipe: ignored" "$out" "serial=$serial: every file runs with SIGPIPE ignored"
done

require_min_assertions 10
report_and_exit
