#!/bin/sh
# Run directly: sh hooks/scripts/tests/count-findings.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

PLUGIN="$(cd ../../.. && pwd)"
SCRIPT="$PLUGIN/skills/comment-audit/scripts/count-findings.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/count-findings-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT INT TERM
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset CORE_WORKFLOW_SCOPE_FILES
mkdir -p "$T/tmp"
FENCE='```'

run_count() {
	OUT=$(TMPDIR="$T/tmp" sh "$SCRIPT" "$@" 2>"$T/.err")
	RC=$?
	ERR=$(cat "$T/.err")
	rm -f "$T/.err"
}
expect_refusal() {
	check "$2" "$RC" "$1: exits $2"
	check "" "$OUT" "$1: stdout is empty"
	check_contains "$3" "$ERR" "$1: stderr names the fault"
}
counts() {
	check 0 "$RC" "$1: exits 0"
	check "$2" "$(printf '%s\n' "$OUT" | sed -n 1p)" "$1: the outcomes line"
	check "$3" "$(printf '%s\n' "$OUT" | sed -n 2p)" "$1: the causes line"
}
faults() {
	check 1 "$RC" "$1: exits 1"
	check "$2" "$OUT" "$1: the fault lines"
}
findings() {
	f=$1
	shift
	{
		printf '# Comment audit\n\n- Mode: default\n- Date: 2026-11-19\n\n## Comments\n\n'
		for line in "$@"; do printf '%s\n' "$line"; done
	} >"$f"
}

P="$T/p"
mkdir -p "$P"
git -C "$P" init -q
printf '// one\nconst a = 1; // two\n/**\n * doc\n */\nexport const b = 2;\n' >"$P/a.js"
printf '# three\nx = 1\n' >"$P/b.py"
git -C "$P" add -A
git -C "$P" -c user.name=t -c user.email=t@localhost commit -q -m fixture
check "a.js:1	line
a.js:2	trailing
a.js:3	doc
b.py:1	line" "$(sh "$PLUGIN/skills/comment-audit/scripts/list-comments.sh" --project-root "$P" --all)" \
	"fixture: the list holds four comments"

findings "$T/ok.md" '- `a.js:1` line, delete, restates'
for args in "" "--project-root" "--project-root $P" "--findings $T/ok.md" \
	"--project-root $P --findings" "--project-root $P --project-root $P --findings $T/ok.md" \
	"--project-root $P --findings $T/ok.md --findings $T/ok.md" "--project-root $P --findings $T/ok.md extra" \
	"--help extra" "-h"; do
	# shellcheck disable=SC2086
	run_count $args
	expect_refusal "usage \"$args\"" 2 "count-findings.sh:"
done

run_count --help
check 0 "$RC" "--help exits 0"
for needle in "outcomes: delete <n>, rewrite <n>, keep <n>" \
	"causes: false <n>, restates <n>, history <n>, fact <n>, unverified <n>" "unverified: <path>:<line> <claim>" \
	"fault: line" "fault: unlisted" "fault: kind" "fault: outcome" "fault: cause" "fault: text" "fault: claim" \
	"fault: missing" "fault: duplicate" "list-comments.sh --project-root <dir> --all" "Writes nothing"; do
	check_contains "$needle" "$OUT" "--help names: $needle"
done
for code in 0 1 2 3 4 5; do
	printf '%s\n' "$OUT" | grep -qE "^  $code    "
	check 0 "$?" "--help lists exit $code"
done

run_count --project-root "$P" --findings "$T/none.md"
expect_refusal "a missing findings file" 3 "missing, no regular file or unreadable"
mkdir "$T/dir.md"
run_count --project-root "$P" --findings "$T/dir.md"
expect_refusal "a folder as findings file" 3 "missing, no regular file or unreadable"

printf '# Comment audit\n\n- `a.js:1` line, delete, restates\n' >"$T/nohead.md"
run_count --project-root "$P" --findings "$T/nohead.md"
expect_refusal "no ## Comments line" 4 'holds 0 "## Comments" lines'
findings "$T/two.md" '- `a.js:1` line, delete, restates' '' '## Comments'
run_count --project-root "$P" --findings "$T/two.md"
expect_refusal "two ## Comments lines" 4 'holds 2 "## Comments" lines'

mkdir -p "$T/notgit"
run_count --project-root "$T/notgit" --findings "$T/ok.md"
expect_refusal "a root in no git work tree" 5 "list-comments.sh exited 3"
mkdir -p "$T/copy/skills/comment-audit/scripts"
cp "$SCRIPT" "$T/copy/skills/comment-audit/scripts/"
OUT=$(sh "$T/copy/skills/comment-audit/scripts/count-findings.sh" --project-root "$P" --findings "$T/ok.md" 2>"$T/.err")
RC=$?
ERR=$(cat "$T/.err")
expect_refusal "without list-comments.sh beside it" 5 "missing:"

cat >"$T/good.md" <<EOF
# Comment audit

