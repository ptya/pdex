#!/bin/sh
# tools/validate is TypeScript run by node, not POSIX sh — so its own assertions live in
# node:test, and this file is the seam that keeps run-all.sh the single entry point. It
# asserts the things that are true of the tool as a SHIPPED artifact (it imports no package,
# its syntax stays strip-compatible), then hands off.
#
# node and the root devDependencies are required, never skipped: a suite that goes green
# because a runtime was missing is the failure this repo keeps designing against.

cd "$(dirname "$0")" || exit 1
TOOL=../../../tools/validate
REPO=../../../../..

pass=0
fail=0

record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "$3" ] && echo "  $3"
	fi
}

# --- the tool is runnable at all ---

command -v node >/dev/null 2>&1
record "node is on PATH" $? "tools/validate is node + TypeScript; install node"

if ! command -v node >/dev/null 2>&1; then
	echo "$(basename "$0"): $pass passed, $fail failed"
	exit 1
fi

# Below this, .ts needs an explicit flag to load at all.
major=$(node -p "process.versions.node.split('.')[0]" 2>/dev/null)
[ -n "$major" ] && [ "$major" -ge 24 ]
record "node is new enough to run .ts directly" $? "found v$major, need 24+"

# --- no package: nothing runs npm install on a cached plugin ---

imports=$(cd "$TOOL" && grep -rhoE "(^[[:space:]]*import[[:space:]]*|(^|[[:space:]}])from[[:space:]]*|import\([[:space:]]*)[\"'][^\"']+[\"']" --include='*.ts' . |
	sed -E "s/.*[\"']([^\"']+)[\"']\$/\1/" | grep -vE '^(\.{1,2}/|/|node:)' | sort -u)
[ -z "$imports" ]
record "no file under tools/validate imports a package" $? "found: $(printf '%s' "$imports" | tr '\n' ' ')"

# --- the syntax ratchet that keeps `node cli.ts` working ---

jq -e '.compilerOptions.erasableSyntaxOnly == true' "$TOOL/tsconfig.json" >/dev/null 2>&1
record "tsconfig sets erasableSyntaxOnly" $? \
	"without it a parameter property or enum typechecks but dies at run time under type stripping"

# --- the classifier port: a missing key is an outcome ---

WORK=$(mktemp -d "${TMPDIR:-/tmp}/validate-tools.XXXXXX") || exit 1
WORK=$(cd "$WORK" && pwd -P) || exit 1
trap 'rm -rf "$WORK"' EXIT
TOOL_ABS=$(cd "$TOOL" && pwd)
printf '%s\n' 'diff --git a/src/a.ts b/src/a.ts' '--- a/src/a.ts' '+++ b/src/a.ts' '@@ -1,1 +1,3 @@' \
	' export const a = 1;' '+// Retried twice: the upstream drops the first request.' '+export const retries = 2;' >"$WORK/d.diff"
printf '%s\n' '["Use a Map for the index."]' >"$WORK/choices.json"

# Runs the CLI with no key, no cached answer and the classifier named by $1 (empty: the default);
# a hand-over file goes under $WORK/tmp.
cli() {
	classifier=$1
	shift
	(
		unset TYPESAFE_API_KEY PERPLEXITY_API_KEY CORE_WORKFLOW_CLASSIFIER
		[ -n "$classifier" ] && CORE_WORKFLOW_CLASSIFIER=$classifier && export CORE_WORKFLOW_CLASSIFIER
		# Run outside this repository, whose own config names a classifier that wins over the variable.
		cd "$WORK" && TMPDIR="$WORK/tmp" XDG_CACHE_HOME="$WORK/cache" node "$TOOL_ABS/cli.ts" "$@" --no-cache 2>"$WORK/err"
	)
}

# The hand-over file the line names, when the line has the hand-over's shape for validator $1.
handover_file() {
	case $2 in
	"HANDED OVER: "*" items for an agent to answer are in $WORK/tmp/core-workflow-handover/$1-"*".json; write the answers to "*".answers.json and run the same command again with --answers "*) ;;
	*) return 1 ;;
	esac
	file=${2#*are in }
	file=${file%%; write*}
	[ -f "$file" ] && printf '%s\n' "$file"
}

