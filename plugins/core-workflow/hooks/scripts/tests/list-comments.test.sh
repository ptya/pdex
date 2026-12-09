#!/bin/sh
# Regression tests for skills/comment-audit/scripts/list-comments.sh — every exit and state of its
# interface, the row format and order, the default mode's noise test, that it writes nothing, and
# that in agentic mode its rows for a file are the blocks comment-style-reminder.sh names on a Write
# of the same text.
# Run directly: sh hooks/scripts/tests/list-comments.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

PLUGIN="$(cd ../../.. && pwd)"
SCRIPT="$PLUGIN/skills/comment-audit/scripts/list-comments.sh"
HOOK="$PLUGIN/hooks/scripts/comment-style-reminder.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/list-comments-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT INT TERM
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset CORE_WORKFLOW_SCOPE_FILES
TAB=$(printf '\t')
mkdir -p "$T/tmp"

# run_list <arg>… — the script with TMPDIR pointed at an empty folder; OUT, RC, ERR.
run_list() {
	OUT=$(TMPDIR="$T/tmp" sh "$SCRIPT" "$@" 2>"$T/.err")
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
# new_repo <dir> — an empty git repository.
new_repo() {
	mkdir -p "$1"
	git -C "$1" init -q
}
commit_all() {
	git -C "$1" add -A
	git -C "$1" -c user.name=t -c user.email=t@localhost commit -q -m fixture
}
put() { # put <file> <text> — text as written, a line break after it
	mkdir -p "$(dirname "$1")"
	printf '%s\n' "$2" >"$1"
}

# =========================================================================
# Usage, exit 2
# =========================================================================
new_repo "$T/plain"
for args in "" "--project-root" "--root $T/plain" "--project-root $T/plain extra" \
	"--project-root $T/plain --project-root $T/plain" "--help extra" "-h"; do
	# shellcheck disable=SC2086
	run_list $args
	expect_refusal "usage \"$args\"" 2 "list-comments.sh:"
done
for args in "--all" "--project-root $T/plain --all --all" "--all=1 --project-root $T/plain" "--help --all"; do
	# shellcheck disable=SC2086
	run_list $args
	expect_refusal "usage \"$args\"" 2 "list-comments.sh:"
done
run_list --project-root "$T/no-such-dir"
expect_refusal "a project root that is no folder" 2 "no folder"
put "$T/afile" "x"
run_list --project-root "$T/afile"
expect_refusal "a project root that is a file" 2 "no folder"

run_list --help
check 0 "$RC" "--help: exits 0"
check "" "$ERR" "--help: stderr is empty"
for needle in "Usage:" "--project-root <dir>" "Writes nothing" "<path>:<first line of the block><TAB><kind>" \
	"doc" "multi-line" "trailing" "line" "agentic" "default" "git ls-files" "node_modules" "dist" \
	"comment-forms.awk" "comments.jq" "Exit | Meaning" "--project-root <dir> [--all]" "--all given twice" "agentic --all"; do
	check_contains "$needle" "$OUT" "--help names: $needle"
done
for code in 0 2 3 4 5; do
	check_contains "  $code    " "$OUT" "--help's exit table holds $code"
done

# =========================================================================
# Not a git work tree, exit 3
# =========================================================================
mkdir -p "$T/nogit/src"
put "$T/nogit/src/a.ts" "// plain words here"
run_list --project-root "$T/nogit"
expect_refusal "not a git work tree" 3 "not a git work tree"
run_list --project-root "$T/plain/.git"
expect_refusal "the .git folder of a repository" 3 "not a git work tree"

# =========================================================================
# The comments field, exit 4
# =========================================================================
new_repo "$T/bad"
put "$T/bad/a.ts" "// plain words here"
put "$T/bad/.claude/workflow.config.json" '{"comments":{"style":"bogus"}}'
commit_all "$T/bad"
run_list --project-root "$T/bad"
expect_refusal "an invalid comments field" 4 "style is not default, agentic or null"
put "$T/bad/.claude/workflow.config.json" '{"comments":{"style":"agentic","extra":1}}'
run_list --project-root "$T/bad"
expect_refusal "an unknown key in comments" 4 'unknown key "extra"'
put "$T/bad/.claude/workflow.config.json" '{"comments":'
run_list --project-root "$T/bad"
expect_refusal "a config that is not JSON" 4 "not JSON"
put "$T/bad/.claude/workflow.config.json" '{} {}'
run_list --project-root "$T/bad"
expect_refusal "a config of two JSON values" 4 "not one JSON value"

# =========================================================================
# A missing file or tool, exit 5
# =========================================================================
# copy_plugin <dir> <file left out> — the script, the init scripts and comment-forms.awk.
copy_plugin() {
	mkdir -p "$1/skills/comment-audit/scripts" "$1/skills/init/scripts" "$1/hooks/scripts"
	cp "$SCRIPT" "$1/skills/comment-audit/scripts/"
	cp "$PLUGIN"/skills/init/scripts/* "$1/skills/init/scripts/"
	cp "$PLUGIN/hooks/scripts/comment-forms.awk" "$1/hooks/scripts/"
	[ -z "$2" ] || rm -f "$1/$2"
}
new_repo "$T/ok"
put "$T/ok/a.ts" "// plain words here"
commit_all "$T/ok"
for left in hooks/scripts/comment-forms.awk skills/init/scripts/comments.jq skills/init/scripts/resolve-config.sh; do
	copy_plugin "$T/copy-${left##*/}" "$left"
	OUT=$(sh "$T/copy-${left##*/}/skills/comment-audit/scripts/list-comments.sh" --project-root "$T/ok" 2>"$T/.err")
	RC=$?
	ERR=$(cat "$T/.err")
	expect_refusal "without ${left##*/}" 5 "missing:"
done
copy_plugin "$T/copy-full" ""
OUT=$(sh "$T/copy-full/skills/comment-audit/scripts/list-comments.sh" --project-root "$T/ok" 2>"$T/.err")
check "a.ts:1${TAB}line" "$OUT" "a full copy of the plugin lists"

# A PATH with sh, git and awk but no jq: a config needs jq, no config does not.
NOJQ="$T/nojq-bin"
mkdir -p "$NOJQ"
for tool in sh git awk cat dirname basename; do
	real=$(command -v "$tool") && ln -s "$real" "$NOJQ/$tool"
done
OUT=$(PATH="$NOJQ" sh "$SCRIPT" --project-root "$T/ok" 2>"$T/.err")
RC=$?
ERR=$(cat "$T/.err")
check 0 "$RC" "no jq, no config: exits 0"
check "a.ts:1${TAB}line" "$OUT" "no jq, no config: lists in default mode"
put "$T/ok/.claude/workflow.config.json" '{}'
OUT=$(PATH="$NOJQ" sh "$SCRIPT" --project-root "$T/ok" 2>"$T/.err")
RC=$?
ERR=$(cat "$T/.err")
expect_refusal "no jq, a config" 5 "jq is not installed"
rm -rf "$T/ok/.claude"

# =========================================================================
# Default mode: rows, kinds, order, the noise test
# =========================================================================
new_repo "$T/def"
put "$T/def/b.ts" "// plain words here
x = 1
retries = 3; // bumped after the flake

/**
 * Reconnect strategy.
 */
export function f() {}
/** One line doc. */
x()
// first of two
// second of two
y()
/* plain block */
z()
// eslint-disable-next-line no-console
// the logger needs stdout
log()"
put "$T/def/a.sh" "#!/bin/sh
x=1 # trailing words
# hash words"
put "$T/def/noise.ts" "// eslint-disable-next-line no-console
x()
// ---------- Setup ----------
y()
// ====== Config ======
z()
// !!??::
w()
//
v()
// @ts-ignore
u()
/* prettier-ignore */
t()"
put "$T/def/shebang.sh" "#!/bin/sh
x=1"
put "$T/def/README.md" "# a heading, no code comment"
put "$T/def/data.json" "{}"
put "$T/def/node_modules/m.ts" "// vendored words"
put "$T/def/pkg/dist/d.js" "// built words"
put "$T/def/sub dir/c.py" "x = 1  # python words"
commit_all "$T/def"
put "$T/def/untracked.ts" "// untracked words"
touch "$T/stamp"
sleep 1
run_list --project-root "$T/def"
check 0 "$RC" "default mode: exits 0"
check "" "$ERR" "default mode: stderr is empty"
check "a.sh:2${TAB}trailing
a.sh:3${TAB}line
b.ts:1${TAB}line
b.ts:3${TAB}trailing
b.ts:5${TAB}doc
b.ts:9${TAB}doc
b.ts:11${TAB}multi-line
b.ts:14${TAB}line
b.ts:16${TAB}multi-line
sub dir/c.py:1${TAB}trailing" "$OUT" "default mode: the rows, in path then line order"
bad_rows=$(printf '%s\n' "$OUT" | grep -cvE "^[^$TAB]+:[0-9]+$TAB(doc|multi-line|trailing|line)\$")
check 0 "$bad_rows" "default mode: every row is <path>:<line><TAB><kind>"
check_absent "noise.ts" "$OUT" "default mode: directives, separators, punctuation and empty comments are noise"
check_absent "shebang.sh" "$OUT" "default mode: a shebang alone is noise"
check_absent "node_modules" "$OUT" "default mode: a node_modules path is excluded"
check_absent "dist" "$OUT" "default mode: a dist path is excluded"
check_absent "untracked" "$OUT" "default mode: an untracked file is not listed"
check_absent "README" "$OUT" "default mode: markdown has no comment family"
check_absent "data.json" "$OUT" "default mode: json has no comment family"
check "" "$(find "$T/def" -newer "$T/stamp" | head -5)" "default mode: the run writes nothing in the project"
check "" "$(ls -A "$T/tmp")" "default mode: the run writes nothing in TMPDIR"
DEF_OUT=$OUT
run_list --project-root "$T/def" --all
check 0 "$RC" "default mode, --all: exits 0"
check "" "$ERR" "default mode, --all: stderr is empty"
check "$DEF_OUT" "$OUT" "default mode, --all: the same rows as without it"
run_list --all --project-root "$T/def"
check "$DEF_OUT" "$OUT" "default mode, --all first: the same rows as without it"

# A shebang is no comment: the block under it starts on line 2.
new_repo "$T/she"
put "$T/she/s.sh" "#!/bin/sh
# a real note here
x=1"
commit_all "$T/she"
run_list --project-root "$T/she"
check "s.sh:2${TAB}line" "$OUT" "default mode: a note under a shebang is its own block"

# A #! line below line 1 is a comment line in default mode and no comment in agentic mode.
put "$T/she/m.sh" "echo a
# note one
#! special marker
# note two
echo b"
commit_all "$T/she"
run_list --project-root "$T/she"
check "m.sh:2${TAB}multi-line
s.sh:2${TAB}line" "$OUT" "default mode: a #! line below line 1 stays inside its block"
put "$T/she/.claude/workflow.config.json" '{"comments":{"style":"agentic"}}'
run_list --all --project-root "$T/she"
check "m.sh:2${TAB}line
m.sh:4${TAB}line
s.sh:2${TAB}line" "$OUT" "agentic mode, --all: a #! line below line 1 still splits the block"

# Order: byte order of the path, not the order of creation, and line order inside a file.
new_repo "$T/ord"
put "$T/ord/b/x.ts" "// b slash words"
put "$T/ord/b.x.ts" "// b dot words"
put "$T/ord/B.ts" "// upper words"
put "$T/ord/a.ts" "// a nine words
x()
x()
x()
x()
x()
x()
x()
// a nine words, line 9
x()
// a ten words"
commit_all "$T/ord"
run_list --project-root "$T/ord"
check "B.ts:1${TAB}line
a.ts:1${TAB}line
a.ts:9${TAB}line
a.ts:11${TAB}line
b.x.ts:1${TAB}line
b/x.ts:1${TAB}line" "$OUT" "order: byte order of the path, then line number"

# A path git quotes is printed in git's quotes and read by its real name.
new_repo "$T/quoted"
put "$T/quoted/q\"t.ts" "// quoted path words"
put "$T/quoted/tab${TAB}x.ts" "// tab path words"
commit_all "$T/quoted"
run_list --project-root "$T/quoted"
check "\"q\\\"t.ts\":1${TAB}line
\"tab\\tx.ts\":1${TAB}line" "$OUT" "a quoted path: printed as git quotes it, its file read"

# A project root below the repository's top: paths relative to that root, files above it absent.
put "$T/def/sub dir/deeper/e.ts" "// deeper words"
commit_all "$T/def"
run_list --project-root "$T/def/sub dir"
check "c.py:1${TAB}trailing
deeper/e.ts:1${TAB}line" "$OUT" "a project root below the top: paths relative to it"

# The personal config is the config when it is the only one.
new_repo "$T/pers"
put "$T/pers/a.ts" "// why: a reason here
// plain words here"
put "$T/pers/.claude/workflow.config.local.json" '{"comments":{"style":"agentic"}}'
commit_all "$T/pers"
run_list --project-root "$T/pers"
check 0 "$RC" "a personal config: exits 0"
check "a.ts:1${TAB}multi-line" "$OUT" "a personal config: agentic mode read from it"

# =========================================================================
# Agentic mode, and its agreement with the hook
# =========================================================================
AG="$T/ag"
new_repo "$AG"
put "$AG/.claude/workflow.config.json" '{"comments":{"style":"agentic","publicEntries":["src/*.ts","bin/*.sh"]}}'
# Each form, fitting.
put "$AG/src/fits.ts" "// why: the cache is per process
x = 1
retries = 3; // why: the broker drops the first try
/* why: the lock order matters */
x()
{/* why: the wrapper keeps the focus */}
<div/>
// eslint-disable-next-line no-console -- the logger writes stdout
log()
// @ts-expect-error the upstream types lag
/** Opens a session. */
export function open() {}
code(); /* why: lock */"
# Each kind, refused; a doc comment fits in src/, not in lib/.
put "$AG/src/index.ts" "// plain words here
x = 1
retries = 3; // bumped after the flake
/**
 * Reconnect strategy.
 */
export function f() {}
/** Opens a session. */
const open = 1
/** Closes a session. */
export function close() {}
// why: one reason
// why: two reasons
x()
/* plain note */ check(a)
// eslint-disable
x()
// ---------- Setup ----------
y()
/* why: x */ code(); // note
// eslint-disable-next-line
z()"
put "$AG/lib/other.ts" "/** Opens a session. */
export function open() {}
x = 1 // why: a reason
// Why: capital
y()"
# CRLF lines: fitting forms stay fitting, a trailing block comment is seen.
printf '// why: the cache\r\nx = 1\r\ncode(); /* plain note words */\r\n// plain crlf words\r\ny()\r\n/** Doc. */\r\nexport const d = 1\r\n' >"$AG/src/crlf.ts"
# The hash family.
put "$AG/bin/run.sh" "#!/bin/sh
# why: the image has no bash
# shellcheck disable=SC2086
x=1 # plain trailing words
# Starts the server.
export PORT=1
p='C:\\temp' # why: a windows path"
put "$AG/app.py" "x = f()  # type: ignore[assignment]
# plain python words
# why: the API rounds down
TTL = 3600  # an hour"
put "$AG/ci.yml" "on: push  # plain yaml words
# why: the runner is pinned
name: build"
put "$AG/f.tsx" "{/* layout wrapper */}
<div/>
{/* why: the wrapper keeps the focus ring */} <div/>"
put "$AG/node_modules/m.ts" "// vendored words"
put "$AG/dist/b.js" "// built words"
commit_all "$AG"
put "$AG/untracked.ts" "// untracked words"

touch "$T/stamp"
sleep 1
run_list --project-root "$AG"
check 0 "$RC" "agentic mode: exits 0"
check "" "$ERR" "agentic mode: stderr is empty"
AG_OUT=$OUT
bad_rows=$(printf '%s\n' "$AG_OUT" | grep -cvE "^[^$TAB]+:[0-9]+$TAB(doc|multi-line|trailing|line)\$")
check 0 "$bad_rows" "agentic mode: every row is <path>:<line><TAB><kind>"
check "" "$(printf '%s\n' "$AG_OUT" | grep '^src/fits.ts:')" "agentic mode: a file whose comments all fit has no row"
check "src/index.ts:1${TAB}line
src/index.ts:3${TAB}trailing
src/index.ts:4${TAB}doc
src/index.ts:8${TAB}doc
src/index.ts:12${TAB}multi-line
src/index.ts:15${TAB}line
src/index.ts:16${TAB}line
src/index.ts:18${TAB}line
src/index.ts:20${TAB}line
src/index.ts:21${TAB}line" "$(printf '%s\n' "$AG_OUT" | grep '^src/index.ts:')" \
	"agentic mode: each kind refused in a public entry, the doc above an export not listed"
check "lib/other.ts:1${TAB}doc
lib/other.ts:4${TAB}line" "$(printf '%s\n' "$AG_OUT" | grep '^lib/other.ts:')" \
	"agentic mode: a doc comment above an export outside the public entries is listed"
check "src/crlf.ts:3${TAB}trailing
src/crlf.ts:4${TAB}line" "$(printf '%s\n' "$AG_OUT" | grep '^src/crlf.ts:')" "agentic mode: CRLF lines"
check "bin/run.sh:4${TAB}trailing
bin/run.sh:5${TAB}line" "$(printf '%s\n' "$AG_OUT" | grep '^bin/run.sh:')" \
	"agentic mode: hash family, the shebang no comment, no doc form outside the c family"
check_absent "node_modules" "$AG_OUT" "agentic mode: a node_modules path is excluded"
check_absent "dist/" "$AG_OUT" "agentic mode: a dist path is excluded"
check_absent "untracked" "$AG_OUT" "agentic mode: an untracked file is not listed"
check "" "$(find "$AG" -newer "$T/stamp" | head -5)" "agentic mode: the run writes nothing in the project"
check "" "$(ls -A "$T/tmp")" "agentic mode: the run writes nothing in TMPDIR"

# hook_named <file> — the hook's Write of the file's text in the agentic project: one line per block
# it names, the block's first quoted line; "silent" when it names none.
hook_named() {
	j=$(jq -n --arg f "$AG/$1" --rawfile c "$AG/$1" '{tool_input:{file_path:$f,content:$c}}')
	m=$(printf '%s' "$j" | CLAUDE_PROJECT_DIR="$AG" sh "$HOOK" 2>/dev/null \
		| jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
	[ -n "$m" ] || { echo silent; return; }
	printf '%s\n' "$m" | awk '/^\[[0-9]+ lines?\]$/ { want = 1; next } want { sub(/^    /, ""); print; want = 0 }'
}
# list_named <file> — the listed rows' lines of the file, trimmed; "silent" for none.
list_named() {
	rows=$(printf '%s\n' "$AG_OUT" | awk -v p="$1:" 'index($0, p) == 1 { sub(/\t.*/, ""); print substr($0, length(p) + 1) }')
	[ -n "$rows" ] || { echo silent; return; }
	for r in $rows; do
		sed -n "${r}p" "$AG/$1" | tr -d '\r' | sed 's/^[[:space:]]*//'
	done
}
agree_files=0
for f in src/fits.ts src/index.ts lib/other.ts src/crlf.ts bin/run.sh app.py ci.yml f.tsx node_modules/m.ts dist/b.js; do
	h=$(hook_named "$f")
	l=$(list_named "$f")
	check "$(printf '%s\n' "$h" | grep -c .)" "$(printf '%s\n' "$l" | grep -c .)" "agreement, $f: as many rows as blocks the hook names"
	# Each listed line holds the first quoted line of the block the hook names in its place.
	ok=1
	i=0
	while IFS= read -r hq; do
		i=$((i + 1))
		lq=$(printf '%s\n' "$l" | sed -n "${i}p")
		hq=$(printf '%s' "$hq" | tr -d '\r')
		case "$lq" in *"$hq"*) ;; *) ok=0 ;; esac
	done <<EOF