- Mode: default
- Date: 2026-11-19
- Rule section: \`## Comments\` in comment-style.md

## Comments

- \`a.js:1\` line, delete, restates
- \`a.js:2\` trailing, rewrite, fact
  $FENCE
  // ms, the timer's unit
  $FENCE

- \`a.js:3\` doc, keep, unverified
- \`b.py:1\` line, rewrite, false

  ~~~~
  # a fence of tildes, with $FENCE inside
  ~~~~

## Unverified claims

- \`a.js:3\` the \`api\` service reads b
EOF
before=$(git -C "$P" status --porcelain)
run_count --project-root "$P" --findings "$T/good.md"
counts "a file with no fault" "outcomes: delete 1, rewrite 2, keep 1" \
	"causes: false 1, restates 1, history 0, fact 1, unverified 1"
check "unverified: a.js:3 the \`api\` service reads b" "$(printf '%s\n' "$OUT" | sed -n 3p)" \
	"a claim line, its key ending at the first backtick and space"
check 3 "$(printf '%s\n' "$OUT" | grep -c .)" "nothing else on stdout"
check "" "$ERR" "stderr is empty"
check "$before" "$(git -C "$P" status --porcelain)" "it writes nothing in the project"
check "" "$(ls -A "$T/tmp")" "it leaves no temp file"

sed 's/$/\r/' "$T/good.md" >"$P/../crlf.md"
OUT=$(cd "$T" && TMPDIR="$T/tmp" sh "$SCRIPT" --project-root p --findings crlf.md 2>/dev/null)
RC=$?
counts "a CRLF file at a relative path" "outcomes: delete 1, rewrite 2, keep 1" \
	"causes: false 1, restates 1, history 0, fact 1, unverified 1"

E="$T/empty"
mkdir -p "$E"
git -C "$E" init -q
findings "$T/empty.md"
run_count --project-root "$E" --findings "$T/empty.md"
counts "no comment listed, no row" "outcomes: delete 0, rewrite 0, keep 0" \
	"causes: false 0, restates 0, history 0, fact 0, unverified 0"

findings "$T/inner.md" '- `a.js:1` line, delete, restates' '- `a.js:2` trailing, delete, restates' \
	'- `a.js:3` doc, delete, history' '- `b.py:1` line, rewrite, fact' "  $FENCE" '  ## Comments' "  $FENCE"
run_count --project-root "$P" --findings "$T/inner.md"
counts "a heading line inside a fence" "outcomes: delete 3, rewrite 1, keep 0" \
	"causes: false 0, restates 2, history 1, fact 1, unverified 0"

findings "$T/long.md" '- `a.js:1` line, delete, restates' '- `a.js:2` trailing, delete, restates' \
	'- `a.js:3` doc, rewrite, fact' "  $FENCE\`" '  /**' "   * $FENCE" "  $FENCE" '   */' "  $FENCE\`" \
	'- `b.py:1` line, keep, fact'
run_count --project-root "$P" --findings "$T/long.md"
counts "a four-backtick fence around a three-backtick line" "outcomes: delete 2, rewrite 1, keep 1" \
	"causes: false 0, restates 2, history 0, fact 2, unverified 0"

findings "$T/f1.md" '- `a.js:1` line, drop, restates' '- `a.js:2` line, delete, guess' \
	'- `a.js:3` doc, rewrite, fact' '- `x.js:9` line, delete, restates' '- `b.py:1` line, keep, fact' \
	'- `b.py:1` line, keep, fact'
run_count --project-root "$P" --findings "$T/f1.md"
faults "an outcome, a cause, a kind, a missing text, an unlisted row and a duplicate" "fault: outcome a.js:1 drop
fault: kind a.js:2 line trailing
fault: cause a.js:2 guess
fault: text a.js:3
fault: unlisted x.js:9
fault: duplicate b.py:1 2"

findings "$T/f2.md" '- `a.js:1` line, delete, restates' "  $FENCE" '  // a text under a delete' "  $FENCE" \
	'- `a.js:3` doc, rewrite, fact' "  $FENCE" '' "  $FENCE" '- `b.py:1` line, keep, fact'
run_count --project-root "$P" --findings "$T/f2.md"
faults "a text under a delete, an empty fence under a rewrite, a missing row" "fault: text a.js:1
fault: text a.js:3
fault: missing a.js:2"

findings "$T/f3.md" 'Some prose.' '- `a.js:1` line,delete, restates' '- a.js:2 trailing, delete, restates' \
	"$FENCE" '// a fence under no row' "$FENCE" '- `a.js:3` doc, rewrite, fact' "  $FENCE" '  // one' "  $FENCE" \
	"  $FENCE" '  // a second fence' "  $FENCE" '- `b.py:1` line, rewrite, fact' "  $FENCE" '  # never closed'
run_count --project-root "$P" --findings "$T/f3.md"
faults "prose, malformed rows, a fence under no row, a second fence, an unclosed fence" "fault: line 8
fault: line 9
fault: line 10
fault: line 11
fault: line 18
fault: line 22
fault: text b.py:1
fault: missing a.js:1
fault: missing a.js:2"

cat >"$T/f4.md" <<'EOF'
## Comments

- `a.js:1` line, delete, restates
- `a.js:2` trailing, keep, unverified
- `a.js:3` doc, keep, unverified
- `b.py:1` line, keep, fact

## Unverified claims

None for a.js:2.
- `a.js:3` the api caches b
- `b.py:1` a claim for a row that is no unverified one
EOF
run_count --project-root "$P" --findings "$T/f4.md"
faults "an unverified row with no claim, a claim with no unverified row" "fault: claim a.js:2
fault: claim b.py:1"

report_and_exit
