#!/bin/sh
# Regression tests for tools/eslint/install-rule.sh: every exit and state of its interface, that the
# written file is the rule file without its comment lines, that a refused dest or a failed write
# changes nothing, and the lines it prints for a flat config. agentic-comments.test.mjs lints the
# written copy on ESLint 9 and 10.
# Run directly: sh hooks/scripts/tests/install-rule.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

PLUGIN="$(cd ../../.. && pwd)"
SCRIPT="$PLUGIN/tools/eslint/install-rule.sh"
RULE="$PLUGIN/tools/eslint/agentic-comments.mjs"
T=$(mktemp -d "${TMPDIR:-/tmp}/install-rule-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
unset PDEX_SCOPE_FILES
TAB=$(printf '\t')
DEST=eslint/agentic-comments.mjs
CONFIG=.claude/workflow.config.json

# run_install <arg>… — OUT, RC, ERR.
run_install() {
	OUT=$(sh "$SCRIPT" "$@" 2>"$T/.err")
	RC=$?
	ERR=$(cat "$T/.err")
	rm -f "$T/.err"
}
# expect_refusal <label> <exit> <stderr needle> — one stderr line, nothing on stdout.
expect_refusal() {
	check "$2" "$RC" "$1: exits $2"
	check "" "$OUT" "$1: stdout is empty"
	check 1 "$(printf '%s\n' "$ERR" | grep -c .)" "$1: one stderr line"
	check_contains "$3" "$ERR" "$1: stderr names the fault"
}
# project <name> [<config text>] — a fresh folder, with the project config when a text is given.
project() {
	P="$T/$1"
	mkdir -p "$P"
	if [ $# -ge 2 ]; then
		mkdir -p "$P/.claude"
		printf '%s\n' "$2" >"$P/$CONFIG"
	fi
}
# lines_for <import path> <globs> — the two lines the script prints after "lines:".
lines_for() {
	printf "import agentic from './%s';\n" "$1"
	printf "{ plugins: { local: agentic }, rules: { 'local/agentic-comments': ['error', { publicEntries: %s }] } }" "$2"
}
# expect_report <label> <state> <dest> <mode> <config> <globs>
expect_report() {
	check "rule: $2 $3
mode: $4
config: $5
lines:
$(lines_for "$3" "$6")" "$OUT" "$1: stdout"
}

# perm_of <path> — the mode as ls prints it, without the mark ls adds for extended attributes.
perm_of() { ls -ld "$1" | cut -c1-10; }
STRIPPED="$T/stripped.mjs"
grep -v "^[ $TAB]*//" "$RULE" >"$STRIPPED"
check 1 "$([ "$(grep -c "^[ $TAB]*//" "$RULE")" -ge 1 ] && echo 1)" "the rule file holds a comment line to remove"

# =========================================================================
# Usage, exit 2
# =========================================================================
project usage
for args in "" "--project-root" "--project-root $T/usage --project-root $T/usage" \
	"--project-root $T/usage --dest" "--project-root $T/usage --dest a.mjs --dest b.mjs" \
	"--project-root $T/usage extra" "--help extra" "-h" "--project-root $T/missing" \
	"--check" "--check --check --project-root $T/usage" "--check --project-root $T/usage --dest a.mjs" \
	"--project-root $T/usage --check --dest a.mjs" "--check --project-root $T/missing"; do
	# shellcheck disable=SC2086
	run_install $args
	expect_refusal "usage \"$args\"" 2 "install-rule.sh:"
done
check "" "$(ls -A "$T/usage")" "usage: nothing is written"

run_install --help
check 0 "$RC" "--help exits 0"
check_contains "Usage:" "$OUT" "--help prints the usage"
for word in "rule: written" "rule: updated" "rule: unchanged" "mode:" "config:" "lines:" \
	"--check" "rule: current" "rule: stale" "rule: absent" "another name" \
	"another base name" "outside the project root's" "nearest existing parent" "a FIFO, a device" \
	"not opened" "not a copy of the rule" "pdex-agentic-comments" "read-only copy" \
	"0644" "no temp file"; do
	check_contains "$word" "$OUT" "--help names '$word'"
done

# =========================================================================
# Refused dest, exit 3: nothing written
# =========================================================================
project refused
mkdir -p "$T/refused/folder/agentic-comments.mjs" "$T/refused/link"
printf 'target\n' >"$T/target.mjs"
ln -s "$T/target.mjs" "$T/refused/link/agentic-comments.mjs"
printf 'export default [];\n' >"$T/refused/eslint.config.mjs"
while IFS='|' read -r dest needle; do
	run_install --project-root "$T/refused" --dest "$dest"
	expect_refusal "dest \"$dest\"" 3 "$needle"
done <<EOF
/abs/agentic-comments.mjs|is an absolute path
../agentic-comments.mjs|holds a .. segment
eslint/../agentic-comments.mjs|holds a .. segment
eslint/..|holds a .. segment
rule.mjs|base name is not agentic-comments.mjs
eslint/rule.mjs|base name is not agentic-comments.mjs
eslint.config.mjs|base name is not agentic-comments.mjs
agentic-comments.js|base name is not agentic-comments.mjs
agentic-comments.mjs.txt|base name is not agentic-comments.mjs
eslint/agentic-comments.mjs/|base name is not agentic-comments.mjs
|base name is not agentic-comments.mjs
folder/agentic-comments.mjs|is not a regular file
link/agentic-comments.mjs|is a symbolic link
EOF
check "export default [];" "$(cat "$T/refused/eslint.config.mjs")" "refused dest: the lint config is not replaced"
# A character outside A-Za-z0-9._/- could break the printed import line.
NL='
'
for dest in "lint rules/agentic.mjs" "it's.mjs" 'a\b.mjs' "a${NL}b.mjs" 'a$b.mjs' "é.mjs" "a${TAB}b.mjs"; do
	run_install --project-root "$T/refused" --dest "$dest"
	expect_refusal "dest \"$dest\"" 3 "a character outside A-Za-z0-9._/-"
done
check "eslint.config.mjs
folder
link" "$(ls -A "$T/refused")" "refused dest: nothing is written in the project"
check "agentic-comments.mjs" "$(ls -A "$T/refused/folder")" "refused dest: no temp file beside the folder"
check "" "$(ls -A "$T/refused/folder/agentic-comments.mjs")" "refused dest: the folder stays empty"
check "target" "$(cat "$T/target.mjs")" "refused dest: the link's target is not written"
check 1 "$([ -L "$T/refused/link/agentic-comments.mjs" ] && echo 1)" "refused dest: the link stays a link"

# why: the guard opens a writer, so a script that opens the FIFO to read ends instead of hanging
project fifo
mkdir -p "$T/fifo/eslint"
mkfifo "$T/fifo/$DEST"
(sleep 5 && : >"$T/fifo/$DEST") >/dev/null 2>&1 &
guard=$!
run_install --project-root "$T/fifo"
kill "$guard" 2>/dev/null
wait "$guard" 2>/dev/null
expect_refusal "a FIFO at the dest" 3 "is not a regular file"
check 1 "$([ -p "$T/fifo/$DEST" ] && echo 1)" "a FIFO at the dest: it stays a FIFO"
check "agentic-comments.mjs" "$(ls -A "$T/fifo/eslint")" "a FIFO at the dest: no temp file is left"

project foreign
mkdir -p "$T/foreign/eslint"
printf 'export default [];\n' >"$T/foreign/$DEST"
run_install --project-root "$T/foreign"
expect_refusal "a file that is no copy of the rule" 3 "is not a copy of the rule"
check "export default [];" "$(cat "$T/foreign/$DEST")" "a file that is no copy of the rule: it is not replaced"
check "agentic-comments.mjs" "$(ls -A "$T/foreign/eslint")" "a file that is no copy of the rule: no temp file is left"

mkdir -p "$T/outside"
project linked-out
ln -s "$T/outside" "$T/linked-out/eslint"
ln -s .. "$T/linked-out/up"
ln -s "$T/nowhere" "$T/linked-out/dangling"
for dest in "$DEST" up/agentic-comments.mjs eslint/new/agentic-comments.mjs up/new/agentic-comments.mjs; do
	run_install --project-root "$T/linked-out" --dest "$dest"
	expect_refusal "dest \"$dest\" through a link out of the root" 3 "outside the project root"
done
run_install --project-root "$T/linked-out" --dest dangling/agentic-comments.mjs
expect_refusal "dest through a dangling link" 3 "install-rule.sh:"
check "" "$(ls -A "$T/outside")" "a link out of the root: nothing is written outside"
check "" "$(ls -A "$T" | grep -x -e agentic-comments.mjs -e new -e nowhere)" "a link out of the root: nothing is written above it"
check "dangling
eslint
up" "$(ls -A "$T/linked-out")" "a link out of the root: nothing is written in the project"

project real-root
mkdir -p "$T/real-root/src"
ln -s src "$T/real-root/inner"
ln -s real-root "$T/root-link"
run_install --project-root "$T/root-link" --dest inner/lint/agentic-comments.mjs
check 0 "$RC" "a linked root and a link inside it: exits 0"
check 1 "$(cmp -s "$STRIPPED" "$T/real-root/src/lint/agentic-comments.mjs" && echo 1)" "a linked root and a link inside it: the file is written there"

# =========================================================================
# Failed write, exit 3: the old file as it was
# =========================================================================
project blocked
printf 'a file\n' >"$T/blocked/eslint"
run_install --project-root "$T/blocked"
expect_refusal "a file where the folder goes" 3 "install-rule.sh:"
check "a file" "$(cat "$T/blocked/eslint")" "a file where the folder goes: it is not changed"

project readonly
mkdir -p "$T/readonly/eslint"
printf 'old pdex-agentic-comments\n' >"$T/readonly/$DEST"
chmod 555 "$T/readonly/eslint"
if [ -w "$T/readonly/eslint" ]; then
	echo "skipped: a folder the script cannot write (this user writes a read-only folder)"
else
	run_install --project-root "$T/readonly"
	expect_refusal "a folder the script cannot write" 3 "install-rule.sh:"
	check "old pdex-agentic-comments" "$(cat "$T/readonly/$DEST")" "a failed write: the old file as it was"
	check "agentic-comments.mjs" "$(ls -A "$T/readonly/eslint")" "a failed write: no temp file is left"
fi
chmod 755 "$T/readonly/eslint"

# fail_with <tool> <label> <stderr needle> — runs the script with a <tool> on PATH that always fails.
fail_with() {
	mkdir -p "$T/bin-$1"
	printf '#!/bin/sh\nexit 1\n' >"$T/bin-$1/$1"
	chmod 755 "$T/bin-$1/$1"
	project "fail-$1"
	mkdir -p "$T/fail-$1/eslint"
	printf 'old pdex-agentic-comments\n' >"$T/fail-$1/$DEST"
	OUT=$(PATH="$T/bin-$1:$PATH" sh "$SCRIPT" --project-root "$T/fail-$1" 2>"$T/.err")
	RC=$?
	ERR=$(cat "$T/.err")
	rm -f "$T/.err"
	expect_refusal "$2" 3 "$3"
	check "old pdex-agentic-comments" "$(cat "$T/fail-$1/$DEST")" "$2: the old file as it was"
	check "agentic-comments.mjs" "$(ls -A "$T/fail-$1/eslint")" "$2: no temp file is left"
}
fail_with mv "a failed rename" "cannot replace"
fail_with chmod "a failed mode change" "cannot set the mode"
fail_with sed "a failed write of the temp file" "cannot write the temp file"

# =========================================================================
# written, unchanged, updated
# =========================================================================
project plain
run_install --project-root "$T/plain"
check 0 "$RC" "no config: exits 0"
check "" "$ERR" "no config: stderr is empty"
expect_report "no config" written "$DEST" none none "[]"
check 1 "$(cmp -s "$STRIPPED" "$T/plain/$DEST" && echo 1)" "the written file is the rule file without its comment lines"
check "$DEST" "$(cd "$T/plain" && find . -type f | sed 's|^\./||')" "the rule file is the one file written"

run_install --project-root "$T/plain"
check 0 "$RC" "second run: exits 0"
expect_report "second run" unchanged "$DEST" none none "[]"

printf 'edited\n' >>"$T/plain/$DEST"
chmod 600 "$T/plain/$DEST"
run_install --project-root "$T/plain"
check 0 "$RC" "a copy that differs: exits 0"
expect_report "a copy that differs" updated "$DEST" none none "[]"
check 1 "$(cmp -s "$STRIPPED" "$T/plain/$DEST" && echo 1)" "a copy that differs: it is the rule file again"
check "eslint/agentic-comments.mjs" "$(cd "$T/plain" && find . -type f | sed 's|^\./||')" "a copy that differs: no temp file is left"
check "-rw-------" "$(perm_of "$T/plain/$DEST")" "a copy that differs: its mode is kept"

printf 'edited\n' >>"$T/plain/$DEST"
chmod 444 "$T/plain/$DEST"
run_install --project-root "$T/plain"
check 0 "$RC" "a read-only copy that differs: exits 0"
expect_report "a read-only copy that differs" updated "$DEST" none none "[]"
check 1 "$(cmp -s "$STRIPPED" "$T/plain/$DEST" && echo 1)" "a read-only copy that differs: it is the rule file again"
check "-r--r--r--" "$(perm_of "$T/plain/$DEST")" "a read-only copy that differs: its mode is kept"
check "eslint/agentic-comments.mjs" "$(cd "$T/plain" && find . -type f | sed 's|^\./||')" "a read-only copy that differs: no temp file is left"
chmod 644 "$T/plain/$DEST"

project umask
mkdir -p "$T/umask/eslint"
OUT=$(umask 0277 && sh "$SCRIPT" --project-root "$T/umask" 2>/dev/null)
check 0 "$?" "a new copy under umask 0277: exits 0"
check "-rw-r--r--" "$(perm_of "$T/umask/$DEST")" "a new copy under umask 0277: its mode is 0644"

project "with space"
run_install --project-root "$T/with space" --dest "lint-rules/agentic-comments.mjs"
check 0 "$RC" "a root with a space: exits 0"
expect_report "a root with a space" written "lint-rules/agentic-comments.mjs" none none "[]"
check 1 "$(cmp -s "$STRIPPED" "$T/with space/lint-rules/agentic-comments.mjs" && echo 1)" "a root with a space: the file is written there"

project relative
OUT=$(cd "$T" && sh "$SCRIPT" --project-root relative --dest agentic-comments.mjs 2>&1)
RC=$?
check 0 "$RC" "a relative root: exits 0"
expect_report "a relative root" written agentic-comments.mjs none none "[]"
check 1 "$([ -f "$T/relative/agentic-comments.mjs" ] && echo 1)" "a relative root: the file is written in it"

# =========================================================================
# mode: and the globs
# =========================================================================
project agentic '{"comments": {"style": "agentic", "publicEntries": ["src/index.ts", "lib/**"]}}'
run_install --project-root "$T/agentic"
check 0 "$RC" "agentic: exits 0"
expect_report "agentic" written "$DEST" agentic none '["src/index.ts","lib/**"]'

project agentic-bare '{"comments": {"style": "agentic"}}'
run_install --project-root "$T/agentic-bare"
check 0 "$RC" "agentic with no publicEntries: exits 0"
expect_report "agentic with no publicEntries" written "$DEST" agentic none "[]"

project default '{"comments": {"style": "default", "publicEntries": ["src/index.ts"]}}'
run_install --project-root "$T/default"
check 0 "$RC" "default: exits 0"
expect_report "default" written "$DEST" default none "[]"

project no-comments '{}'
run_install --project-root "$T/no-comments"
check 0 "$RC" "a config with no comments field: exits 0"
expect_report "a config with no comments field" written "$DEST" default none "[]"

project invalid '{"comments": {"style": "terse"}}'
run_install --project-root "$T/invalid"
check 4 "$RC" "invalid comments: exits 4"
expect_report "invalid comments" written "$DEST" invalid none "[]"
check_contains "install-rule.sh:" "$ERR" "invalid comments: stderr names the fault"
check 1 "$(cmp -s "$STRIPPED" "$T/invalid/$DEST" && echo 1)" "invalid comments: the rule file is still written"
# expect_one_lookup_line <label> <the lookup's reason> — exit 4's stderr is one line that passes the reason on.
expect_one_lookup_line() {
	check 1 "$(printf '%s\n' "$ERR" | grep -c .)" "$1: one stderr line"
	check_contains "install-rule.sh: the config lookup failed, so publicEntries is []: " "$ERR" "$1: stderr says the lookup failed"
	check_contains "$2" "$ERR" "$1: stderr passes on the lookup's reason"
}
expect_one_lookup_line "invalid comments" "comments: invalid, comments in $T/invalid/$CONFIG: style is not default, agentic or null"

project not-json '{"comments": '
run_install --project-root "$T/not-json"
check 4 "$RC" "a config that is not JSON: exits 4"
expect_report "a config that is not JSON" written "$DEST" invalid none "[]"
expect_one_lookup_line "a config that is not JSON" "jq cannot parse $T/not-json/$CONFIG"

project tracker '{"comments": {"style": "agentic", "publicEntries": ["src/index.ts"]}, "docs": {"tracker": {"keyPattern": "("}}}'
run_install --project-root "$T/tracker"
check 4 "$RC" "a lookup that fails on another field: exits 4"
expect_report "a lookup that fails on another field" written "$DEST" agentic none "[]"
expect_one_lookup_line "a lookup that fails on another field" "tracker: invalid, docs.tracker in $T/tracker/$CONFIG"

project two-faults '{"comments": {"style": "terse"}, "docs": {"tracker": {"keyPattern": "("}}}'
run_install --project-root "$T/two-faults"
check 4 "$RC" "a lookup with two faults: exits 4"
expect_one_lookup_line "a lookup with two faults" "tracker: invalid, docs.tracker in $T/two-faults/$CONFIG: read is missing; comments: invalid, comments in $T/two-faults/$CONFIG: style is not default, agentic or null"

# =========================================================================
# config:
# =========================================================================
project eslint-js
printf 'export default [];\n' >"$T/eslint-js/eslint.config.js"
run_install --project-root "$T/eslint-js"
expect_report "eslint.config.js" written "$DEST" none eslint.config.js "[]"
check "export default [];" "$(cat "$T/eslint-js/eslint.config.js")" "the lint config is not edited"

project eslint-ts
printf 'export default [];\n' >"$T/eslint-ts/eslint.config.ts"
printf 'export default [];\n' >"$T/eslint-ts/eslint.config.mts"
run_install --project-root "$T/eslint-ts"
expect_report "eslint.config.ts and .mts" written "$DEST" none eslint.config.ts "[]"

project eslint-all
for ext in cts mts ts cjs mjs js; do printf 'export default [];\n' >"$T/eslint-all/eslint.config.$ext"; done
run_install --project-root "$T/eslint-all"
expect_report "every eslint.config name" written "$DEST" none eslint.config.js "[]"

project eslint-other
mkdir -p "$T/eslint-other/eslint.config.js"
printf '{}\n' >"$T/eslint-other/eslint.config.json"
printf '{}\n' >"$T/eslint-other/.eslintrc.js"
run_install --project-root "$T/eslint-other"
expect_report "no eslint.config file" written "$DEST" none none "[]"

# =========================================================================
# --check: current, stale, absent; writes nothing
# =========================================================================
STAMP=$(sed -n "1s/^const VERSION = '\(.*\)';\$/\1/p" "$RULE")
check 1 "$([ -n "$STAMP" ] && echo 1)" "the rule file's line 1 is its VERSION stamp"
# listing <dir> — every path under the folder with its cksum, to show that nothing changed.
listing() { (cd "$1" && find . -name .git -prune -o -print | sort | while IFS= read -r p; do
	if [ -f "$p" ]; then printf '%s %s\n' "$p" "$(cksum <"$p")"; else printf '%s\n' "$p"; fi
done); }
# expect_check <label> <dir> <stdout>
expect_check() {
	before=$(listing "$2")
	run_install --check --project-root "$2"
	check 0 "$RC" "$1: exits 0"
	check "$3" "$OUT" "$1: stdout"
	check "" "$ERR" "$1: stderr is empty"
	check "$before" "$(listing "$2")" "$1: nothing is written"
}

project check-absent
expect_check "no copy, no git" "$T/check-absent" "rule: absent"

project check-current
sh "$SCRIPT" --project-root "$T/check-current" >/dev/null 2>&1
expect_check "a current copy, no git" "$T/check-current" "rule: current $DEST"

project check-older
mkdir -p "$T/check-older/eslint"
sed "1s/.*/const VERSION = '0.1.0';/" "$STRIPPED" >"$T/check-older/$DEST"
expect_check "a copy with an older VERSION, no git" "$T/check-older" "rule: stale $DEST 0.1.0 $STAMP"

project check-unstamped
mkdir -p "$T/check-unstamped/eslint"
sed 1d "$STRIPPED" >"$T/check-unstamped/$DEST"
expect_check "a copy with no VERSION line, no git" "$T/check-unstamped" "rule: stale $DEST unknown $STAMP"

project check-elsewhere
mkdir -p "$T/check-elsewhere/lint"
cp "$STRIPPED" "$T/check-elsewhere/lint/agentic-comments.mjs"
expect_check "a copy at another path, no git" "$T/check-elsewhere" "rule: absent"

project check-git
mkdir -p "$T/check-git/a" "$T/check-git/b c" "$T/check-git/d" "$T/check-git/eslint"
cp "$STRIPPED" "$T/check-git/a/agentic-comments.mjs"
sed "1s/.*/const VERSION = '0.2.0';/" "$STRIPPED" >"$T/check-git/b c/agentic-comments.mjs"
cp "$STRIPPED" "$T/check-git/d/x-agentic-comments.mjs"
ln -s ../a/agentic-comments.mjs "$T/check-git/d/agentic-comments.mjs"
cp "$STRIPPED" "$T/check-git/$DEST"
git init -q "$T/check-git" 2>/dev/null
git -C "$T/check-git" add a "b c" d
expect_check "two tracked copies, a link, a near name and an untracked copy" "$T/check-git" \
	"rule: current a/agentic-comments.mjs
rule: stale b c/agentic-comments.mjs 0.2.0 $STAMP"

project check-git-renamed
mkdir -p "$T/check-git-renamed/lib"
cp "$STRIPPED" "$T/check-git-renamed/lib/rules.mjs"
git init -q "$T/check-git-renamed" 2>/dev/null
git -C "$T/check-git-renamed" add lib
expect_check "a tracked copy under another name" "$T/check-git-renamed" "rule: absent"

project check-git-untracked
sh "$SCRIPT" --project-root "$T/check-git-untracked" >/dev/null 2>&1
git init -q "$T/check-git-untracked" 2>/dev/null
expect_check "an untracked copy at the default dest in a git repository" "$T/check-git-untracked" "rule: absent"

mkdir -p "$T/lone"
cp "$SCRIPT" "$T/lone/install-rule.sh"
OUT=$(sh "$T/lone/install-rule.sh" --check --project-root "$T/check-absent" 2>"$T/.err")
RC=$?
ERR=$(cat "$T/.err")
rm -f "$T/.err"
expect_refusal "--check with no rule file in the plugin" 3 "missing:"

# A rule larger than a pipe holds, compared with a copy that differs on line 1, under SIGPIPE
# ignored as on a GitHub runner: the comparison must not leave the writer a closed pipe.
BIG="$T/big/tools/eslint/install-rule.sh"
mkdir -p "$T/big/tools/eslint"
ln -s "$PLUGIN/skills" "$T/big/skills"
cp "$SCRIPT" "$BIG"
awk 'BEGIN { for (i = 0; i < 20000; i++) printf "export const filler%d = %d;\n", i, i }' \
	>"$T/big/tools/eslint/agentic-comments.mjs"
for mode in check write; do
	project "big-$mode"
	mkdir -p "$T/big-$mode/eslint"
	printf 'const VERSION = %s;\n// pdex-agentic-comments\n' "'0.0.1'" >"$T/big-$mode/$DEST"
	if [ "$mode" = check ]; then
		OUT=$(sh -c "trap '' PIPE; exec sh \"\$@\"" sh "$BIG" --check --project-root "$T/big-$mode" 2>"$T/.err")
	else
		OUT=$(sh -c "trap '' PIPE; exec sh \"\$@\"" sh "$BIG" --project-root "$T/big-$mode" 2>"$T/.err")
	fi
	RC=$?
	ERR=$(cat "$T/.err")
	rm -f "$T/.err"
	check 0 "$RC" "a large rule, SIGPIPE ignored, $mode: exits 0"
	check "" "$ERR" "a large rule, SIGPIPE ignored, $mode: stderr is empty"
	[ "$mode" = check ] && check "rule: stale $DEST 0.0.1 unknown" "$OUT" "a large rule, SIGPIPE ignored, check: stdout"
done

report_and_exit
