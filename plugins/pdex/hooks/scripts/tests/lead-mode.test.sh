#!/bin/sh
# Regression tests for skills/lead/scripts/lead-mode.sh — prints "lead mode: on" or "lead mode: off",
# exits 2 with one usage line on any other argument list, and writes nothing.
# Run directly: sh hooks/scripts/tests/lead-mode.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

PLUGIN_DIR="$(cd ../../.. && pwd)"
SCRIPT="$PLUGIN_DIR/skills/lead/scripts/lead-mode.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/lead-mode-test.XXXXXX") || exit 1
PROJ=$(mktemp -d "${TMPDIR:-/tmp}/lead-mode-proj.XXXXXX") || exit 1
CFG=$(sh "$PLUGIN_DIR/skills/init/scripts/resolve-config.sh" --project-root "$PROJ" --path config --scope project)
mkdir -p "$PROJ/${CFG%/*}"
printf '{}\n' >"$PROJ/$CFG"

# run_script <arg>… — from an empty folder, with TMPDIR pointed into it.
run_script() {
	OUT=$(cd "$T" && unset CLAUDE_PROJECT_DIR && TMPDIR="$T" sh "$SCRIPT" "$@" 2>"$T/.err")
	RC=$?
	ERR=$(cat "$T/.err")
	rm -f "$T/.err"
}

# run_in_project <arg>… — from a project with a config, with TMPDIR pointed into the empty folder.
run_in_project() {
	OUT=$(cd "$PROJ" && unset CLAUDE_PROJECT_DIR && TMPDIR="$T" sh "$SCRIPT" "$@" 2>"$T/.err")
	RC=$?
	ERR=$(cat "$T/.err")
	rm -f "$T/.err"
}

for word in on off; do
	run_in_project "$word"
	check 0 "$RC" "$word, with a config: exits 0"
	check "lead mode: $word" "$OUT" "$word, with a config: prints the one line"
	check "" "$ERR" "$word, with a config: stderr is empty"
done

# why: the hook's project root never reaches the script, so a config must not change its line.
run_in_project on
WITH_CONFIG=$OUT
run_script on
check 0 "$RC" "on, without a config: exits 0"
check "$WITH_CONFIG" "$OUT" "on, without a config: prints the same line as with one"
check "" "$ERR" "on, without a config: stderr is empty"
run_script off
check 0 "$RC" "off, without a config: exits 0"
check "lead mode: off" "$OUT" "off, without a config: prints the one line"

USAGE='usage: lead-mode.sh on|off'
for args in "" "ON" "of" "on on" "--on" "-h" "on --help"; do
	# shellcheck disable=SC2086
	run_script $args
	check 2 "$RC" "\"$args\": exits 2"
	check "" "$OUT" "\"$args\": stdout is empty"
	check "$USAGE" "$ERR" "\"$args\": stderr is the usage line"
done
run_script ""
check 2 "$RC" "an empty argument: exits 2"

run_script --help
check 0 "$RC" "--help: exits 0"
check_contains "Usage:" "$OUT" "--help prints the usage"
check_contains "lead-gate" "$OUT" "--help names the hook that keeps the mode"
check "" "$ERR" "--help: stderr is empty"

check "" "$(ls -A "$T")" "no run writes a file"
check "${CFG%%/*}" "$(ls -A "$PROJ")" "no run writes a file in the project"

rm -rf "$T" "$PROJ"
require_min_assertions 39
report_and_exit