$h
EOF
	check 1 "$ok" "agreement, $f: each row is the block the hook names in its place"
	agree_files=$((agree_files + 1))
done
check 10 "$agree_files" "agreement: ten files compared"
check silent "$(hook_named src/fits.ts)" "agreement: the hook is silent on the file of fitting forms"
check_contains "plain words here" "$(hook_named src/index.ts)" "agreement: the hook names the refused file's blocks"
check_contains "untracked words" "$(hook_named untracked.ts)" "agreement: the hook names the untracked file the list leaves out"

# =========================================================================
# --all in agentic mode: every block of the plain list and every other block that is not noise
# =========================================================================
touch "$T/stamp"
sleep 1
run_list --project-root "$AG" --all
check 0 "$RC" "--all, agentic mode: exits 0"
check "" "$ERR" "--all, agentic mode: stderr is empty"
ALL_OUT=$OUT
bad_rows=$(printf '%s\n' "$ALL_OUT" | grep -cvE "^[^$TAB]+:[0-9]+$TAB(doc|multi-line|trailing|line)\$")
check 0 "$bad_rows" "--all, agentic mode: every row is <path>:<line><TAB><kind>"
check "$(printf '%s\n' "$ALL_OUT" | LC_ALL=C sort -t: -k1,1 -k2,2n)" "$ALL_OUT" "--all, agentic mode: path then line order"
check "src/fits.ts:1${TAB}line
src/fits.ts:3${TAB}trailing
src/fits.ts:4${TAB}line
src/fits.ts:6${TAB}line
src/fits.ts:11${TAB}doc
src/fits.ts:13${TAB}trailing" "$(printf '%s\n' "$ALL_OUT" | grep '^src/fits.ts:')" \
	"--all, agentic mode: every fitting reason and doc comment is listed, no directive"