out=$(cli "" comments --diff "$WORK/d.diff")
rc=$?
[ "$rc" -eq 9 ] && [ ! -s "$WORK/err" ]
record "no key: comments hands over, exit 9, stderr empty" $? "exit $rc; stdout: $out; stderr: $(cat "$WORK/err")"
file=$(handover_file comments "$out") && [ "$(jq '.items | length' "$file")" = 1 ]
record "no key: the comments line names a hand-over file under the temp folder holding its one item" $? "stdout: $out"

# A pack with controls: the hand-over holds the document's item and the pack's four controls.
out=$(cli "" ownership "$WORK/choices.json")
rc=$?
[ "$rc" -eq 9 ]
record "no key: ownership hands over, exit 9" $? "exit $rc; stdout: $out; stderr: $(cat "$WORK/err")"
file=$(handover_file ownership "$out") && [ "$(jq '.items | length' "$file")" = 5 ]
record "no key: the ownership hand-over holds the item and the four controls" $? "stdout: $out"

# A config set to none with a key set: the fetch stub stands in for the service and logs every
# request, and the base URL is a closed loopback port in case the stub fails to load.
mkdir -p "$WORK/proj"
config=$(sh "$TOOL_ABS/../../skills/init/scripts/resolve-config.sh" --project-root "$WORK/proj" --path config --scope project)
mkdir -p "$(dirname "$WORK/proj/$config")"
printf '%s\n' '{ "classifier": "none" }' >"$WORK/proj/$config"
out=$(
	unset CORE_WORKFLOW_CLASSIFIER
	cd "$WORK/proj" &&
		TMPDIR="$WORK/tmp" TYPESAFE_API_KEY=k TYPESAFE_BASE_URL=http://127.0.0.1:9 FETCH_STUB_LOG="$WORK/requests.log" XDG_CACHE_HOME="$WORK/cache" \
			node --import "$TOOL_ABS/tests/fixtures/fetch-stub.ts" "$TOOL_ABS/cli.ts" ownership "$WORK/choices.json" --no-cache 2>"$WORK/err"
)
rc=$?
[ "$rc" -eq 9 ] && [ -f "$WORK/requests.log" ] && [ ! -s "$WORK/requests.log" ] &&
	handover_file ownership "$out" >/dev/null
record "a config set to none with a key set: the hand-over line, exit 9, nothing sent" $? \
	"exit $rc; stdout: $out; stderr: $(cat "$WORK/err"); requests: $(cat "$WORK/requests.log" 2>/dev/null || echo 'stub not loaded')"

fake="$TOOL_ABS/tests/fixtures/fake-classifier.ts"
out=$(export FAKE_CLASSIFIER_CHOICE=keep; cli "$fake" comments --diff "$WORK/d.diff")
rc=$?
[ "$rc" -eq 0 ]
record "a fake adapter answering keep exits 0" $? "exit $rc; stdout: $out; stderr: $(cat "$WORK/err")"

out=$(export FAKE_CLASSIFIER_CHOICE=delete; cli "$fake" comments --diff "$WORK/d.diff")
rc=$?
[ "$rc" -eq 1 ]
record "a fake adapter answering delete exits 1" $? "exit $rc; stdout: $out; stderr: $(cat "$WORK/err")"

# --- typecheck, then the tool's own suite ---

tsc="$REPO/node_modules/.bin/tsc"
[ -x "$tsc" ]
record "the root devDependency typechecker is installed" $? "run 'npm install' at the repo root"

if [ -x "$tsc" ]; then
	out=$("$tsc" -p "$TOOL/tsconfig.json" 2>&1)
	record "tools/validate typechecks" $? "$out"
fi

# A directory argument is read as a module path; the runner wants the files. Expanding the
# glob here also means a tests/ that somehow holds no test file fails rather than passing empty.
# From outside this repository, whose own config names a classifier that wins over the variable.
out=$(cd "$WORK" && node --test "$TOOL_ABS"/tests/*.test.ts 2>&1)
status=$?
record "tools/validate node:test suite passes" $status "$(printf '%s' "$out" | tail -25)"

# The node suite reports its own count; a file that stops being discovered is invisible here,
# so pin the floor the same way the sh files do.
ran=$(printf '%s' "$out" | sed -n 's/^.*[^0-9]tests \([0-9][0-9]*\)$/\1/p' | tail -1)
[ -n "$ran" ] && [ "$ran" -ge 125 ]
record "the node suite still runs its full assertion count" $? \
	"node --test reported '$ran' tests; floor is 125 — did a test file stop being discovered?"

echo "$(basename "$0"): $pass passed, $fail failed"
[ "$fail" -eq 0 ]
