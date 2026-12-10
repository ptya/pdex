#!/bin/sh
# Regression tests for ../verify-summarize.mjs — specifically its
# failure-detection logic (detectFailure / FAILURE_SIGNATURES), which has
# had a real bug before: /\b\d+ failed\b/ also matches "0 failed" (a pass),
# and similarly for eslint's "0 problems". Both are fixed to require a
# nonzero leading digit — this file guards against that regressing.

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

WORKER="../verify-summarize.mjs"

T=$(mktemp -d "${TMPDIR:-/tmp}/verify-summarize-test.XXXXXX") || exit 1
trap 'rm -rf "$T"' EXIT HUP INT TERM

# assert_summary <description> <command> <stdout-text> <exit_code> <expect: PASS|FAIL|BAIL>
# An <exit_code> of `-` sends no exit_code at all — Claude Code's real PostToolUse payload, where
# the failure signatures decide. A number makes the exit authoritative.
assert_summary() {
	description="$1"
	command="$2"
	text="$3"
	exit_code="$4"
	expect="$5"

	if [ "$exit_code" = "-" ]; then
		payload=$(jq -n --arg cmd "$command" --arg text "$text" \
			'{tool_input: {command: $cmd}, tool_response: {stdout: $text, stderr: ""}}')
	else
		payload=$(jq -n --arg cmd "$command" --arg text "$text" --argjson exit "$exit_code" \
			'{tool_input: {command: $cmd}, tool_response: {stdout: $text, stderr: "", exit_code: $exit}}')
	fi
	raw=$(printf '%s' "$payload" | node "$WORKER" 2>"$T/err")
	err=$(cat "$T/err")
	rm -f "$T/err"

	if [ "$expect" = "BAIL" ]; then
		if [ -z "$raw" ]; then
			pass=$((pass + 1))
		else
			fail=$((fail + 1))
			echo "FAIL: $description (expected bail/no output, got: $raw)"
		fi
		return
	fi

	stdout_field=$(printf '%s' "$raw" | jq -r '.hookSpecificOutput.updatedToolOutput.stdout // .hookSpecificOutput.updatedToolOutput // empty')
	is_failure=false
	printf '%s' "$stdout_field" | grep -q '^✗' && is_failure=true

	if [ "$expect" = "FAIL" ] && [ "$is_failure" = true ]; then
		pass=$((pass + 1))
	elif [ "$expect" = "PASS" ] && [ "$is_failure" = false ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $description"
		echo "  expected: $expect"
		echo "  raw output: $raw"
		[ -n "$err" ] && echo "  stderr: $err"
	fi
}

# --- The bug we just fixed: zero counts must never read as failures ---
# No exit code, so the signatures decide: with exit 0 these would pass without reading them.
assert_summary "vitest '0 failed' is a pass, not a failure" \
	"pnpm vitest run" "Tests  12 passed | 0 failed (12)" - PASS

assert_summary "eslint '0 problems' is a pass, not a failure" \
	"pnpm eslint ." "✖ 0 problems (0 errors, 0 warnings)" - PASS

# --- Real failures must still be caught ---
assert_summary "vitest '1 failed' is a real failure" \
	"pnpm vitest run" "Tests  11 passed | 1 failed (12)" - FAIL

assert_summary "eslint '3 problems' is a real failure" \
	"pnpm eslint ." "✖ 3 problems (2 errors, 1 warning)" 1 FAIL

assert_summary "nonzero exit code is authoritative even with clean-looking text" \
	"pnpm check" "all good" 1 FAIL

assert_summary "tsc error signature" \
	"tsc --noEmit" "src/foo.ts:12:3 - error TS2322: bar" - FAIL

assert_summary "a bash syntax error is a failure" \
	"npm test" "./baz.test.sh: line 12: syntax error near unexpected token \`)'" - FAIL

assert_summary "a dash syntax error is a failure" \
	"npm test" "./baz.test.sh: 12: Syntax error: \")\" unexpected" - FAIL

assert_summary "a test named after a syntax error is no failure" \
	"npm test" "ok - reports a syntax error
 Test Files  1 passed (1)
      Tests  1 passed (1)" - PASS

# The shell's own forms: bash names -c or eval before the line, dash names eval or a sourced file
# after it. Each starts its line.
assert_summary "a bash -c syntax error is a failure" \
	"npm test" "bash: -c: line 1: syntax error near unexpected token \`then'" - FAIL
assert_summary "a bash eval syntax error is a failure" \
	"npm test" "/bin/bash: eval: line 1: syntax error near unexpected token \`then'" - FAIL
assert_summary "a bash end-of-file syntax error is a failure" \
	"npm test" "./y.sh: line 2: syntax error: unexpected end of file" - FAIL
assert_summary "a dash eval syntax error is a failure" \
	"npm test" "sh: 1: eval: Syntax error: \"then\" unexpected" - FAIL
assert_summary "a dash syntax error in a sourced file is a failure" \
	"npm test" "/bin/dash: 2: ./x.sh: Syntax error: \"then\" unexpected" - FAIL
assert_summary "a syntax error in a script whose path holds a space is a failure" \
	"npm test" "/tmp/my dir/x.sh: line 2: syntax error near unexpected token \`then'" - FAIL

# A passing test whose name quotes a shell's message: the message does not start the line.
quoted_pass=' ✓ src/a.test.ts (3 tests)
 ✓ reports run.sh: line 3: syntax error near unexpected token
 ✓ reports run.sh: 3: Syntax error: "then" unexpected

 Test Files  1 passed (1)
      Tests  3 passed (3)
'
assert_summary "a passing test that quotes a shell syntax error is no failure" \
	"npx vitest run" "$quoted_pass" - PASS
quoted_summary=$(node --input-type=module -e '
	import { summarize } from "../lib-verify-summarize.mjs";
	console.log(summarize("npx vitest run", { text: process.argv[1], exit: 0 }));
' "$quoted_pass")
check "✓ tests passed — 1 file, 3 tests" "$quoted_summary" \
	"exit 0 with a test that quotes a shell syntax error is summarized"

# The failure summary keeps the lines that say which file failed and why.
kept=$(node --input-type=module -e '
	import { summarize } from "../lib-verify-summarize.mjs";
	console.log(summarize("npm test", { text: process.argv[1], exit: 1 }));
' 'running
FAIL: hook blocks x
foo.test.sh: 10 passed, 1 failed
./baz.test.sh: line 12: syntax error near unexpected token')
check_contains "foo.test.sh: 10 passed, 1 failed" "$kept" "a failure summary keeps a per-file count line"
check_contains "./baz.test.sh: line 12: syntax error" "$kept" "a failure summary keeps a shell syntax error"
check_absent "running" "$kept" "a failure summary drops a line that is no diagnostic"

# --- An exit code is authoritative both ways ---
# Exit 0 is a success: a failure signature in its output is text the run printed, not its result.
assert_summary "exit 0 with 'Exit code 1' in the output is no failure" \
	"pnpm vitest run" "Exit code 1 is what the CLI prints on a bad flag
 Test Files  3 passed (3)
      Tests  12 passed (12)" 0 PASS

# Exit 0 against a '1 failed' line: neither summary would be true, so the output stays whole.
assert_summary "exit 0 with a failure signature leaves the output whole" \
	"pnpm vitest run" "Tests  11 passed | 1 failed (12)" 0 BAIL

# --- Only what the command RUNS classifies it: quoted text, paths and options are data ---
d1_command="node -e \"console.log('src/a.test.ts', ' Tests  1 failed | 11 passed (12)')\""
assert_summary "a test file named inside quoted text is no test run" \
	"$d1_command" "src/a.test.ts  Tests  1 failed | 11 passed (12)" - BAIL

assert_summary "a keyword inside a quoted message is no run of that tool" \
	'git commit -m "skip the 1 failed test"' "[main abc1234] skip the 1 failed test" - BAIL

assert_summary "a test script run by path is no test run" \
	"sh tests/foo.test.sh" "FAIL: foo
Exit code 1" - BAIL

assert_summary "a keyword only in an option is no run of that tool" \
	"git log --format=%B -n 1" "fix: 1 failed test" - BAIL

assert_summary "a keyword only in a redirect target is no run of that tool" \
	"git diff --stat > test" "Exit code 1" - BAIL

assert_summary "a keyword in a heredoc body is no run of that tool" \
	"cat > notes.txt <<'EOF'
pnpm test
EOF" "Exit code 1" - BAIL

assert_summary "a keyword in a comment is no run of that tool" \
	"git status # then pnpm test" "Exit code 1" - BAIL

assert_summary "an env assignment naming a keyword is no run of that tool" \
	"NODE_ENV=test node app.js" "Exit code 1" - BAIL

assert_summary "a lookup names a tool without running it" \
	"command -v tsc" "error TS2322" - BAIL

# A keyword is a tool name only as the program, or as an argument of a program that runs scripts.
# Each of these, exit 0, read as only "✓ check passed" and hid the search results.
assert_summary "grep for a keyword is no run of that tool" \
	"grep -rn check .github/" ".github/workflows/ci.yml:12:  typecheck:
.github/workflows/ci.yml:20:  lint:" 0 BAIL

assert_summary "…nor for lint" \
	"grep -rn lint .github/" ".github/workflows/ci.yml:20:  lint:
.github/workflows/ci.yml:21:    run: pnpm lint" 0 BAIL

assert_summary "…nor rg for typecheck" \
	"rg -n typecheck ." "package.json:9:    \"typecheck\": \"tsc --noEmit\",
apps/web typecheck: Done" 0 BAIL

# --- A chain is summarized only when every command in it is a verification run, or prints nothing ---
# The summary replaces the whole output, so a chain with any other command would lose that
# command's output to it.
assert_summary "a test run chained with git diff keeps the diff" \
	"pnpm vitest run; git diff --stat" "Tests  11 passed | 1 failed (12)
 src/a.ts | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)" - BAIL

assert_summary "the reported compound command keeps its output" \
	"git stash push -q x && TMPDIR=/tmp/t sh tests/foo.test.sh; git stash pop -q && git diff --stat x" \
	"FAIL: foo
Exit code 1
 x | 2 +-" - BAIL

# --- A command run with --write or --fix writes files and verifies nothing ---
classified=$(node --input-type=module -e '
	import { classify } from "../lib-verify-summarize.mjs";
	for (const c of process.argv.slice(1)) console.log(classify(c));
' 'pnpm exec prettier --write .' 'npx eslint --fix .' 'prettier -w src' 'pnpm prettier --check .')
check "null
null
format
format" "$classified" "classify: a write is no verification run, -w and --check are still format"

assert_summary "a formatter's write output is left untouched" \
	"pnpm exec prettier --write a.md" "a.md 12ms" 0 BAIL

# --- Unclassifiable commands must be left untouched (bail) ---
assert_summary "unrelated command bails" \
	"git status" "On branch main" 0 BAIL

# A lint that passes prints nothing. Its empty output reaches the model as the tool gave it: a
# summary, or a hook error, in its place reads as a broken run and gets re-run.
assert_summary "a silent pass is left untouched" \
	"npm run -s lint" "" 0 BAIL
assert_summary "…with no exit code in the payload too" \
	"npm run -s lint" "" - BAIL

# assert_condensed <description> <command> <stdout-text> — success output must be
# REPLACED by a ✓ summary. Stricter than PASS above, which a silent bail also
# satisfies: this guards against under-summarizing (verbose output leaking through).
assert_condensed() {
	description="$1"
	command="$2"
	text="$3"

	payload=$(jq -n --arg cmd "$command" --arg text "$text" \
		'{tool_input: {command: $cmd}, tool_response: {stdout: $text, stderr: "", exit_code: 0}}')
	raw=$(printf '%s' "$payload" | node "$WORKER" 2>/dev/null)
	stdout_field=$(printf '%s' "$raw" | jq -r '.hookSpecificOutput.updatedToolOutput.stdout // .hookSpecificOutput.updatedToolOutput // empty')

	if printf '%s' "$stdout_field" | grep -q '^✓'; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $description (expected ✓ summary, got: ${raw:-<bail/no output>})"
	fi
}

# --- Standalone `check` runs must condense even with ANSI-colored pnpm output ---
# pnpm colorizes workspace/script prefixes, splitting `typecheck:` across escape
# codes — the marker regex must strip ANSI before matching or check:ci leaks
# through verbose (real regression: ~45 lines twice per session).
ansi_check_output=$(printf 'Scope: 4 of 5 workspace projects\n\033[35mpackages/db\033[39m \033[96mtypecheck\033[39m$ tsc --noEmit\n\033[35mpackages/db\033[39m \033[96mtypecheck\033[39m: Done\nChecking formatting...\nAll matched files use Prettier code style!')
assert_condensed "ANSI-colored pnpm check:ci condenses to one line" \
	"pnpm check:ci" "$ansi_check_output"

assert_condensed "svelte-check machine output (COMPLETED n FILES) is a check marker" \
	"pnpm check:ci" "1784234420992 COMPLETED 1259 FILES 0 ERRORS 0 WARNINGS 0 FILES_WITH_PROBLEMS"

# Chained scoped commands classify as `test` (not typecheck), so the vitest
# summarizer — which needs no pnpm -r workspace prefixes — condenses them.
assert_condensed "chained typecheck && lint && test:run condenses via vitest summary" \
	"pnpm --filter @x/db typecheck && pnpm --filter @x/db lint && pnpm --filter @x/db test:run" \
	" RUN  v4.1.10 /x/packages/db

 Test Files  1 passed (1)
      Tests  16 passed (16)
   Duration  2.41s"

# A chain through a command that prints nothing loses no output to the summary.
assert_condensed "a cd ahead of the run still condenses" \
	"cd packages/db && pnpm vitest run" \
	" Test Files  1 passed (1)
      Tests  16 passed (16)"

assert_condensed "an env assignment ahead of the run still condenses" \
	"CI=true pnpm vitest run" \
	" Test Files  1 passed (1)
      Tests  16 passed (16)"

assert_condensed "a quoted argument to a verification run still condenses" \
	"pnpm vitest run -t 'adds two numbers'" \
	" Test Files  1 passed (1)
      Tests  1 passed (1)"

# The body is data fed to the run, not a second command in the chain.
assert_condensed "a heredoc body is no command of the chain" \
	"pnpm vitest run --config /dev/stdin <<'EOF'
module.exports = {}
EOF" \
	" Test Files  1 passed (1)
      Tests  1 passed (1)"

report_and_exit