check "src/index.ts:1${TAB}line
src/index.ts:3${TAB}trailing
src/index.ts:4${TAB}doc
src/index.ts:8${TAB}doc
src/index.ts:10${TAB}doc
src/index.ts:12${TAB}multi-line
src/index.ts:15${TAB}line
src/index.ts:16${TAB}line
src/index.ts:18${TAB}line
src/index.ts:20${TAB}line
src/index.ts:21${TAB}line" "$(printf '%s\n' "$ALL_OUT" | grep '^src/index.ts:')" \
	"--all, agentic mode: the doc above an export listed, and the directives and the separator that fit no form"
check "bin/run.sh:2${TAB}line
bin/run.sh:4${TAB}trailing
bin/run.sh:5${TAB}line
bin/run.sh:7${TAB}trailing" "$(printf '%s\n' "$ALL_OUT" | grep '^bin/run.sh:')" \
	"--all, agentic mode: hash family, no shebang, no directive"
check "ci.yml:1${TAB}trailing
ci.yml:2${TAB}line" "$(printf '%s\n' "$ALL_OUT" | grep '^ci.yml:')" "--all, agentic mode: a fitting yaml reason is listed"
check "app.py:2${TAB}multi-line
app.py:4${TAB}trailing" "$(printf '%s\n' "$ALL_OUT" | grep '^app.py:')" "--all, agentic mode: a trailing directive is no row"
printf '%s\n' "$ALL_OUT" >"$T/all.rows"
missing=$(printf '%s\n' "$AG_OUT" | grep -cvxFf "$T/all.rows")
check 0 "$missing" "--all, agentic mode: every row of the plain list stands, same kind"
rm -f "$T/all.rows"
check 1 "$(printf '%s\n' "$AG_OUT" | grep -cxF "src/index.ts:21${TAB}line")" \
	"agentic mode: a bare eslint-disable-next-line is a row"
