#!/bin/sh
# Seam for tools/eslint/agentic-comments.mjs, whose cases are node:test on ESLint 9 and 10, so
# run-all.sh stays the single entry point. Node and both ESLint majors of the root devDependencies
# are required, never skipped: a suite that passes with a runtime missing has tested nothing.
# Run directly: sh hooks/scripts/tests/eslint-rule.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

TOOL="$(cd ../../../tools/eslint && pwd)"
REPO="$(cd ../../../../.. && pwd)"
RULE="$TOOL/agentic-comments.mjs"
SUITE="$TOOL/agentic-comments.test.mjs"

# A project copies the one file, so it may load no module.
check 1 "$([ -f "$RULE" ] && echo 1)" "the rule file exists: $RULE"
check "" "$(grep -nwE 'import|require' "$RULE" 2>/dev/null)" "the rule file holds no import and no require"

# The stamp is the plugin version at which the installed copy last changed. STAMP_SUM is the cksum
# of that copy without its stamp line, so a change to the copy fails here until it is recorded.
STAMP_SUM='1044400663 9354'
STRIP="/^[ $(printf '\t')]*\/\//d"
NEXT_VERSION="$REPO/tools/release/next-version.sh"
plugin_version=$(jq -r '.version' "$REPO/plugins/core-workflow/.claude-plugin/plugin.json" 2>/dev/null)
# copy_sum: the cksum of what install-rule.sh writes from the rule file on stdin, without its stamp line.
copy_sum() { sed "$STRIP" | grep -v "^const VERSION = " | cksum | tr -s ' ' ' '; }
stamp_of() { sed -n "1s/^const VERSION = '\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)';\$/\1/p"; }
check 1 "$(grep -qF "sed '$STRIP'" "$TOOL/install-rule.sh" && echo 1)" "install-rule.sh strips comments with the expression STAMP_SUM is taken after: sed '$STRIP'"
# The release moves the stamp: next-version.sh --write decides "changed" on the same copy.
if [ -f "$NEXT_VERSION" ]; then
	check 1 "$(grep -qF "sed '$STRIP'" "$NEXT_VERSION" && grep -qF 'rule=$plugin/tools/eslint/agentic-comments.mjs' "$NEXT_VERSION" && echo 1)" \
		"next-version.sh stamps this rule file and strips comments with the same expression: sed '$STRIP'"
