#!/bin/sh
# tools/release/build-main.sh — the public main tree built from the tracked files.
#
# What this file pins:
#   * THE TOP LEVEL IS EXACTLY THE PUBLIC LIST, and CONTRIBUTING.md is the short note.
#   * NO tests FOLDER AT ANY DEPTH, and every other tracked plugin file is there, byte-identical
#     and with its mode, and nothing else is.
#   * AN UNTRACKED OR IGNORED FILE IS NEVER COPIED, and a tracked file comes from the working tree.
#   * A NON-EMPTY --out IS REFUSED.
# It no-ops where the tool is absent, as in a consumer's copy of the plugin.
# Run directly: sh hooks/scripts/tests/release-build.test.sh

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$TESTS_DIR/../../../../.." && pwd -P)
TOOL="$ROOT/tools/release/build-main.sh"

if [ ! -f "$TOOL" ]; then
	report_and_exit
	exit $?
fi

record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "${3:-}" ] && echo "  $3"
	fi
}

T=$(mktemp -d "${TMPDIR:-/tmp}/release-build-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT HUP INT TERM
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@localhost GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@localhost
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# ── 1. The interface ────────────────────────────────────────────────────────────────────────────
sh -n "$TOOL" 2>/dev/null
record "the tool parses under sh -n" $?
sh "$TOOL" --help >/dev/null 2>&1
check 0 $? "--help exits 0"
sh "$TOOL" --bogus >/dev/null 2>&1
check 1 $? "an unknown argument is a usage error"
sh "$TOOL" --from "$ROOT" >/dev/null 2>&1
check 1 $? "a missing --out is a usage error"

# ── 2. The real tree ────────────────────────────────────────────────────────────────────────────
OUT="$T/built"
sh "$TOOL" --from "$ROOT" --out "$OUT" >"$T/build.log" 2>&1
check 0 $? "a build of this repository succeeds: $(cat "$T/build.log")"

top=$(ls -A "$OUT" | LC_ALL=C sort | tr '\n' ' ')
check ".claude-plugin CHANGELOG.md CONTRIBUTING.md LICENSE README.md RUNTIME-PROSE.md plugins " "$top" \
	"the built top level is exactly the public list"

found=$(cd "$OUT" && find . -name tests)
check "" "$found" "no folder named tests exists anywhere in the built tree"

(cd "$ROOT" && git ls-files plugins) | grep -v -e '/tests/' >"$T/want" || true
[ -s "$T/want" ]
record "this repository tracks plugin files outside tests folders" $?
(cd "$OUT" && find plugins ! -type d) | LC_ALL=C sort >"$T/have"
LC_ALL=C sort -o "$T/want" "$T/want"
diff "$T/want" "$T/have" >"$T/diff" 2>&1
record "the built plugins/ holds exactly the tracked plugin files outside tests folders" $? "$(head -5 "$T/diff")"

differ=""
unexec=""
while IFS= read -r f; do
	cmp -s "$ROOT/$f" "$OUT/$f" || differ="$differ $f"
	if [ -x "$ROOT/$f" ] && [ ! -x "$OUT/$f" ]; then unexec="$unexec $f"; fi
done <"$T/want"
check "" "$differ" "every tracked plugin file outside tests folders is byte-identical in the built tree"
check "" "$unexec" "every executable plugin file stays executable in the built tree"

for f in README.md LICENSE CHANGELOG.md RUNTIME-PROSE.md .claude-plugin/marketplace.json; do
	cmp -s "$ROOT/$f" "$OUT/$f"
	record "$f is copied unchanged" $?
done
cmp -s "$ROOT/tools/release/CONTRIBUTING-main.md" "$OUT/CONTRIBUTING.md"
record "CONTRIBUTING.md is the short note, not the full guide" $?

jq empty "$OUT/.claude-plugin/marketplace.json" 2>/dev/null
record "the built marketplace.json parses" $?
jq empty "$OUT/plugins/core-workflow/.claude-plugin/plugin.json" 2>/dev/null
record "the built plugin.json parses" $?

# ── 3. --out must be new or empty ───────────────────────────────────────────────────────────────
mkdir "$T/full" && : >"$T/full/keep"
err=$(sh "$TOOL" --from "$ROOT" --out "$T/full" 2>&1 >/dev/null)
check 1 $? "a non-empty --out is refused"
check_contains "is not empty" "$err" "the refusal says --out is not empty"
check "keep" "$(ls -A "$T/full")" "a refused --out is left as it was"
: >"$T/afile"
sh "$TOOL" --from "$ROOT" --out "$T/afile" >/dev/null 2>&1
check 1 $? "an --out that is a file is refused"
mkdir "$T/empty"
sh "$TOOL" --from "$ROOT" --out "$T/empty" >/dev/null 2>&1
check 0 $? "an empty --out directory is accepted"

# ── 4. A fixture repository with untracked and ignored files ────────────────────────────────────
R="$T/repo"
mkdir -p "$R/.claude-plugin" "$R/plugins/p/tests" "$R/plugins/p/sub/tests" "$R/tools/release" "$R/evals"
for f in README.md LICENSE CHANGELOG.md RUNTIME-PROSE.md CLAUDE.md CONTRIBUTING.md evals/case.md \
	plugins/p/tests/t.sh plugins/p/sub/tests/deep.md plugins/p/sub/keep.md; do
	echo "$f" >"$R/$f"
done
echo '{}' >"$R/.claude-plugin/marketplace.json"
echo note >"$R/tools/release/CONTRIBUTING-main.md"
printf '#!/bin/sh\n' >"$R/plugins/p/run.sh" && chmod +x "$R/plugins/p/run.sh"
echo '*.log' >"$R/.gitignore"
git -C "$R" init -q && git -C "$R" add -A && git -C "$R" commit -qm fixture
record "fixture: the repository is committed" $?
echo untracked >"$R/plugins/p/untracked.md"
echo ignored >"$R/plugins/p/debug.log"
echo edited >"$R/plugins/p/sub/keep.md"

FO="$T/fixture-built"
sh "$TOOL" --from "$R" --out "$FO" >/dev/null 2>&1
check 0 $? "a build of the fixture succeeds"
check "plugins/p/run.sh plugins/p/sub/keep.md " "$(cd "$FO" && find plugins -type f | LC_ALL=C sort | tr '\n' ' ')" \
	"the fixture's plugins/ holds only the tracked files outside tests folders"
[ ! -e "$FO/plugins/p/untracked.md" ]
record "an untracked file under plugins/ is not copied" $?
[ ! -e "$FO/plugins/p/debug.log" ]
record "an ignored file under plugins/ is not copied" $?
check "edited" "$(cat "$FO/plugins/p/sub/keep.md" 2>/dev/null)" "a tracked file is copied from the working tree"
check "note" "$(cat "$FO/CONTRIBUTING.md" 2>/dev/null)" "the fixture's CONTRIBUTING.md is its note"
[ ! -e "$FO/CLAUDE.md" ] && [ ! -e "$FO/evals" ] && [ ! -e "$FO/tools" ] && [ ! -e "$FO/.gitignore" ]
record "dev-only files outside the public list are not copied" $?

sh "$TOOL" --from "$R/plugins" --out "$T/sub-built" >/dev/null 2>&1
check 1 $? "a --from below the top level of its work tree is refused"

require_min_assertions 32
report_and_exit