check 1 "$(printf '%s\n' "$ALL_OUT" | grep -cxF "src/index.ts:21${TAB}line")" \
	"--all, agentic mode: a bare eslint-disable-next-line is a row"
check 0 "$(printf '%s\n%s\n' "$AG_OUT" "$ALL_OUT" | grep -c -e "^src/fits\.ts:8$TAB" -e "^src/fits\.ts:10$TAB" -e "^bin/run\.sh:3$TAB" -e "^app\.py:1$TAB")" \
	"agentic mode, with --all and without: a directive that fits its form is no row"
check_absent "node_modules" "$ALL_OUT" "--all, agentic mode: a node_modules path is excluded"
check_absent "untracked" "$ALL_OUT" "--all, agentic mode: an untracked file is not listed"
check "" "$(find "$AG" -newer "$T/stamp" | head -5)" "--all, agentic mode: the run writes nothing in the project"
check "" "$(ls -A "$T/tmp")" "--all, agentic mode: the run writes nothing in TMPDIR"
run_list --project-root "$AG"
check "$AG_OUT" "$OUT" "agentic mode: without --all the rows of the first run"
# A block is noise only when every line of it is.
new_repo "$T/mix"
put "$T/mix/.claude/workflow.config.json" '{"comments":{"style":"agentic"}}'
put "$T/mix/a.ts" "// ----------
// words under a separator
x()
//
// words under an empty comment
y()
// ==========
z()
// ?!
w()"
commit_all "$T/mix"
run_list --project-root "$T/mix" --all
check "a.ts:1${TAB}multi-line
a.ts:4${TAB}multi-line
a.ts:7${TAB}line
a.ts:9${TAB}line" "$OUT" "--all, agentic mode: a noise block that fits no form is listed"
run_list --project-root "$T/mix"
check "a.ts:1${TAB}multi-line
a.ts:4${TAB}multi-line
a.ts:7${TAB}line
a.ts:9${TAB}line" "$OUT" "agentic mode: the same file without --all lists the same blocks"