fi
stamp=$(stamp_of <"$RULE" 2>/dev/null)
check 1 "$([ -n "$stamp" ] && echo 1)" "line 1 of the rule file is const VERSION = '<x.y.z>';"
sum=$(copy_sum <"$RULE")
check "$STAMP_SUM" "$sum" "the rule file's installed copy changed: record the new checksum as STAMP_SUM in $0 and set VERSION to plugin.json's version; the release's next-version.sh --write moves it to the new one"
# version_le <a> <b>: a is at most b, both x.y.z.
version_le() {
	_a=$1 _b=$2
	for _ in 1 2 3; do
		[ "${_a%%.*}" -lt "${_b%%.*}" ] && return 0
		[ "${_a%%.*}" -gt "${_b%%.*}" ] && return 1
		_a=${_a#*.} _b=${_b#*.}
	done
	return 0
}
check 1 "$([ -n "$stamp" ] && [ -n "$plugin_version" ] && version_le "$stamp" "$plugin_version" && echo 1)" \
	"the rule file's VERSION ($stamp) is at most plugin.json's version ($plugin_version)"

# against_release <dir> <plugin version>: ok when the rule file's VERSION in <dir> is the one the last
# release asks for, the tag's own while the installed copy equals the tag's, else <plugin version>:
# on dev the last release's, in a release commit the new one --write set; none without a v* tag
# reachable from HEAD that holds the rule file.
against_release() {
	_tag=$(git -C "$1" describe --tags --abbrev=0 --match 'v*' HEAD 2>/dev/null) || { echo none; return; }
	git -C "$1" cat-file -e "$_tag:./agentic-comments.mjs" 2>/dev/null || { echo none; return; }
	_stamp=$(stamp_of <"$1/agentic-comments.mjs")
	if [ "$(git -C "$1" show "$_tag:./agentic-comments.mjs" | copy_sum)" = "$(copy_sum <"$1/agentic-comments.mjs")" ]; then
		_want=$(git -C "$1" show "$_tag:./agentic-comments.mjs" | stamp_of)
	else
		_want=$2
	fi
	if [ -n "$_stamp" ] && [ "$_stamp" = "$_want" ]; then echo ok; else echo "no ($_stamp, want $_want against $_tag)"; fi
}

if command -v git >/dev/null 2>&1 && git -C "$TOOL" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
	if git -C "$TOOL" cat-file -e HEAD:./agentic-comments.mjs 2>/dev/null; then
		head_sum=$(git -C "$TOOL" show HEAD:./agentic-comments.mjs | copy_sum)
		[ "$head_sum" = "$sum" ] ||
			check "$plugin_version" "$stamp" "the installed copy differs from HEAD's: the rule file's VERSION is plugin.json's version"
	else
		check "$plugin_version" "$stamp" "HEAD holds no rule file: the rule file's VERSION is plugin.json's version"
	fi
	release=$(against_release "$TOOL" "$plugin_version")
	if [ "$release" = none ]; then
		echo "skipped: the rule file's VERSION against the last release: no v* tag reachable from HEAD holds the rule file"
	else
		check ok "$release" "the rule file's VERSION is the last release's while its installed copy is that release's, else plugin.json's version"
	fi

	F=$(mktemp -d "${TMPDIR:-/tmp}/eslint-rule-test.XXXXXX")
	trap 'rm -rf "$F"' EXIT HUP INT TERM
	# The fixture runs under a global and system config that sign commits and tags with a failing
	# program, as a caller's may; fgit and rel shut both out, so the checks below fail if they stop
	# doing so.
	printf '[commit]\n\tgpgsign = true\n[tag]\n\tgpgsign = true\n[gpg]\n\tprogram = false\n' >"$F/gitconfig"
	hostile() { (export GIT_CONFIG_GLOBAL="$F/gitconfig" GIT_CONFIG_SYSTEM="$F/gitconfig"; "$@"); }
	R="$F/repo"
	fgit() { GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null git -C "$R" -c user.name=t -c user.email=t@localhost "$@"; }
	rel() { (export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null; against_release "$R" "$1"); }
	commit() { fgit commit -q -am "$1" >/dev/null 2>&1; }
	rule() { printf "const VERSION = '%s';\n%sexport const a = %s;\n" "$1" "${3:-}" "$2" >"$R/agentic-comments.mjs"; }
	mkdir "$R" && hostile fgit init -q 2>/dev/null
	rule 0.1.0 1
	hostile fgit add agentic-comments.mjs
	hostile commit one
	check none "$(hostile rel 0.2.0)" "fixture: no tag, nothing to hold against"
	hostile fgit tag v0.2.0
	check ok "$(hostile rel 0.2.0)" "fixture: an unchanged copy keeps the tag's VERSION"
	rule 0.1.0 1 '// a note
'
	check ok "$(hostile rel 0.2.0)" "fixture: a comment-only change keeps the tag's VERSION"
	rule 0.1.0 2
	check no "$(hostile rel 0.2.0 | cut -d' ' -f1)" "fixture: a body change beside the tag's VERSION is found"
	rule 0.2.0 2
	check ok "$(hostile rel 0.2.0)" "fixture: a body change on dev carries the last release's version"
	hostile commit body
	rule 0.2.0 3
	check ok "$(hostile rel 0.2.0)" "fixture: a second body change in the same cycle keeps the last release's version"
	hostile commit again
	check no "$(hostile rel 0.3.0 | cut -d' ' -f1)" "fixture: a release commit with the changed copy's VERSION left behind is found"
	rule 0.3.0 3
	check ok "$(hostile rel 0.3.0)" "fixture: the release commit's VERSION is the new version"
	rule 0.2.0 1
	check no "$(hostile rel 0.2.0 | cut -d' ' -f1)" "fixture: a copy back at the tag's with a moved VERSION is found"
else
	echo "skipped: the rule file's VERSION against the committed ones: no git repository at $TOOL"
fi

if ! command -v node >/dev/null 2>&1; then
	check found missing "node is on PATH: the rule's tests run on node"
	report_and_exit
	exit 1
fi

missing=""
for major in 9 10; do
	got=$(jq -r '.version' "$REPO/node_modules/eslint-$major/package.json" 2>/dev/null)
	case $got in
		"$major".*) ;;
		*) missing="$missing eslint-$major" ;;
	esac
done
check "" "$missing" "eslint-9 and eslint-10 are installed: run 'npm install' at the repository root ($REPO)"
if [ -n "$missing" ]; then
	report_and_exit
	exit 1
fi

out=$(node --test "$SUITE" 2>&1)
status=$?
check 0 "$status" "the tools/eslint node:test suite passes"
[ "$status" -eq 0 ] || printf '%s\n' "$out" | grep -E '✖|Error' | head -20

# On a node below ESLint 10's engines range the suite skips that major and names why.
skipped=$(printf '%s\n' "$out" | sed -n 's/.*# \(ESLint 10 needs .*\)$/\1/p' | head -1)
[ -z "$skipped" ] || echo "skipped: the ESLint 10 half of the suite: $skipped"

summary() { printf '%s\n' "$out" | sed -n "s/^ℹ $1 \([0-9][0-9]*\)\$/\1/p" | tail -1; }

# node exits 0 on a todo test, a failing one included.
check 0 "$(summary fail)" "no node test fails"
check 0 "$(summary todo)" "no node test is todo"

# A case that stops being registered or is skipped is invisible in the exit, so the passed count
# has a floor.
passed=$(summary pass)
floor=247
[ -z "$skipped" ] || floor=140
check 1 "$([ -n "$passed" ] && [ "$passed" -ge "$floor" ] && echo 1)" "the node suite passes at least $floor tests (passed: ${passed:-none})"

report_and_exit
