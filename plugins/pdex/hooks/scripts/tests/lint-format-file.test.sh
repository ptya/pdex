#!/bin/sh
# Regression tests for ../lint-format-file.sh — config-driven lint/format, and the fix for a
# shell-injection bug where the file path used to be spliced into a string handed to `sh -c`
# after {file} substitution. These tests prove the file path always arrives as exactly ONE
# inert argument, never re-split or re-interpreted by a shell.
# Run directly: sh hooks/scripts/tests/lint-format-file.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../lint-format-file.sh"

WORKDIR=$(mktemp -d)

# Stub "linter"/"formatter": records the arg count and each arg it received, one per line,
# into $STUB_MARKER (passed via env). Lets us assert exactly what reached the command.
STUB="$WORKDIR/stub-recorder.sh"
cat >"$STUB" <<'EOF'
#!/bin/sh
{
	echo "argc=$#"
	for a in "$@"; do
		printf 'arg: %s\n' "$a"
	done
} > "$STUB_MARKER"
EOF
chmod +x "$STUB"

PROJECT_DIR=$(mktemp -d)
mkdir -p "$PROJECT_DIR/.claude"
cat >"$PROJECT_DIR/.claude/workflow.config.json" <<EOF
{
	"runner": "",
	"commands": {
		"lintFile": "$STUB {file}",
		"formatFile": "$STUB {file}",
		"lintExtensions": [".ts"],
		"formatExtensions": [".ts"]
	}
}
EOF

NO_CONFIG_DIR=$(mktemp -d)
MARKER="$WORKDIR/marker"

run_hook() {
	target_file="$1"
	project_dir="$2"
	json=$(printf '%s' "$target_file" | jq -Rs '{tool_input: {file_path: .}}')
	printf '%s' "$json" | CLAUDE_PROJECT_DIR="$project_dir" STUB_MARKER="$MARKER" sh "$HOOK" >/tmp/hook-test-out.$$ 2>&1
	code=$?
	rm -f /tmp/hook-test-out.$$
	return $code
}

# 1. Normal filename, matching extension -> stub runs, receives exactly one arg equal to the path.
NORMAL_FILE="$WORKDIR/normal.ts"
: >"$NORMAL_FILE"
rm -f "$MARKER"
run_hook "$NORMAL_FILE" "$PROJECT_DIR"
code=$?
if [ "$code" -eq 0 ] && [ -f "$MARKER" ] && grep -q "^argc=1$" "$MARKER" && grep -qF "arg: $NORMAL_FILE" "$MARKER"; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: normal filename — expected the stub invoked with exactly one arg equal to the file path"
	[ -f "$MARKER" ] && cat "$MARKER"
fi

# 2. Filename containing a space -> must reach the stub as ONE argument, not split into two.
SPACE_FILE="$WORKDIR/has space.ts"
: >"$SPACE_FILE"
rm -f "$MARKER"
run_hook "$SPACE_FILE" "$PROJECT_DIR"
code=$?
if [ "$code" -eq 0 ] && [ -f "$MARKER" ] && grep -q "^argc=1$" "$MARKER" && grep -qF "arg: $SPACE_FILE" "$MARKER"; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: filename with a space — expected exactly one verbatim arg, got:"
	[ -f "$MARKER" ] && cat "$MARKER"
fi

# 3. Filename containing shell metacharacters (';', backtick) -> must not be re-interpreted —
#    no injected side effect, and it still reaches the stub as one inert argument.
# The embedded "touch pwned-marker" text is a bare filename (no "/") deliberately — it must
# stay inert text; if it ever got executed it would create ./pwned-marker in the cwd.
rm -f "./pwned-marker" "$WORKDIR/pwned-marker"
META_FILE="$WORKDIR/evil; touch pwned-marker; \`touch pwned-marker\`x.ts"
: >"$META_FILE"
rm -f "$MARKER"
run_hook "$META_FILE" "$PROJECT_DIR"
code=$?
if [ "$code" -eq 0 ] && [ ! -f "./pwned-marker" ] && [ ! -f "$WORKDIR/pwned-marker" ] && [ -f "$MARKER" ] && grep -qF "arg: $META_FILE" "$MARKER"; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: filename with shell metacharacters — expected no injected side effect and one verbatim arg"
	[ -f "./pwned-marker" ] || [ -f "$WORKDIR/pwned-marker" ] && echo "  INJECTION SUCCEEDED: pwned-marker was created"
	[ -f "$MARKER" ] && cat "$MARKER"
fi
rm -f "./pwned-marker" "$WORKDIR/pwned-marker"

