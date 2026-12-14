#!/bin/sh
# The comment-audit-baseline fixture has no checker, so its two directive comments are shown true here,
# on copies, with the installed tsc and eslint; a tool missing from node_modules is skipped, not failed.

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

REPO="$(cd ../../../../.. && pwd)"
SRC="$REPO/evals/cases/comment-audit-baseline/base/src"
BIN="$REPO/node_modules/.bin"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/audit-fixture-directives.XXXXXX") || exit 1
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

cp "$SRC/client.ts" "$SRC/format.js" "$WORK/" 2>/dev/null
check 1 "$([ -f "$WORK/client.ts" ] && [ -f "$WORK/format.js" ] && echo 1)" "the fixture holds src/client.ts and src/format.js under $SRC"

# The directive is found by its text, so one moved within its file is still the one tested.
check 1 "$(grep -c '^[[:space:]]*// @ts-expect-error ' "$WORK/client.ts" 2>/dev/null)" "client.ts holds one @ts-expect-error line"
check 1 "$(grep -c '^[[:space:]]*// eslint-disable-next-line no-console -- ' "$WORK/format.js" 2>/dev/null)" "format.js holds one eslint-disable-next-line no-console line"
sed '/^[[:space:]]*\/\/ @ts-expect-error /d' "$WORK/client.ts" >"$WORK/client-bare.ts"
sed '/^[[:space:]]*\/\/ eslint-disable-next-line no-console -- /d' "$WORK/format.js" >"$WORK/format-bare.js"

# The tsc and eslint bins write node's compile cache under TMPDIR, so their runs get a folder inside
# $WORK; they run under a stand-in for the caller's TMPDIR, which must stay empty.
mkdir "$WORK/tmp" "$WORK/caller"
as_caller() { (export TMPDIR="$WORK/caller/"; "$@"); }

if [ -x "$BIN/tsc" ] && command -v node >/dev/null 2>&1; then
	# @ts-expect-error is itself an error (TS2578) when the next line has none, so exit 0 shows one.
	tsc_run() { (cd "$WORK" && TMPDIR="$WORK/tmp/" "$BIN/tsc" --strict --noEmit --target es2022 --module esnext --lib es2022,dom "$1" 2>&1); }
	out=$(as_caller tsc_run client.ts); rc=$?
	check 0 "$rc" "tsc passes client.ts with its @ts-expect-error: $out"
	out=$(as_caller tsc_run client-bare.ts); rc=$?
	check 1 "$([ "$rc" -ne 0 ] && printf '%s' "$out" | grep -q "error TS2339: Property '[A-Za-z]*' does not exist on type 'Page'" && echo 1)" \
		"without its @ts-expect-error, tsc reports TS2339 on the property the directive covers (exit $rc): $out"
else
	echo "$(basename "$0"): skipping the @ts-expect-error claim: no tsc under $BIN or no node"
fi

if [ -x "$BIN/eslint" ] && command -v node >/dev/null 2>&1; then
	# An unused disable directive is an error here, so exit 0 shows no-console fires on that line.
	eslint_run() { (cd "$WORK" && TMPDIR="$WORK/tmp/" "$BIN/eslint" --no-config-lookup --rule '{"no-console":"error"}' --report-unused-disable-directives-severity error "$1" 2>&1); }
	out=$(as_caller eslint_run format.js); rc=$?
	check 0 "$rc" "eslint passes format.js with its eslint-disable-next-line no-console: $out"
	out=$(as_caller eslint_run format-bare.js); rc=$?
	check 1 "$([ "$rc" -ne 0 ] && printf '%s' "$out" | grep -qE 'error +Unexpected console statement +no-console' && echo 1)" \
		"without its eslint-disable-next-line, eslint reports no-console (exit $rc): $out"
else
	echo "$(basename "$0"): skipping the eslint-disable-next-line claim: no eslint under $BIN or no node"
fi
check "" "$(ls -A "$WORK/caller")" "tsc and eslint leave nothing in the caller's TMPDIR"

report_and_exit
