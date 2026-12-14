#!/bin/sh
# Run the full plugin regression suite — the hook scripts plus the skill/stack-pack
# invariants in skills-invariants.test.sh. Not wired into hooks.json — there's nothing in a
# CONSUMING project analogous to "editing this plugin's own hook scripts," so this is a
# plain dev-tool for whoever maintains this plugin repo. Run manually:
#   sh plugins/pdex/hooks/scripts/tests/run-all.sh
#
# The files run CONCURRENTLY, and their output is replayed in glob order afterwards, so a run
# reads exactly as a serial one did. The suite is process-spawn bound rather than CPU bound —
# almost every assertion forks a hook or a script — so the wall clock is roughly the slowest
# single file rather than the sum. Each file owns its own scratch space (mktemp, or a `$$`-bearing
# path, which is per-process because each file is its own `sh`), and skills-invariants.test.sh
# asserts that no two of them can name the same literal /tmp path; without that, concurrency would
# turn a shared fixture into a flake that only appears under load.
#
# Set RUN_ALL_SERIAL=1 to run them one at a time — for bisecting a failure whose cause might be
# the concurrency itself rather than the assertion.

cd "$(dirname "$0")" || exit 1
# why: a GitHub runner starts jobs with SIGPIPE ignored, so a writer whose reader exits early
# reports a broken pipe on stderr there; every file runs the same way here.
trap '' PIPE

# name_if_no_count_line <test-file> <status> — reads the file's output on stdin. A file that died
# before its count line would otherwise leave a failed run that names no file.
name_if_no_count_line() {
	grep -qE "^${1#./}: [0-9]+ passed, [0-9]+ failed\$" \
		|| echo "$1: exit $2 before its count line — the run died before reporting"
}

if [ "${RUN_ALL_SERIAL:-0}" = "1" ]; then
	failed=0
	for test_file in ./*.test.sh; do
		[ -f "$test_file" ] || continue
		output=$(sh "$test_file" 2>&1)
		status=$?
		echo "$output"
		if [ "$status" -ne 0 ]; then
			printf '%s\n' "$output" | name_if_no_count_line "$test_file" "$status"
			failed=1
		fi
	done
	exit $failed
fi

# A private directory per run: two maintainers (or a rerun over a still-draining one) must not
# collide on the per-file log and status files. Falling back to serial is better than inventing a
# guessable path.
outdir=$(mktemp -d "${TMPDIR:-/tmp}/pdex-suite.XXXXXX") || {
	RUN_ALL_SERIAL=1 exec sh "$0"
}
trap 'rm -rf "$outdir"' EXIT HUP INT TERM

i=0
for test_file in ./*.test.sh; do
	[ -f "$test_file" ] || continue
	i=$((i + 1))
	# The status goes to a file rather than to `wait`: POSIX `wait <pid>` gives one job's code,
	# and pairing 16 pids back to 16 names costs more than writing the number down.
	{ sh "$test_file" >"$outdir/$i.out" 2>&1; echo $? >"$outdir/$i.rc"; } &
done
wait

# Replayed in the same glob order the serial loop used, so a diff between two runs — or between
# this and RUN_ALL_SERIAL=1 — shows real changes only.
failed=0
i=0
for test_file in ./*.test.sh; do
	[ -f "$test_file" ] || continue
	i=$((i + 1))
	cat "$outdir/$i.out" 2>/dev/null
	# A missing or unreadable status file means the subshell died without recording one — a
	# failure that must not read as a pass just because nothing wrote a number.
	status=$(cat "$outdir/$i.rc" 2>/dev/null)
	case "$status" in
		0) ;;
		'') echo "$test_file: no exit status recorded — the run died before reporting"; failed=1 ;;
		*) name_if_no_count_line "$test_file" "$status" <"$outdir/$i.out"; failed=1 ;;
	esac
done

exit $failed