# 4. No config at all -> silent no-op, no marker written.
rm -f "$MARKER"
run_hook "$NORMAL_FILE" "$NO_CONFIG_DIR"
code=$?
if [ "$code" -eq 0 ] && [ ! -f "$MARKER" ]; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: no config present — expected a silent no-op"
fi

# 5. Extension not in the allow-list -> no-op even though lintFile/formatFile are configured.
UNMATCHED_FILE="$WORKDIR/plain.txt"
: >"$UNMATCHED_FILE"
rm -f "$MARKER"
run_hook "$UNMATCHED_FILE" "$PROJECT_DIR"
code=$?
if [ "$code" -eq 0 ] && [ ! -f "$MARKER" ]; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: extension not in lintExtensions/formatExtensions — expected a no-op"
fi

# ─── the hook acts only in a project with a config, found through the lookup ───
T=$(mktemp -d "${TMPDIR:-/tmp}/lint-format-file-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset PDEX_SCOPE_FILES
HOOK_ABS="$(cd .. && pwd -P)/lint-format-file.sh"
FILE_JSON=$(jq -n --arg f "$NORMAL_FILE" '{tool_input: {file_path: $f}}')

# put_config <root> <project|personal> <runner> [hooks object] — a config that lints .ts with the stub.
put_config() {
	mkdir -p "$1/.claude"
	pc_json=$(jq -n --arg r "$3" --arg l "$STUB {file}" --argjson h "${4:-null}" \
		'{runner: $r, commands: {lintFile: $l, lintExtensions: [".ts"]}} + (if $h == null then {} else {hooks: $h} end)')
	case "$2" in
		project) printf '%s\n' "$pc_json" >"$1/.claude/workflow.config.json" ;;
		personal) printf '%s\n' "$pc_json" >"$1/.claude/workflow.config.local.json" ;;
	esac
}
# run_lint <project> [PATH] — sets L_OUT, L_ERR, L_RC; clears the marker and the runner's log first.
run_lint() {
	rm -f "$MARKER"
	: >"$RUN_LOG"
	L_OUT=$(printf '%s' "$FILE_JSON" | PATH="${2:-$PATH}" CLAUDE_PROJECT_DIR="$1" STUB_MARKER="$MARKER" \
		/bin/sh "$HOOK_ABS" 2>"$T/err")
	L_RC=$?
	L_ERR=$(cat "$T/err")
}
expect_lints() {
	run_lint "$2" "${3:-}"
	check 0 "$L_RC" "$1: exits 0"
	check "argc=1${NL}arg: $NORMAL_FILE" "$(cat "$MARKER" 2>/dev/null)" "$1: the lint command ran on the file"
}
expect_idle() {
	run_lint "$2" "${3:-}"
	check 0 "$L_RC" "$1: exits 0"
	check "" "$L_OUT" "$1: stdout is empty"
	check "" "$L_ERR" "$1: stderr is empty"
	check_no_side_effect "$MARKER" "$1: the lint command did not run"
}
NL='
'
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
put_config "$T/sw-off" project '' '{"lint-format-file":false}'
put_config "$T/sw-str" project '' '{"lint-format-file":"false"}'
put_config "$T/sw-other" project '' '{"check-before-commit":false,"enforce-package-manager":false}'
put_config "$T/sp ace" project ''

expect_idle "a project with neither config" "$T/none"
expect_lints "a project config" "$T/proj"
expect_lints "a personal config only" "$T/pers"
expect_lints "a linked worktree whose main checkout holds the personal config" "$T/wt"
expect_idle "hooks.lint-format-file false" "$T/sw-off"
expect_lints 'hooks.lint-format-file "false"' "$T/sw-str"
expect_lints "other hooks set to false" "$T/sw-other"
expect_lints "a project path holding a space" "$T/sp ace"