# A block comment with code after it on its line is a row of its own.
new_repo "$T/mid"
put "$T/mid/a.ts" "f(/* plain note */ 1); // why: a reason
g(/* why: a reason */ 2);"
commit_all "$T/mid"
run_list --project-root "$T/mid"
check "a.ts:1${TAB}trailing
a.ts:1${TAB}trailing
a.ts:2${TAB}trailing" "$OUT" "default mode: a block comment with code after it is a row"
put "$T/mid/.claude/workflow.config.json" '{"comments":{"style":"agentic"}}'
run_list --project-root "$T/mid"
check "a.ts:1${TAB}trailing
a.ts:2${TAB}trailing" "$OUT" "agentic mode: a block comment with code after it fits no reason form"

# Every comment fits a form: an empty list, exit 0.
new_repo "$T/clean"
put "$T/clean/.claude/workflow.config.json" '{"comments":{"style":"agentic","publicEntries":[]}}'
put "$T/clean/a.ts" "// why: a reason here
x = 1 // why: another one
// @ts-ignore
y()"
commit_all "$T/clean"
run_list --project-root "$T/clean"
check 0 "$RC" "every comment fits: exits 0"
check "" "$OUT" "every comment fits: stdout is empty"
check "" "$ERR" "every comment fits: stderr is empty"
run_list --project-root "$T/clean" --all
check 0 "$RC" "every comment fits, --all: exits 0"
check "a.ts:1${TAB}line
a.ts:2${TAB}trailing" "$OUT" "every comment fits, --all: the reasons, not the directive"
# The same file in default mode lists the prose, not the directive.
put "$T/clean/.claude/workflow.config.json" '{"comments":{"style":"default"}}'
run_list --project-root "$T/clean"
check "a.ts:1${TAB}line
a.ts:2${TAB}trailing" "$OUT" "style default: the prose blocks, not the directive"
put "$T/clean/.claude/workflow.config.json" '{}'
run_list --project-root "$T/clean"
check "a.ts:1${TAB}line
a.ts:2${TAB}trailing" "$OUT" "no comments field: default mode"