# Every command a logging stub that execs the real one.
LOGBIN="$T/logbin"
STUB_LOG="$T/stub.log"
mkdir -p "$LOGBIN"
for tool in cat sh jq awk grep sed tr git env dirname basename head cut wc readlink mkdir ls uname pwd tail; do
	real=$(command -v "$tool") || continue
	case $real in /*) ;; *) continue ;; esac
	printf '%s\n' '#!/bin/sh' "printf '%s\\n' '$tool' >>'$STUB_LOG'" "exec '$real' \"\$@\"" >"$LOGBIN/$tool"
	chmod +x "$LOGBIN/$tool"
done
: >"$STUB_LOG"
expect_idle "no config, logging PATH" "$T/none" "$LOGBIN"
check "sh" "$(cat "$STUB_LOG")" "no config, logging PATH: only the lookup's sh starts"
: >"$STUB_LOG"
expect_lints "a config, logging PATH" "$T/proj" "$LOGBIN"
check_contains "jq" "$(cat "$STUB_LOG")" "a config, logging PATH: jq is logged, so the stubs are in use"

# ─── the runner ───
# A runner stub logs each argument on its own line, then execs from the lint command's first word on.
STUBDIR="$T/stubs"
mkdir -p "$STUBDIR"
printf '%s\n' '#!/bin/sh' "for a in \"\$@\"; do printf '%s\\n' \"\$a\"; done >>'$RUN_LOG'" \
	"while [ \"\$#\" -gt 0 ] && [ \"\$1\" != '$STUB' ]; do shift; done" 'exec "$@"' >"$STUBDIR/myrunner"
chmod +x "$STUBDIR/myrunner"
put_config "$T/rn-plain" project 'myrunner --flag'
put_config "$T/rn-missing" project 'c2b-no-such-runner --flag'
put_config "$T/rn-glob" project 'myrunner *'
expect_lints 'runner "myrunner --flag"' "$T/rn-plain" "$STUBDIR:$PATH"
check "--flag${NL}$STUB${NL}$NORMAL_FILE" "$(cat "$RUN_LOG")" 'runner "myrunner --flag": the runner gets its flag, then the lint command'
expect_idle "a runner not installed" "$T/rn-missing" "$STUBDIR:$PATH"
mkdir -p "$T/globcwd"
: >"$T/globcwd/a-file"
: >"$T/globcwd/b-file"
cd "$T/globcwd" || exit 1
expect_lints 'runner "myrunner *"' "$T/rn-glob" "$STUBDIR:$PATH"
cd "$OLDPWD" || exit 1
check "*" "$(sed -n 1p "$RUN_LOG")" 'runner "myrunner *": the runner gets a literal *'

# ─── the format command: its own readiness test and its own runner expansion ───
# A second recorder for the format command, writing to $FMT_MARKER, and a runner that logs its
# arguments then execs from that recorder on.
FSTUB="$T/stub-fmt.sh"
FMT_MARKER="$T/fmt-marker"
export FMT_MARKER
printf '%s\n' '#!/bin/sh' 'printf "argc=%s\n" "$#" >"$FMT_MARKER"' >"$FSTUB"
chmod +x "$FSTUB"
printf '%s\n' '#!/bin/sh' "for a in \"\$@\"; do printf '%s\\n' \"\$a\"; done >>'$RUN_LOG'" \
	"while [ \"\$#\" -gt 0 ] && [ \"\$1\" != '$FSTUB' ]; do shift; done" 'exec "$@"' >"$STUBDIR/fmtrunner"
chmod +x "$STUBDIR/fmtrunner"
# put_lf <root> <runner> <lint command or empty> <format command or empty> — .ts is linted and formatted.
put_lf() {
	mkdir -p "$1/.claude"
	jq -n --arg r "$2" --arg l "$3" --arg f "$4" \
		'{runner: $r, commands: {lintFile: $l, formatFile: $f, lintExtensions: [".ts"], formatExtensions: [".ts"]}}' \
		>"$1/.claude/workflow.config.json"
}
# run_lf <project> [PATH] — runs the hook, clears both markers and the runner's log first.
run_lf() {
	rm -f "$MARKER" "$FMT_MARKER"
	: >"$RUN_LOG"
	printf '%s' "$FILE_JSON" | PATH="${2:-$PATH}" CLAUDE_PROJECT_DIR="$1" STUB_MARKER="$MARKER" \
		/bin/sh "$HOOK_ABS" >/dev/null 2>&1
}
# `command` is a shell builtin: it can start a command in a shell, but is never an installed program.
put_lf "$T/fm-rn-missing" 'c2b-no-such-runner --flag' '' "$FSTUB {file}"
put_lf "$T/fm-rn-builtin" 'command' '' "$FSTUB {file}"
put_lf "$T/fm-rn-glob" 'fmtrunner *' '' "$FSTUB {file}"
put_lf "$T/fm-lint-ok" '' "$STUB {file}" "command $FSTUB {file}"
put_lf "$T/fm-fmt-ok" '' "command $STUB {file}" "$FSTUB {file}"

run_lf "$T/fm-rn-builtin" "$STUBDIR:$PATH"
check_no_side_effect "$FMT_MARKER" "a runner that is a builtin: the format command did not run"
run_lf "$T/fm-rn-missing" "$STUBDIR:$PATH"
check_no_side_effect "$FMT_MARKER" "a runner not installed: the format command did not run"
cd "$T/globcwd" || exit 1
run_lf "$T/fm-rn-glob" "$STUBDIR:$PATH"
cd "$OLDPWD" || exit 1
check "*" "$(sed -n 1p "$RUN_LOG")" 'format runner "fmtrunner *": the runner gets a literal *'
check "argc=1" "$(cat "$FMT_MARKER" 2>/dev/null)" 'format runner "fmtrunner *": the format command ran on the file'
run_lf "$T/fm-lint-ok"
check "argc=1" "$(sed -n 1p "$MARKER" 2>/dev/null)" "lint installed, format not: lint ran"
check_no_side_effect "$FMT_MARKER" "lint installed, format not: format was skipped"
run_lf "$T/fm-fmt-ok"
check_no_side_effect "$MARKER" "format installed, lint not: lint was skipped"
check "argc=1" "$(cat "$FMT_MARKER" 2>/dev/null)" "format installed, lint not: format ran"

# ─── a glob in a command's words reaches the command as written ───
put_lf "$T/cmd-glob" '' "$STUB *-file {file}" "$FSTUB *-file {file}"
cd "$T/globcwd" || exit 1
run_lf "$T/cmd-glob"
cd "$OLDPWD" || exit 1
check "argc=2${NL}arg: *-file${NL}arg: $NORMAL_FILE" "$(cat "$MARKER" 2>/dev/null)" 'lint command "stub *-file {file}": the command gets a literal *-file'
check "argc=2" "$(cat "$FMT_MARKER" 2>/dev/null)" 'format command "stub *-file {file}": the command gets a literal *-file'

# ─── a failing lint command reaches the agent: stderr and exit 2, after the format command ───
# A linter that writes 25 numbered lines to stdout, one to stderr, and exits 1.
FAILSTUB="$T/stub-lint-fail.sh"
printf '%s\n' '#!/bin/sh' 'i=1' 'while [ "$i" -le 25 ]; do echo "lint line $i"; i=$((i + 1)); done' \
	'echo "lint stderr last" >&2' 'exit 1' >"$FAILSTUB"
chmod +x "$FAILSTUB"
put_lf "$T/lint-fail" '' "$FAILSTUB {file}" "$FSTUB {file}"
rm -f "$FMT_MARKER"
run_lint "$T/lint-fail"
check 2 "$L_RC" "a failing lint: exits 2"
check "" "$L_OUT" "a failing lint: stdout is empty"
check "The lint command reported problems in $NORMAL_FILE after the edit:" "$(printf '%s\n' "$L_ERR" | sed -n 1p)" \
	"a failing lint: stderr opens with a line naming the file"
check 21 "$(printf '%s\n' "$L_ERR" | wc -l | tr -d ' ')" "a failing lint: stderr holds the line and the last 20 lines of output"
check_contains "lint line 7${NL}" "$L_ERR" "a failing lint: stderr holds the lint command's stdout"
check_absent "lint line 6${NL}" "$L_ERR" "a failing lint: stderr holds only the last 20 lines"
check "lint stderr last" "$(printf '%s\n' "$L_ERR" | sed -n '$p')" "a failing lint: stderr ends with the lint command's stderr"
check "argc=1" "$(cat "$FMT_MARKER" 2>/dev/null)" "a failing lint: the format command still ran"

put_lf "$T/lint-pass" '' "$STUB {file}" "$FSTUB {file}"
run_lint "$T/lint-pass"
check 0 "$L_RC" "a passing lint: exits 0"
check "" "$L_OUT" "a passing lint: stdout is empty"
check "" "$L_ERR" "a passing lint: stderr is empty"

# ─── a config jq cannot parse ───
mkdir -p "$T/bad-json/.claude"
printf '{bad\n' >"$T/bad-json/.claude/workflow.config.json"
expect_idle "a config jq cannot parse" "$T/bad-json"

# ─── a config that parses but holds a commands field of the wrong shape: no jq error ───
put_raw() {
	mkdir -p "$1/.claude"
	printf '%s\n' "$2" >"$1/.claude/workflow.config.json"
}
put_raw "$T/shape-array" '[]'
put_raw "$T/shape-number" '5'
put_raw "$T/shape-commands" '{"commands": 5}'
put_raw "$T/shape-exts" "$(jq -n --arg l "$STUB {file}" '{commands: {lintFile: $l, lintExtensions: ".ts"}}')"
put_raw "$T/shape-elem" "$(jq -n --arg l "$STUB {file}" '{commands: {lintFile: $l, lintExtensions: [".ts", {}]}}')"
expect_idle "a config that is an array" "$T/shape-array"
expect_idle "a config that is a number" "$T/shape-number"
expect_idle "commands a number" "$T/shape-commands"
expect_idle "lintExtensions a string" "$T/shape-exts"
expect_lints "lintExtensions holding an object" "$T/shape-elem"
check "" "$L_ERR" "lintExtensions holding an object: stderr is empty"

rm -rf "$T"
rm -rf "$WORKDIR" "$PROJECT_DIR" "$NO_CONFIG_DIR"

require_min_assertions 87
report_and_exit