# A tracked file that cannot be read is skipped; a project with no tracked file lists nothing.
rm -f "$T/clean/a.ts"
run_list --project-root "$T/clean"
check 0 "$RC" "a tracked file missing from the work tree: exits 0"
check "" "$OUT" "a tracked file missing from the work tree: no row"
new_repo "$T/empty"
run_list --project-root "$T/empty"
check 0 "$RC" "no tracked file: exits 0"
check "" "$OUT" "no tracked file: stdout is empty"

# =========================================================================
# Path handling: a relative start, CDPATH, a root named like an option
# =========================================================================
# run_in <dir> <command>… — the command run from <dir>; OUT, RC, ERR.
run_in() {
	d=$1
	shift
	OUT=$(cd "$d" && TMPDIR="$T/tmp" "$@" 2>"$T/.err")
	RC=$?
	ERR=$(cat "$T/.err")
	rm -f "$T/.err"
}
# expect_ok_rows <label> <rows> — exit 0, exactly these rows, an empty stderr.
expect_ok_rows() {
	check 0 "$RC" "$1: exits 0"
	check "$2" "$OUT" "$1: lists the right folder, rows only"
	check "" "$ERR" "$1: stderr is empty"
}
run_in "$PLUGIN" sh skills/comment-audit/scripts/list-comments.sh --project-root "$T/ok"
expect_ok_rows "started by a relative path" "a.ts:1${TAB}line"
run_in "$PLUGIN/skills/comment-audit/scripts" sh list-comments.sh --project-root "$T/ok"
expect_ok_rows "started by its bare name" "a.ts:1${TAB}line"

# CDPATH exported, a relative root: the root is the folder below the working directory.
new_repo "$T/cdp/ok"
put "$T/cdp/ok/decoy.ts" "// decoy words"
commit_all "$T/cdp/ok"
run_in "$T" env CDPATH="$T/cdp" sh "$SCRIPT" --project-root ok
expect_ok_rows "CDPATH and a relative root" "a.ts:1${TAB}line"

# A root whose name starts with -, and one named -.
for name in -dash -; do
	new_repo "$T/opt/$name"
	put "$T/opt/$name/a.ts" "// option root words"
	commit_all "$T/opt/$name"
	run_in "$T/opt" sh "$SCRIPT" --project-root "$name"
	expect_ok_rows "a root named $name" "a.ts:1${TAB}line"
done

# =========================================================================
# Entries: no regular file, a file the scan cannot read
# =========================================================================
# A symbolic link to a file, one to a folder and a submodule are skipped in silence; an unreadable
# file and one the scan stops on are skipped with one stderr line each, and the list goes on.
EN="$T/entries"
new_repo "$EN/zmod.ts"
put "$EN/zmod.ts/m.ts" "// submodule words"
commit_all "$EN/zmod.ts"
new_repo "$EN"
put "$EN/a.ts" "/** Doc. */
export const a = 1
// plain words here"
put "$EN/target.ts" "// target words"
ln -s target.ts "$EN/link.ts"
mkdir -p "$EN/realdir"
ln -s realdir "$EN/dirlink.ts"
printf '# caf\351 note\nx = 1\n' >"$EN/latin.py"
# A quoted name between latin.py and unreadable.ts: its unquoting outlasts a scan that stops early.
put "$EN/m\"q.ts" "// quoted words"
put "$EN/unreadable.ts" "// unreadable words"
put "$EN/z.ts" "// last words"
git -C "$EN" add -A 2>/dev/null
git -C "$EN" -c user.name=t -c user.email=t@localhost commit -q -m fixture
check 160000 "$(git -C "$EN" ls-files -s zmod.ts | cut -c1-6)" "entries: zmod.ts is a submodule"
check 120000 "$(git -C "$EN" ls-files -s dirlink.ts | cut -c1-6)" "entries: dirlink.ts is a symbolic link"
chmod 000 "$EN/unreadable.ts"
unreadable=0
[ -r "$EN/unreadable.ts" ] || unreadable=1
# expect_entries <label> <rows> — the rows besides latin.py's, one stderr line per skipped file.
expect_entries() {
	check 0 "$RC" "$1: exits 0"
	check "$2" "$(printf '%s\n' "$OUT" | grep -v '^latin\.py:')" "$1: every readable file's rows, no linked or submodule row"
	latin=$(printf '%s\n%s\n' "$OUT" "$ERR" | grep -c '^latin\.py:\|^skipped: latin\.py$')
	check 1 "$latin" "$1: latin.py is listed or skipped, once"
	other=$(printf '%s\n' "$ERR" | grep -v '^skipped: latin\.py$' | grep -c .)
	check "$unreadable" "$other" "$1: stderr holds no line but the skipped files'"
	if [ "$unreadable" -eq 1 ]; then
		check_contains "skipped: unreadable.ts" "$ERR" "$1: the unreadable file is named on stderr"
	fi
	check_absent "unreadable" "$OUT" "$1: no row of the unreadable file"
}
run_in "$T" env LC_ALL=en_US.UTF-8 sh "$SCRIPT" --project-root "$EN"
expect_entries "entries, default mode" "a.ts:1${TAB}doc
a.ts:3${TAB}line
\"m\\\"q.ts\":1${TAB}line
target.ts:1${TAB}line
z.ts:1${TAB}line"
put "$EN/.claude/workflow.config.json" '{"comments":{"style":"agentic","publicEntries":["a.ts"]}}'
run_in "$T" env LC_ALL=en_US.UTF-8 sh "$SCRIPT" --project-root "$EN"
expect_entries "entries, agentic mode" "a.ts:3${TAB}line
\"m\\\"q.ts\":1${TAB}line
target.ts:1${TAB}line
z.ts:1${TAB}line"
chmod 644 "$EN/unreadable.ts"

# An injection in a file name runs nothing.
new_repo "$T/inj"
put "$T/inj/inj\$(touch pwned).ts" "// injection probe words"
commit_all "$T/inj"
run_list --project-root "$T/inj"
check_contains "injection probe" "$(cat "$T/inj/"inj*.ts)" "injection: the fixture holds the comment"
check 1 "$(printf '%s\n' "$OUT" | grep -c .)" "injection: the file is listed"
check_no_side_effect "$T/inj/pwned" "injection: no command ran in the project"
check_no_side_effect "$PLUGIN/hooks/scripts/tests/pwned" "injection: no command ran in the test folder"

require_min_assertions 244
report_and_exit
