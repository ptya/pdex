#!/bin/sh
# Regression tests for comment-style-reminder.sh — every case here either caught a real
# bug in the upstream incarnation of this hook or pins a deliberate trade (an accepted
# miss or misfire). Run directly:
#   sh hooks/scripts/tests/comment-style-reminder.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../comment-style-reminder.sh"

SCRATCH=$(mktemp -d) || exit 1
trap 'rm -rf "$SCRATCH"' EXIT INT TERM
DASH=$(command -v dash 2>/dev/null)

T="$(cd "$SCRATCH" && pwd -P)/scopes"
mkdir -p "$T"
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset CORE_WORKFLOW_SCOPE_FILES

# put_config <root> <project|personal> <content>
put_config() {
	mkdir -p "$1/.claude"
	case "$2" in
		project) printf '%s\n' "$3" >"$1/.claude/workflow.config.json" ;;
		personal) printf '%s\n' "$3" >"$1/.claude/workflow.config.local.json" ;;
	esac
}

# The hook acts only in a project with a config: SCRATCH is the project of every case.
put_config "$SCRATCH" project '{}'

# --- payload builders ---
ej() { jq -n --arg f "$1" --arg o "$2" --arg n "$3" '{tool_input:{file_path:$f,old_string:$o,new_string:$n}}'; }
wj() { jq -n --arg f "$1" --arg c "$2" '{tool_input:{file_path:$f,content:$c}}'; }
mj() {
	jq -n --arg f "$1" --arg o1 "$2" --arg n1 "$3" --arg o2 "$4" --arg n2 "$5" \
		'{tool_input:{file_path:$f,edits:[{old_string:$o1,new_string:$n1},{old_string:$o2,new_string:$n2}]}}'
}

# assert_fires <label> <json> <needle> — exit 0, quiet stderr, envelope quotes the needle.
# Leaves the extracted message in LAST_MSG for follow-up content checks.
assert_fires() {
	run_hook "$HOOK" "$2" "$SCRATCH"
	check 0 "$HOOK_RC" "$1: exit 0"
	check "" "$HOOK_ERR" "$1: stderr empty"
	LAST_MSG=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
	check_contains "$3" "$LAST_MSG" "$1: quotes the comment"
}

# assert_silent <label> <json> — exit 0, COMPLETELY empty stdout (not an empty envelope),
# quiet stderr.
assert_silent() {
	run_hook "$HOOK" "$2" "$SCRATCH"
	check 0 "$HOOK_RC" "$1: exit 0"
	check "" "$HOOK_OUT" "$1: stdout empty"
	check "" "$HOOK_ERR" "$1: stderr empty"
}

# =========================================================================
# Fires — one case per extension in the scope table, driven from a loop so
# dropping any single row from the hook's table turns a case red.
# =========================================================================
for ext in ts tsx js jsx mjs cjs; do
	assert_fires "fires on .$ext" "$(ej "a.$ext" "x=1" "// alpha note beta
x=1")" "// alpha note beta"
done
for ext in sh yml yaml py; do
	assert_fires "fires on .$ext" "$(ej "a.$ext" "x=1" "# alpha note beta
x=1")" "# alpha note beta"
done

# A Write has nothing to diff against: it counts as authoring every comment in the file.
assert_fires "Write authors every comment" "$(wj "b.ts" "// written wholesale today
const b = 2")" "// written wholesale today"

# A comment added by the SECOND edit of a MultiEdit.
assert_fires "MultiEdit second edit" "$(mj "c.ts" "a()" "a2()" "b()" "// second edit note here
b()")" "// second edit note here"

# JSDoc block, asserted by line count so the closing fence stays in the block.
assert_fires "JSDoc block" "$(ej "d.ts" "const x = 1" "/**
 * Reconnect strategy for flaky brokers.
 * @param retries how patient to be
 */")" "Reconnect strategy"
check_contains "[4 lines]" "$LAST_MSG" "JSDoc block: fence counted in the block"

# Single-line /* … */.
assert_fires "single-line block comment" "$(ej "e.ts" "x=1" "/* short standalone note */
x=1")" "short standalone note"
check_contains "[1 line]" "$LAST_MSG" "single-line block: [1 line]"

# JSX {/* … */}, quoted FROM THE BRACE, not the star.
assert_fires "JSX comment from the brace" "$(ej "f.tsx" "<div/>" "{/* layout wrapper */}
<div/>")" "{/* layout wrapper */}"

# Rewording an existing comment makes it new text.
assert_fires "rewording fires" "$(ej "g.ts" "// fetch the data
x()" "// fetch the data eagerly
x()")" "// fetch the data eagerly"

# Prose added BESIDE an existing pragma fires, and the whole block is quoted.
assert_fires "prose beside pragma" "$(ej "h.ts" "// eslint-disable-next-line no-console
log()" "// eslint-disable-next-line no-console
// the legacy logger still needs stdout
log()")" "legacy logger still needs stdout"
check_contains "eslint-disable-next-line no-console" "$LAST_MSG" "prose beside pragma: whole block quoted"

# Prose that merely NAMES a pragma is still judged (the anchor is the start of the body).
assert_fires "prose naming a pragma" "$(ej "i.ts" "x()" "// remove once @ts-expect-error upstream is fixed
x()")" "remove once @ts-expect-error upstream is fixed"
assert_fires "prose naming a python pragma" "$(ej "i.py" "x = 1" "# drop the pragma: no cover guard once the branch is testable
x = 1")" "drop the pragma: no cover guard"

# Trailing comments count — exactly where a lazy changelog note hides.
assert_fires "trailing // comment" "$(ej "j.ts" "retries = 3;" "retries = 3; // bumped after the flake")" "// bumped after the flake"
assert_fires "trailing # comment" "$(ej "k.sh" "retries=3" "retries=3 # bumped after the flake")" "# bumped after the flake"
assert_fires "trailing block comment at EOL" "$(ej "l.ts" "const x = 1;" "const x = 1; /* legacy default */")" "/* legacy default */"

# A starred body line with no opener in the payload — the commonest real edit.
assert_fires "starred body line, no opener" "$(ej "m.ts" " * old wording of the doc" " * new wording of the doc")" "* new wording of the doc"

# A bare * separator holds one block together.
assert_fires "bare * separator" "$(ej "n.ts" "x()" " * alpha prose here
 *
 * beta prose here")" "alpha prose here"
check_contains "[3 lines]" "$LAST_MSG" "bare *: one 3-line block"
check_contains "1 comment block(s)" "$LAST_MSG" "bare *: counted as one block"

# An unstarred block comment is followed to its fence and quoted whole.
assert_fires "unstarred block comment" "$(ej "o.ts" "x()" "/*
banner alpha text
banner beta text
*/")" "banner alpha text"
check_contains "[4 lines]" "$LAST_MSG" "unstarred block: real length"
check_contains "banner beta text" "$LAST_MSG" "unstarred block: continuation lines quoted"

# A block opened with text on the same line.
assert_fires "block opened with text" "$(ej "p.ts" "x()" "/* first words of banner
second banner line
*/")" "first words of banner"
check_contains "[3 lines]" "$LAST_MSG" "opened-with-text block: full length"

# /*/ must not find its own slash as the terminator.
assert_fires "/*/ does not self-close" "$(ej "q.ts" "x()" "/*/ padded oddity */")" "padded oddity"

# A comment after an escaped quote (escape handling keeps the string span honest).
assert_fires "comment after escaped quote" "$(ej "r.ts" "x()" 'const s = "a\""; // real trailing note')" "// real trailing note"

# A backslash inside a shell raw single-quoted span has no meaning.
assert_fires "backslash in shell raw span" "$(ej "s.sh" "x=1" "p='C:\\temp' # windows path note")" "# windows path note"

# A shell raw span closing at the quote right after a backslash.
assert_fires "raw span closes after backslash" "$(ej "t.sh" "x=1" "p='x\\' # trailing marker note")" "# trailing marker note"

# A trailing comment at EXACTLY the 1000-char boundary is still scanned.
line1000=$(awk 'BEGIN{s="var x = 1; ";while(length(s)<984)s=s "q";printf "%s// edgemark note", s}')
assert_fires "trailing comment at exactly 1000 chars" "$(ej "u.ts" "x=1" "$line1000")" "// edgemark note"

# A filename with spaces is handled as data.
assert_fires "filename with spaces" "$(ej "dir with spaces/v.ts" "x=1" "// spaced path note
x=1")" "// spaced path note"

# =========================================================================
# Silent
# =========================================================================
assert_silent "code-only edit beside untouched comment" "$(ej "a.ts" "// keep me around
x=1" "// keep me around
x=2")"
assert_silent "deleting a comment" "$(ej "a.ts" "// going away now
x=1" "x=1")"
assert_silent "moving a comment" "$(ej "a.ts" "// floating note
a()
b()" "a()
// floating note
b()")"
assert_silent "re-indenting a comment" "$(ej "a.ts" "// nested note
x()" "        // nested note
x()")"
assert_silent "untouched comment in a MultiEdit" "$(mj "a.ts" "// stays put
x=1" "// stays put
x=2" "y=1" "y=2")"
assert_silent "untouched unstarred block comment" "$(ej "a.ts" "/*
big old banner
*/
x=1" "/*
big old banner
*/
x=2")"
assert_silent "untouched trailing comment" "$(ej "a.ts" "x=1 // keep this" "x=2 // keep this")"
assert_silent "markdown is out of scope" "$(wj "NOTES.md" "# a real hash comment in markdown
prose")"
assert_silent "no comment syntax (.json)" "$(wj "a.json" "{}")"
assert_silent "node_modules (repo-relative)" "$(ej "node_modules/a.ts" "x=1" "// vendored note
x=1")"
assert_silent "node_modules (nested)" "$(ej "pkg/node_modules/a.ts" "x=1" "// vendored note
x=1")"
assert_silent "dist (repo-relative)" "$(ej "dist/b.js" "x=1" "// built note
x=1")"
assert_silent "dist (nested)" "$(ej "app/dist/b.js" "x=1" "// built note
x=1")"

# Every pragma in the noise list, driven from a here-doc loop: removing one from the
# hook's list turns its case red.
while IFS= read -r pragma; do
	[ -n "$pragma" ] || continue
	assert_silent "pragma is noise: $pragma" "$(ej "a.ts" "x=1" "// $pragma
x=1")"
done <<'PRAGMAS'
eslint-disable no-console
eslint-enable no-console
@ts-ignore
@ts-expect-error
@ts-nocheck
prettier-ignore
stylelint-disable foo
shellcheck disable=SC2086
noqa: E501
istanbul ignore next
c8 ignore start
v8 ignore next
<reference path="./x.d.ts" />
webpackChunkName: "chunk"
webpackPrefetch: true
webpackPreload: true
@vite-ignore
PRAGMAS

# The Python tool pragmas, exercised as hash-family comments in a .py file.
while IFS= read -r pragma; do
	[ -n "$pragma" ] || continue
	assert_silent "python pragma is noise: $pragma" "$(ej "a.py" "x = 1" "x = f()  # $pragma
x = 1")"
done <<'PYPRAGMAS'
type: ignore[assignment]
pragma: no cover
fmt: off
pylint: disable=too-many-branches
mypy: disable-error-code=arg-type
PYPRAGMAS

assert_silent "all-punctuation body" "$(ej "a.ts" "x=1" "// !!??::
x=1")"
assert_silent "hyphen divider with letters" "$(ej "a.ts" "x=1" "// ---------- Setup ----------
x=1")"
assert_silent "equals divider with letters" "$(ej "a.sh" "x=1" "# ====== Config ======
x=1")"
assert_silent "empty body" "$(ej "a.ts" "x=1" "//
x=1")"
assert_silent "shebang alone" "$(wj "s.sh" "#!/bin/sh
x=1")"
assert_silent "edit with no comment" "$(ej "a.ts" "x=1" "x=2")"
assert_silent "URL in a string" "$(ej "a.ts" "x=1" 'const u = "https://x/y";')"
assert_silent "# in a string" "$(ej "a.sh" "x=1" 'echo "a # b"')"
assert_silent "URL in a template literal" "$(ej "a.ts" "x=1" 'const u = `https://x/y`;')"
assert_silent "\$# is not a comment" "$(ej "a.sh" "x=1" 'echo $#')"
assert_silent "generator method is not JSDoc" "$(ej "a.ts" "x=1" "  *values() { yield 1 }")"
assert_silent "escaped quote not exposing string" "$(ej "a.ts" "x=1" 'const s = "a\"; // nope";')"
assert_silent "mid-line block, code edited after it" "$(ej "a.ts" "fn(/* human label */ arg); tail()" "fn(/* human label */ other); tail()")"
assert_silent "python honours backslash in single quotes" "$(ej "a.py" "x=1" "s = 'a\\' # not a comment'")"
assert_silent "unbalanced quote in a regex literal" "$(ej "a.ts" "x=1" 'const re = /["]/; // strip quotes')"
assert_silent "YAML apostrophe in unquoted value" "$(ej "a.yaml" "x: 1" "name: Peter's worklist  # owner")"
line1001=$(awk 'BEGIN{s="var x = 1; ";while(length(s)<985)s=s "q";printf "%s// edgemark note", s}')
assert_silent "trailing comment past the 1000-char guard" "$(ej "a.ts" "x=1" "$line1001")"
assert_silent "pragma inserted above untouched prose" "$(ej "a.ts" "// established prose here
x()" "// eslint-disable-next-line no-x
// established prose here
x()")"

# =========================================================================
# Message content
# =========================================================================
# Repo-root relativization, branch 1: CLAUDE_PROJECT_DIR set.
run_hook "$HOOK" "$(ej "$SCRATCH/src/deep/a.ts" "x=1" "// relpath probe note
x=1")" "$SCRATCH"
m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
check_contains "This edit to src/deep/a.ts" "$m" "relativized under CLAUDE_PROJECT_DIR"
check_absent "$SCRATCH" "$m" "absolute project prefix stripped"

# A trailing slash on the root must not defeat the prefix test.
run_hook "$HOOK" "$(ej "$SCRATCH/src/deep/a.ts" "x=1" "// relpath probe note
x=1")" "$SCRATCH/"
m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
check_contains "This edit to src/deep/a.ts" "$m" "trailing slash on root still relativizes"

# Branch 2: a path outside the project is kept as-is.
run_hook "$HOOK" "$(ej "/definitely/absolute/q.ts" "x=1" "// outside branch note
x=1")" "$SCRATCH"
m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
check_contains "This edit to /definitely/absolute/q.ts" "$m" "a path outside the project keeps the path"

# The message names the rule file and carries the say-nothing clause.
assert_fires "message anchors" "$(ej "a.ts" "x=1" "// anchor probe note
x=1")" "// anchor probe note"
check_contains "skills/review/references/comment-style.md" "$LAST_MSG" "rule file named"
check_contains "Say nothing about this check" "$LAST_MSG" "say-nothing clause present"
check_contains "[1 line]" "$LAST_MSG" "1-line block not pluralised"
check_absent "[1 lines]" "$LAST_MSG" "no [1 lines]"

# A grown block quotes its untouched lines for context and counts its new length.
assert_fires "grown block" "$(ej "a.ts" "// alpha original line
x()" "// alpha original line
// beta added line
x()")" "// beta added line"
check_contains "// alpha original line" "$LAST_MSG" "grown block: untouched line quoted for context"
check_contains "[2 lines]" "$LAST_MSG" "grown block: counted at new length"

# 5 blocks: real count, cap at 3, remainder line, 4th/5th not quoted.
assert_fires "five blocks" "$(ej "a.ts" "x=1" "// block one alpha
a()
// block two bravo
b()
// block three charlie
c()
// block four delta
d()
// block five echo
e()")" "block one alpha"
check_contains "5 comment block(s)" "$LAST_MSG" "five blocks: count stated"
check_contains "block three charlie" "$LAST_MSG" "five blocks: third quoted"
check_absent "block four delta" "$LAST_MSG" "five blocks: fourth not quoted"
check_absent "block five echo" "$LAST_MSG" "five blocks: fifth not quoted"
check_contains "and 2 more." "$LAST_MSG" "five blocks: remainder line"

# Exactly at the cap: every block quoted, NO remainder line.
assert_fires "three blocks at cap" "$(ej "a.ts" "x=1" "// cap one alpha
a()
// cap two bravo
b()
// cap three charlie
c()")" "cap one alpha"
check_contains "cap two bravo" "$LAST_MSG" "at-cap: second quoted"
check_contains "cap three charlie" "$LAST_MSG" "at-cap: third quoted"
check_absent "more." "$LAST_MSG" "at-cap: no remainder line"

# A 15-line block: real count, line cap, line 13 absent.
big15=$(awk 'BEGIN{for(i=1;i<=15;i++) printf "// filler line %02d unique prose\n", i}')
assert_fires "15-line block" "$(ej "a.ts" "x=1" "$big15")" "filler line 01"
check_contains "[15 lines]" "$LAST_MSG" "15-line block: real count stated"
check_contains "(3 more lines)" "$LAST_MSG" "15-line block: elision counted"
check_contains "filler line 12" "$LAST_MSG" "15-line block: line 12 shown"
check_absent "filler line 13" "$LAST_MSG" "15-line block: line 13 absent"

# Width cap: exactly 200 chars quoted whole; one past it truncated with the tail absent.
w200=$(awk 'BEGIN{s="// width edge ";while(length(s)<191)s=s "w";printf "%sEXACTMARK", s}')
assert_fires "comment at exactly the width cap" "$(ej "a.ts" "x=1" "$w200")" "EXACTMARK"
check_absent "EXACTMARK …" "$LAST_MSG" "at-cap width: not truncated"
wover=$(awk 'BEGIN{s="// overflow ";while(length(s)<200)s=s "v";printf "%sZTAILMARK", s}')
assert_fires "comment past the width cap" "$(ej "a.ts" "x=1" "$wover")" "// overflow"
check_absent "ZTAILMARK" "$LAST_MSG" "over-width: tail absent"
check_contains "vv …" "$LAST_MSG" "over-width: truncation marker"

# =========================================================================
# Anchors — each quoted block carries the code it annotates (prefixed "→"), so the agent can
# judge a comment against its subject: does it lie, does it restate the code.
# =========================================================================
ARROW=$(printf '\342\206\222')

# A leading comment quotes the code lines under it, indentation kept.
assert_fires "leading comment carries its code" "$(ej "a.ts" "x=1" "// retry up to three times
for (let i = 0; i < MAX_RETRIES; i++) {
	await go()
}")" "// retry up to three times"
check_contains "$ARROW for (let i = 0; i < MAX_RETRIES; i++) {" "$LAST_MSG" "leading: first code line anchored"
check_contains "$ARROW 	await go()" "$LAST_MSG" "leading: nested code line anchored, indent kept"
check_contains "$ARROW }" "$LAST_MSG" "leading: closing line anchored"

# A trailing comment's anchor is its own whole line — the code left of the comment included.
assert_fires "trailing comment carries its code" "$(ej "a.ts" "x=1" "const limit = MAX_RETRIES + 1; // three attempts")" "// three attempts"
check_contains "$ARROW const limit = MAX_RETRIES + 1; // three attempts" "$LAST_MSG" "trailing: whole line anchored"
assert_fires "trailing # comment carries its code" "$(ej "a.sh" "x=1" "retries=\$((n + 1)) # three attempts")" "# three attempts"
check_contains "$ARROW retries=" "$LAST_MSG" "trailing #: code before the comment anchored"

# The anchor ends at the first blank line.
assert_fires "anchor stops at a blank line" "$(ej "a.ts" "x=1" "// note about the first call
first()

second()")" "// note about the first call"
check_contains "$ARROW first()" "$LAST_MSG" "blank stop: line before the blank anchored"
check_absent "second()" "$LAST_MSG" "blank stop: line after the blank not anchored"

# A comment followed at once by a blank line has nothing to annotate — no anchor lines.
assert_fires "section header comment, no anchor" "$(ej "a.ts" "x=1" "// section header words

first()")" "// section header words"
check_absent "$ARROW" "$LAST_MSG" "blank-first: no anchor lines"

# The anchor ends at the next comment line, which starts its own block.
assert_fires "anchor stops at the next comment" "$(ej "a.ts" "x=1" "// alpha comment text
a()
// bravo comment text
b()")" "// alpha comment text"
check_contains "$ARROW a()" "$LAST_MSG" "next-comment stop: first anchor kept"
check_contains "$ARROW b()" "$LAST_MSG" "next-comment stop: second block anchored too"
alpha_pos=${LAST_MSG%%// bravo*}
check_absent "$ARROW b()" "$alpha_pos" "next-comment stop: b() belongs to the second block only"

# The anchor ends before a code line that carries a comment: that line anchors its own comment.
assert_fires "anchor stops at a trailing comment" "$(ej "a.ts" "x=1" "// note above the setup
setup()
code(); // trailing words
after()")" "// note above the setup"
check_contains "    // note above the setup
  $ARROW setup()

[1 line]
    // trailing words
  $ARROW code(); // trailing words" "$LAST_MSG" "trailing stop: the leading anchor ends before the trailing comment's line"
check_absent "after()" "$LAST_MSG" "trailing stop: no line after it anchored"
mkdir -p "$SCRATCH/disk"
printf '// note above the setup\nsetup()\ncode(); // trailing words\nafter()\n' >"$SCRATCH/disk/trail.ts"
assert_fires "disk anchor stops at a trailing comment" "$(ej "$SCRATCH/disk/trail.ts" "setup()" "// note above the setup
setup()")" "// note above the setup"
check_contains "$ARROW setup()" "$LAST_MSG" "disk trailing stop: the line under the comment anchored"
check_absent "trailing words" "$LAST_MSG" "disk trailing stop: the trailing comment's line not anchored"
check_absent "after()" "$LAST_MSG" "disk trailing stop: no line after it anchored"

# The line right under a leading comment is its anchor even when it carries a comment of its own.
assert_fires "first line under carries a directive" "$(wj "a.js" "// Loop over the items and add each
for (const x of xs) total += x; // eslint-disable-line no-plusplus
export { total };")" "// Loop over the items and add each"
check_contains "    // Loop over the items and add each
  $ARROW for (const x of xs) total += x; // eslint-disable-line no-plusplus" "$LAST_MSG" "first-line trailing: the line under is anchored"
check_absent "export {" "$LAST_MSG" "first-line trailing: the anchor ends after it"
assert_fires "first line under carries a hash directive" "$(wj "a.py" "x = 1
# Compute the total
total = sum(xs)  # noqa: E501
print(total)")" "# Compute the total"
check_contains "    # Compute the total
  $ARROW total = sum(xs)  # noqa: E501" "$LAST_MSG" "first-line trailing, hash: the line under is anchored"
check_absent "print(total)" "$LAST_MSG" "first-line trailing, hash: the anchor ends after it"
printf '// note above the loop\nfor (const x of xs) total += x; // eslint-disable-line no-plusplus\nafter()\n' >"$SCRATCH/disk/first.ts"
assert_fires "disk: first line under carries a directive" "$(ej "$SCRATCH/disk/first.ts" "for (" "// note above the loop
for (")" "// note above the loop"
check_contains "    // note above the loop
  $ARROW for (const x of xs) total += x; // eslint-disable-line no-plusplus" "$LAST_MSG" "disk first-line trailing: the line under is anchored"
check_absent "after()" "$LAST_MSG" "disk first-line trailing: the anchor ends after it"

# The anchor is capped at 10 lines.
body12=$(awk 'BEGIN{for(i=1;i<=12;i++) printf "step%02d()\n", i}')
assert_fires "anchor capped at 10 lines" "$(ej "a.ts" "x=1" "// walks twelve steps
$body12")" "// walks twelve steps"
check_contains "step10()" "$LAST_MSG" "anchor cap: line 10 shown"
check_absent "step11()" "$LAST_MSG" "anchor cap: line 11 absent"

# An anchor line is width-capped like a comment line.
wcode=$(awk 'BEGIN{s="call(";while(length(s)<210)s=s "z";printf "%sCODETAIL)", s}')
assert_fires "anchor width cap" "$(ej "a.ts" "x=1" "// long call below
$wcode")" "// long call below"
check_absent "CODETAIL" "$LAST_MSG" "anchor width: tail absent"
check_contains "zz …" "$LAST_MSG" "anchor width: truncation marker"

# JSDoc: the declaration under the fence is the anchor.
assert_fires "JSDoc carries its declaration" "$(ej "a.ts" "x=1" "/**
 * Returns the user.
 */
export function getUser(id: string): User {
	return db.find(id)
}")" "Returns the user."
check_contains "$ARROW export function getUser(id: string): User {" "$LAST_MSG" "JSDoc: declaration anchored"

# Hash family: a leading comment in Python.
assert_fires "python leading comment carries its code" "$(ej "a.py" "x = 1" "# cache for ten seconds
TTL = 3600")" "# cache for ten seconds"
check_contains "$ARROW TTL = 3600" "$LAST_MSG" "python: assignment anchored"

# Each block's anchor sits with its own block.
assert_fires "anchors stay with their block" "$(ej "a.ts" "x=1" "// first block words
a()
c1()

// second block words
b()")" "// first block words"
case "$LAST_MSG" in
	*"a()"*"c1()"*"// second block words"*"$ARROW b()"*) pass=$((pass + 1)) ;;
	*) fail=$((fail + 1)); echo "FAIL: anchors out of order"; echo "  in: $LAST_MSG" ;;
esac

# The payload ended before the code: the edited file on disk supplies the anchor.
mkdir -p "$SCRATCH/disk"
printf 'import x from "y"\n\n// stale after the refactor\nconst timeout = 5000\nconst other = 1\n\nlater()\n' > "$SCRATCH/disk/a.ts"
assert_fires "anchor read from disk" "$(ej "$SCRATCH/disk/a.ts" "x=1" "// stale after the refactor")" "// stale after the refactor"
check_contains "$ARROW const timeout = 5000" "$LAST_MSG" "disk: line after the comment anchored"
check_contains "$ARROW const other = 1" "$LAST_MSG" "disk: second line anchored"
check_absent "later()" "$LAST_MSG" "disk: stops at the blank line"

# Ambiguity: the comment's last line occurs twice on disk — anchoring either would guess.
printf '// repeated note words\na()\n\n// repeated note words\nb()\n' > "$SCRATCH/disk/dup.ts"
assert_fires "ambiguous disk match, no anchor" "$(ej "$SCRATCH/disk/dup.ts" "x=1" "// repeated note words")" "// repeated note words"
check_absent "$ARROW" "$LAST_MSG" "disk: ambiguous match anchors nothing"

# A file that is not there: the hook still fires, with the comment alone.
assert_fires "missing file, comment alone" "$(ej "$SCRATCH/disk/gone.ts" "x=1" "// orphan note words")" "// orphan note words"
check_absent "$ARROW" "$LAST_MSG" "disk: missing file anchors nothing"

# The payload can end mid-line: the disk copy supplies the whole line, where a contradiction
# between comment and code (three vs five) lives.
printf 'function f(items) {\n  // only the first three matter\n  const top = items.slice(0, 5)\n  return top\n}\n' > "$SCRATCH/disk/b.ts"
assert_fires "disk completes a mid-line payload" "$(ej "$SCRATCH/disk/b.ts" "  const top" "  // only the first three matter
  const top")" "// only the first three matter"
check_contains "const top = items.slice(0, 5)" "$LAST_MSG" "disk: full code line, not the payload fragment"
check_contains "return top" "$LAST_MSG" "disk: lines after it anchored too"

# The same for a trailing comment whose payload carries only part of the line.
printf 'const limit = MAX_RETRIES + 1; // three attempts\n' > "$SCRATCH/disk/t.ts"
assert_fires "disk completes a trailing comment" "$(ej "$SCRATCH/disk/t.ts" "x" "+ 1; // three attempts")" "// three attempts"
check_contains "$ARROW const limit = MAX_RETRIES + 1; // three attempts" "$LAST_MSG" "disk: trailing comment anchored on the whole line"

# An ambiguous disk match falls back to what the payload carries.
printf '// shared note words\nstale_on_disk()\n\n// shared note words\nother()\n' > "$SCRATCH/disk/c.ts"
assert_fires "ambiguous disk keeps the payload anchor" "$(ej "$SCRATCH/disk/c.ts" "x=1" "// shared note words
fresh_in_payload()")" "// shared note words"
check_contains "$ARROW fresh_in_payload()" "$LAST_MSG" "fallback: payload code anchored"
check_absent "stale_on_disk" "$LAST_MSG" "fallback: ambiguous disk copy not used"

# The message tells the agent what the anchor is for.
check_contains "code under or on each comment" "$LAST_MSG" "message explains the anchor"

# =========================================================================
# Protocol
# =========================================================================
run_hook "$HOOK" "$(ej "a.ts" "x=1" "// protocol probe note
x=1")" "$SCRATCH"
check "PostToolUse" "$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.hookEventName // empty' 2>/dev/null)" "envelope names PostToolUse"
check 0 "$HOOK_RC" "fire: exit 0"
check "" "$HOOK_ERR" "fire: stderr empty"

assert_silent "payload with no file_path" '{"tool_input":{"command":"ls"}}'
assert_silent "not JSON at all" 'not json at all'

# Output stays valid JSON for a comment carrying quotes, backslashes, $ and backticks.
run_hook "$HOOK" "$(ej "a.ts" "x=1" '// says "hi" to $USER via `cmd` and back\slash
x=1')" "$SCRATCH"
if printf '%s' "$HOOK_OUT" | jq -e '.hookSpecificOutput.additionalContext' >/dev/null 2>&1; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: envelope with special chars is not valid JSON"
fi
m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
check_contains '$USER' "$m" "dollar survives the envelope"
check_contains '`cmd`' "$m" "backticks survive the envelope"

# The rule file the message names is a literal in the hook; if review/references/ ever
# moves, the advice loses its anchor. Resolve the literal against the plugin root.
rule_lit=$(grep -o 'skills/review/references/[a-z-]*\.md' "$HOOK" | sort -u)
check "skills/review/references/comment-style.md" "$rule_lit" "hook names exactly the rule file"
if [ -f "../../../$rule_lit" ]; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: the rule file the hook names does not exist: $rule_lit"
fi

# The hook never evaluates a path: a filename carrying $(touch …) must leave no sentinel.
# An exit-code-only check proves nothing — a hook that ran the touch and exited 0 passes it.
inj_file="$SCRATCH/"'inj$(touch '"$SCRATCH"'/pwned).ts'
run_hook "$HOOK" "$(ej "$inj_file" "x=1" "// injection probe note
x=1")" "$SCRATCH"
check 0 "$HOOK_RC" "injection filename: exit 0"
check_no_side_effect "$SCRATCH/pwned" "injection filename: no command ran"

# =========================================================================
# The hook acts only in a project with a config, found through the lookup
# =========================================================================
ACT_JSON=$(ej "a.ts" "x=1" "// scope probe note
x=1")
# run_in <project, or empty for unset> [PATH] [shell] — the hook on ACT_JSON, which it quotes when it acts.
run_in() {
	if [ -n "$1" ]; then
		HOOK_OUT=$(printf '%s' "$ACT_JSON" | PATH="${2:-$PATH}" CLAUDE_PROJECT_DIR="$1" "${3:-/bin/sh}" "$HOOK" 2>"$T/err")
	else
		HOOK_OUT=$(printf '%s' "$ACT_JSON" | env -u CLAUDE_PROJECT_DIR "${3:-/bin/sh}" "$HOOK" 2>"$T/err")
	fi
	HOOK_RC=$?
	HOOK_ERR=$(cat "$T/err")
}
expect_acts() {
	check 0 "$HOOK_RC" "$1: exits 0"
	check "" "$HOOK_ERR" "$1: stderr is empty"
	check_contains "// scope probe note" \
		"$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)" \
		"$1: the envelope quotes the comment"
}
expect_idle() {
	check 0 "$HOOK_RC" "$1: exits 0"
	check "" "$HOOK_OUT" "$1: stdout is empty"
	check "" "$HOOK_ERR" "$1: stderr is empty"
}

mkdir -p "$T/none"
put_config "$T/pers" personal '{}'
MAIN="$T/main"
mkdir -p "$MAIN"
git -C "$MAIN" init -q
git -C "$MAIN" -c user.name=t -c user.email=t@localhost commit -q --allow-empty -m init
git -C "$MAIN" worktree add -q -b wt "$T/wt" 2>/dev/null
put_config "$MAIN" personal '{}'
put_config "$T/off" project '{"hooks":{"comment-style-reminder":false}}'
put_config "$T/str" project '{"hooks":{"comment-style-reminder":"false"}}'
put_config "$T/other" project '{"hooks":{"lint-format-file":false,"turn-cap":false}}'
put_config "$T/sp ace" project '{}'

for sh_path in /bin/sh $DASH; do
	run_in "$T/none" "" "$sh_path"
	expect_idle "a project with neither config, under $sh_path"
	run_in "$SCRATCH" "" "$sh_path"
	expect_acts "a project config, under $sh_path"
done
run_in ""
expect_idle "CLAUDE_PROJECT_DIR unset"
run_in "$T/pers"
expect_acts "a personal config only"
run_in "$T/wt"
expect_acts "a linked worktree whose main checkout holds the personal config"
run_in "$T/off"
expect_idle "hooks.comment-style-reminder false"
run_in "$T/str"
expect_acts 'hooks.comment-style-reminder "false"'
run_in "$T/other"
expect_acts "another hook's key false"
run_in "$T/sp ace"
expect_acts "a project path holding a space"

# Every command a logging stub that execs the real one.
LOGBIN="$T/logbin"
STUB_LOG="$T/stub.log"
mkdir -p "$LOGBIN"
for tool in cat sh jq awk grep sed git env dirname mktemp rm tr; do
	real=$(command -v "$tool") || continue
	case $real in /*) ;; *) continue ;; esac
	printf '%s\n' '#!/bin/sh' "printf '%s\\n' '$tool' >>'$STUB_LOG'" "exec '$real' \"\$@\"" >"$LOGBIN/$tool"
	chmod +x "$LOGBIN/$tool"
done
: >"$STUB_LOG"
run_in "$T/none" "$LOGBIN"
expect_idle "neither config, logging PATH"
check "sh" "$(cat "$STUB_LOG")" "neither config, logging PATH: the lookup's sh is the one command started"
check "" "$(grep -xE 'cat|jq|mktemp|awk' "$STUB_LOG")" "neither config, logging PATH: none of cat, jq, mktemp and awk starts"
: >"$STUB_LOG"
run_in "$SCRATCH" "$LOGBIN"
expect_acts "a config, logging PATH"
check_contains "awk" "$(cat "$STUB_LOG")" "a config, logging PATH: awk is logged, so the stubs are in use"

# =========================================================================
# The comment mode. Every case above runs with no comments field: default mode.
# =========================================================================
# Plugin copies: one without comments.jq, one without comment-forms.awk.
copy_plugin() { # copy_plugin <dir> <file left out>
	mkdir -p "$1/hooks/scripts" "$1/skills/init/scripts"
	for f in ../comment-style-reminder.sh ../lib-hook-config.sh ../comment-forms.awk ../../../skills/init/scripts/*; do
		[ -f "$f" ] || continue
		[ "${f##*/}" = "$2" ] && continue
		case $f in
			../../../*) cp "$f" "$1/skills/init/scripts/" ;;
			*) cp "$f" "$1/hooks/scripts/" ;;
		esac
	done
}
copy_plugin "$SCRATCH/nofilter" comments.jq
copy_plugin "$SCRATCH/noforms" comment-forms.awk
NOFILTER="$SCRATCH/nofilter/hooks/scripts/comment-style-reminder.sh"
NOFORMS="$SCRATCH/noforms/hooks/scripts/comment-style-reminder.sh"

put_config "$T/cdef" project '{"comments":{"style":"default"}}'
put_config "$T/cbad" project '{"comments":{"style":"agentic","extra":1}}'
put_config "$T/cstr" project '{"comments":"agentic"}'
put_config "$T/cag" project '{"comments":{"style":"agentic","publicEntries":[]}}'

# out_to <file> <hook> <json> <project> — stdout exactly as written, trailing newlines included.
out_to() { printf '%s' "$3" | CLAUDE_PROJECT_DIR="$4" sh "$2" >"$1" 2>"$T/err"; }
same_bytes() { # same_bytes <file a> <file b> <label>
	if cmp -s "$1" "$2"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: $3"; fi
}

INP="$SCRATCH/inputs"
mkdir -p "$INP"
ej "a.ts" "x=1" "// alpha note beta
x=1" >"$INP/fire-leading.json"
ej "k.sh" "retries=3" "retries=3 # bumped after the flake" >"$INP/fire-trailing-sh.json"
ej "a.py" "x = 1" "# cache for ten seconds
TTL = 3600" >"$INP/fire-python.json"
ej "d.ts" "const x = 1" "/**
 * Reconnect strategy for flaky brokers.
 */" >"$INP/fire-jsdoc.json"
ej "a.ts" "x=1" "// block one alpha
a()
// block two bravo
b()
// block three charlie
c()
// block four delta
d()" >"$INP/fire-past-cap.json"
mj "c.ts" "a()" "a2()" "b()" "// second edit note here
b()" >"$INP/fire-multiedit.json"
wj "b.sh" "#!/bin/sh
# written wholesale today
x=1" >"$INP/fire-write-shebang.json"
ej "a.ts" "x=1" "// why: the cache is per process
x=1" >"$INP/fire-why.json"
ej "src/index.ts" "x=1" "/** Opens a session. */
export function open() {}" >"$INP/fire-doc-export.json"
ej "a.ts" "x=1" "// eslint-disable
x=1" >"$INP/quiet-eslint-no-rule.json"
ej "a.ts" "x=1" "// ---------- Setup ----------
x=1" >"$INP/quiet-separator.json"
ej "a.ts" "x=1" "$(printf 'code(); /* plain note words */\r')" >"$INP/fire-crlf-trailing-block.json"

for inp in "$INP"/*.json; do
	name=${inp##*/}
	j=$(cat "$inp")
	out_to "$T/base" "$HOOK" "$j" "$SCRATCH"
	case $name in
		fire-*) check_contains "additionalContext" "$(cat "$T/base")" "default mode, $name: the input fires" ;;
		*) check "" "$(cat "$T/base")" "default mode, $name: the input is silent" ;;
	esac
	for p in cdef cbad cstr; do
		out_to "$T/got" "$HOOK" "$j" "$T/$p"
		same_bytes "$T/base" "$T/got" "default mode, $name, config $p: stdout equals the no-comments-field stdout"
		check "" "$(cat "$T/err")" "default mode, $name, config $p: stderr empty"
	done
	out_to "$T/base" "$NOFILTER" "$j" "$SCRATCH"
	case $name in
		fire-*) check_contains "additionalContext" "$(cat "$T/base")" "no filter, $name: the input fires" ;;
	esac
	out_to "$T/got" "$NOFILTER" "$j" "$T/cag"
	same_bytes "$T/base" "$T/got" "no filter, $name, agentic config: stdout equals the no-comments-field stdout"
	check "" "$(cat "$T/err")" "no filter, $name: stderr empty"
done

run_hook "$NOFORMS" "$(cat "$INP/fire-leading.json")" "$SCRATCH"
check 0 "$HOOK_RC" "no forms file: exit 0"
check "" "$HOOK_OUT" "no forms file: stdout empty"
check "" "$HOOK_ERR" "no forms file: stderr empty"

# --- agentic mode ---
put_config "$T/ag" project '{"comments":{"style":"agentic","publicEntries":["src/*.ts","pkg/**/api.ts","lit/a?b[c].d+e(f).ts","bin/*.sh","q\"t/*.ts","**/entry.ts","top/**","gl**/ue.ts"]}}'
put_config "$T/ag0" project '{"comments":{"style":"agentic","publicEntries":[]}}'
AG_HEAD="that fit none of the allowed forms"

# ag_silent <label> <json> [project]
ag_silent() {
	run_hook "$HOOK" "$2" "${3:-$T/ag}"
	check 0 "$HOOK_RC" "agentic, $1: exit 0"
	check "" "$HOOK_OUT" "agentic, $1: stdout empty"
	check "" "$HOOK_ERR" "agentic, $1: stderr empty"
}
# ag_names <label> <json> <needle> [project] — leaves the message in LAST_MSG.
ag_names() {
	run_hook "$HOOK" "$2" "${4:-$T/ag}"
	check 0 "$HOOK_RC" "agentic, $1: exit 0"
	check "" "$HOOK_ERR" "agentic, $1: stderr empty"
	LAST_MSG=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
	check_contains "$AG_HEAD" "$LAST_MSG" "agentic, $1: the agentic text"
	check_contains "$3" "$LAST_MSG" "agentic, $1: quotes the block"
}
crlf() { printf '%s\n' "$1" | awk '{ printf "%s\r\n", $0 }'; }
# ag_fits <label> <file> <old> <new> — an Edit silent with new as written and with CRLF line ends.
ag_fits() {
	ag_silent "$1" "$(ej "$2" "$3" "$4")"
	ag_silent "$1, CRLF" "$(ej "$2" "$3" "$(crlf "$4")")"
}

# Each form, allowed.
ag_fits "leading why:" "a.ts" "x=1" "// why: the cache is per process
x=1"
ag_fits "why: with no space after the sign" "a.ts" "x=1" "//why: the cache is per process
x=1"
ag_fits "trailing why:" "a.ts" "x=1" "retries = 3; // why: the broker drops the first try"
ag_fits "/* why: */" "a.ts" "x=1" "/* why: the lock order matters */
x=1"
ag_fits "JSX {/* why: */}" "f.tsx" "<div/>" "{/* why: the wrapper keeps the focus ring */}
<div/>"
ag_fits "# why: in sh" "a.sh" "x=1" "# why: the image has no bash
x=1"
ag_fits "# why: in Python" "a.py" "x = 1" "# why: the API rounds down
x = 1"
ag_fits "doc comment above export in a public file" "src/index.ts" "x=1" "/** Opens a session. */
export function open() {}"
ag_fits "directive with a reason after --" "a.ts" "x=1" "// eslint-disable-next-line no-console -- the logger writes stdout
log()"
ag_fits "@ts-expect-error with its text" "a.ts" "x=1" "// @ts-expect-error the upstream types lag
x()"
ag_fits "adjacent directive lines" "a.ts" "x=1" "// eslint-disable-next-line no-console
// @ts-ignore
log()"
ag_fits "why: above a directive" "a.ts" "x=1" "// why: the logger writes stdout
// eslint-disable-next-line no-console
log()"
ag_fits "/* eslint-disable rule */" "a.ts" "x=1" "/* eslint-disable no-console */
x=1"
ag_fits "trailing /* why: */" "a.ts" "x=1" "code(); /* why: the lock order matters */"
ag_fits "trailing // why: after code()" "a.ts" "x=1" "code(); // why: the lock order matters"
while IFS= read -r pragma; do
	[ -n "$pragma" ] || continue
	ag_fits "directive: $pragma" "a.ts" "x=1" "// $pragma
x=1"
done <<'PRAGMAS'
eslint-disable no-console
eslint-disable-line no-console
eslint-disable-next-line no-console
eslint-enable no-console
@ts-ignore
@ts-expect-error
@ts-nocheck
prettier-ignore
stylelint-disable foo
shellcheck disable=SC2086
noqa: E501
istanbul ignore next
c8 ignore start
v8 ignore next
<reference path="./x.d.ts" />
webpackChunkName: "chunk"
webpackPrefetch: true
webpackPreload: true
@vite-ignore
PRAGMAS
while IFS= read -r pragma; do
	[ -n "$pragma" ] || continue
	ag_fits "python directive: $pragma" "a.py" "x = 1" "x = f()  # $pragma
x = 1"
done <<'PYPRAGMAS'
type: ignore[assignment]
pragma: no cover
fmt: off
pylint: disable=too-many-branches
mypy: disable-error-code=arg-type
PYPRAGMAS
ag_silent "shebang alone" "$(wj "s.sh" "#!/bin/sh
x=1")"
ag_silent "why: under a shebang" "$(wj "s.sh" "#!/bin/sh
# why: the image has no bash
x=1")"
ag_silent "untouched plain comment" "$(ej "a.ts" "// old plain words
x=1" "// old plain words
x=2")"
ag_silent "directive inserted above an untouched plain comment" "$(ej "a.ts" "// old plain words
x=1" "// eslint-disable-next-line no-console
// old plain words
x=1")"
ag_silent "doc comment whose line under is undeterminable" "$(ej "src/index.ts" "x=1" "/** Opens a session. */")"

# Each kind of refusal, named.
ag_names "plain comment" "$(ej "a.ts" "x=1" "// plain words here
x=1")" "// plain words here"
check_contains "## Agentic comments section of" "$LAST_MSG" "agentic text: names the section"
check_contains "skills/review/references/comment-style.md" "$LAST_MSG" "agentic text: names the rule file"
check_contains "Delete each, or rewrite it as one of the three." "$LAST_MSG" "agentic text: delete or rewrite"
check_contains "1 comment block(s)" "$LAST_MSG" "agentic text: the count"
check_contains "$ARROW x=1" "$LAST_MSG" "agentic text: the anchor"
check_absent "Say nothing about this check" "$LAST_MSG" "agentic text: no default advice"
check_absent "## Comments section" "$LAST_MSG" "agentic text: no default section"
ag_names "two adjacent why: lines" "$(ej "a.ts" "x=1" "// why: one reason here
// why: two reason here
x=1")" "[2 lines]"
ag_names "Why: in upper case" "$(ej "a.ts" "x=1" "// Why: capital reason
x=1")" "// Why: capital reason"
ag_names "why: with nothing after it" "$(ej "a.ts" "x=1" "// why:
x=1")" "    // why:"
ag_names "why: two spaces after the sign" "$(ej "a.ts" "x=1" "//  why: spaced reason
x=1")" "//  why: spaced reason"
ag_names "two-line doc comment" "$(ej "src/index.ts" "x=1" "/** Opens a session.
 * Second line. */
export function open() {}")" "[2 lines]"
ag_names "doc comment in a file no glob matches" "$(ej "other/x.ts" "x=1" "/** Opens a session. */
export function open() {}")" "/** Opens a session. */"
ag_names "doc comment with empty publicEntries" "$(ej "src/index.ts" "x=1" "/** Opens a session. */
export function open() {}")" "/** Opens a session. */" "$T/ag0"
ag_names "doc comment above a non-export line" "$(ej "src/index.ts" "x=1" "/** Opens a session. */
const open = 1")" "/** Opens a session. */"
ag_names "doc comment above module.exports" "$(ej "src/index.ts" "x=1" "/** Opens a session. */
module.exports = open")" "/** Opens a session. */"
ag_names "doc comment above exported()" "$(ej "src/index.ts" "x=1" "/** Opens a session. */
exported()")" "/** Opens a session. */"
# The word export ends at a word boundary.
ag_names "doc comment above exported =" "$(ej "src/index.ts" "x=1" "/** Opens a session. */
exported = 1")" "/** Opens a session. */"
ag_names "doc comment above exports.x =" "$(ej "src/index.ts" "x=1" "/** Opens a session. */
exports.x = 1")" "/** Opens a session. */"
ag_names "doc comment above export\$x =" "$(ej "src/index.ts" "x=1" "/** Opens a session. */
export\$x = 1")" "/** Opens a session. */"
ag_fits "doc comment above export{" "src/index.ts" "x=1" "/** Opens a session. */
export{ open }"
ag_fits "doc comment above export default" "src/index.ts" "x=1" "/** Opens a session. */
export default open"
ag_names "doc comment above a decorator" "$(ej "src/index.ts" "x=1" "/** Opens a session. */
@Injectable()
export class Session {}")" "/** Opens a session. */"
ag_names "doc comment with a blank line between" "$(ej "src/index.ts" "x=1" "/** Opens a session. */

export function open() {}")" "/** Opens a session. */"
ag_names "trailing doc comment" "$(ej "src/index.ts" "x=1" "export const n = 1; /** Count. */")" "/** Count. */"
ag_names "doc comment in a .sh file" "$(ej "bin/run.sh" "x=1" "# Starts the server.
export PORT=1")" "# Starts the server."
ag_names "eslint-disable with no rule" "$(ej "a.ts" "x=1" "// eslint-disable
x=1")" "// eslint-disable"
ag_names "eslint-disable-next-line with no rule" "$(ej "a.ts" "x=1" "// eslint-disable-next-line
x()")" "// eslint-disable-next-line"
ag_names "eslint-disable-line with a reason and no rule" "$(ej "a.ts" "x=1" "x() // eslint-disable-line -- the logger")" "// eslint-disable-line -- the logger"
ag_names "/* eslint-disable */ with no rule" "$(ej "a.ts" "x=1" "/* eslint-disable */
x=1")" "/* eslint-disable */"
ag_names "eslint-disable-next-line with no rule, CRLF" "$(ej "a.ts" "x=1" "$(crlf "// eslint-disable-next-line
x()")")" "// eslint-disable-next-line"
# A directive's text ends at its comment's close: code after the close names no rule.
ag_names "/* eslint-disable */ with code after it" "$(ej "a.ts" "x=1" "/* eslint-disable */ code();")" "/* eslint-disable */ code();"
ag_names "/* eslint-disable-next-line */ with code after it" "$(ej "a.ts" "x=1" "/* eslint-disable-next-line */ code();
x()")" "/* eslint-disable-next-line */ code();"
ag_names "/* eslint-disable-line */ with code after it" "$(ej "a.ts" "x=1" "/* eslint-disable-line */ code();")" "/* eslint-disable-line */ code();"
ag_names "/* eslint-disable */ with a comment after it" "$(ej "a.ts" "x=1" "/* eslint-disable */ // x")" "/* eslint-disable */ // x"
ag_names "{/* eslint-disable-next-line */} with JSX after it" "$(ej "a.tsx" "x=1" "{/* eslint-disable-next-line */} <div/>")" "{/* eslint-disable-next-line */} <div/>"
ag_names "/* eslint-disable-next-line -- reason */ with code after it" "$(ej "a.ts" "x=1" "/* eslint-disable-next-line -- the logger */ code();")" "/* eslint-disable-next-line -- the logger */ code();"
ag_fits "/* eslint-disable-next-line rule -- reason */ with code after it" "a.ts" "x=1" "/* eslint-disable-next-line no-console -- the logger */ code();"
ag_fits "{/* eslint-disable-next-line rule */} with JSX after it" "a.tsx" "x=1" "{/* eslint-disable-next-line no-console */} <div/>"
ag_names "/* eslint-disable */ with no rule, CRLF" "$(ej "a.ts" "x=1" "$(crlf "/* eslint-disable */
x=1")")" "/* eslint-disable */"
ag_names "why: with only a space after it, CRLF" "$(ej "a.ts" "x=1" "$(crlf "// why: "'
x=1')")" "// why:"
ag_names "/* note */ before code" "$(ej "a.ts" "x=1" "/* plain note words */ check(a)")" "/* plain note words */ check(a)"
# A block comment before code on its line fits no form and hides no other comment on that line.
ag_names "/* why: */ before code" "$(ej "a.ts" "x=1" "/* why: the lock order matters */ lock(a)")" "/* why: the lock order matters */ lock(a)"
ag_names "JSX {/* why: */} before code" "$(ej "f.tsx" "<div/>" "{/* why: the wrapper keeps the focus ring */} <div/>")" "{/* why: the wrapper keeps the focus ring */} <div/>"
ag_names "/* why: */ before /* note */" "$(ej "a.ts" "x=1" "/* why: x */ /* note */")" "/* note */"
ag_names "/* why: */ before code and // note" "$(ej "a.ts" "x=1" "/* why: x */ code(); // note")" "// note"
ag_names "/* why: */ before code and /* b */" "$(ej "a.ts" "x=1" "/* why: a */ x(); /* b */")" "/* b */"
# A block comment with code after it on its line fits only as a directive that names its rules.
ag_names "mid-line /* why: */ before code" "$(ej "a.ts" "x=1" "f(/* why: the unit is ms */ 1);")" "    /* why: the unit is ms */"
ag_names "mid-line bare /* eslint-disable */" "$(ej "a.ts" "x=1" "f(/* eslint-disable */ 1);")" "    /* eslint-disable */"
ag_names "a note after a directive, code after it" "$(ej "a.ts" "x=1" "/* eslint-disable-line no-x */ /* plain note */ code();")" "    /* plain note */"
ag_fits "mid-line webpackChunkName""a.ts" "x=1" 'import(/* webpackChunkName: "page" */ "./page.js");'
ag_silent "mid-line block, code edited after it" "$(ej "a.ts" "fn(/* human label */ arg); tail()" "fn(/* human label */ other); tail()")"
# A trailing block comment on a CRLF line is seen as on its LF twin.
ag_names "trailing /* note */, CRLF" "$(ej "a.ts" "x=1" "$(crlf "code(); /* plain note words */")")" "/* plain note words */"
ag_names "JSX {/* why: */ with no closing brace" "$(ej "f.tsx" "<div/>" "{/* why: the wrapper keeps the focus ring */ <div/>")" "{/* why: the wrapper"
ag_names "why: above a bare shellcheck, CRLF" "$(ej "a.sh" "x=1" "$(crlf "# why: the image has no bash
# shellcheck "'
x=1')")" "[2 lines]"
ag_names "separator line" "$(ej "a.ts" "x=1" "// ----------
x=1")" "// ----------"
ag_names "plain comment beside a directive" "$(ej "a.ts" "x=1" "// plain words beside it
// eslint-disable-next-line no-console
log()")" "plain words beside it"
ag_names "doc comment above a directive" "$(ej "src/index.ts" "x=1" "/** Opens a session. */
// @ts-ignore
export function open() {}")" "/** Opens a session. */"

# The disk shows the line under first, as for the anchor.
put_config "$T/agd" project '{"comments":{"style":"agentic","publicEntries":["src/*.ts"]}}'
mkdir -p "$T/agd/src"
printf '/** Opens a session. */\nexport function open() {}\n' >"$T/agd/src/e.ts"
ag_silent "doc comment, export under it on disk" "$(ej "$T/agd/src/e.ts" "x=1" "/** Opens a session. */")" "$T/agd"
printf '/** Opens a session. */\r\nexport function open() {}\r\n' >"$T/agd/src/c.ts"
ag_silent "doc comment, export under it on disk, CRLF" "$(ej "$T/agd/src/c.ts" "x=1" "$(crlf "/** Opens a session. */")")" "$T/agd"
printf '/** Closes a session. */\nconst close = 1\n' >"$T/agd/src/f.ts"
ag_names "doc comment, no export under it on disk" "$(ej "$T/agd/src/f.ts" "x=1" "/** Closes a session. */
export const close = 1")" "/** Closes a session. */" "$T/agd"
# A doc comment on the last line of the file on disk has no line under it: no export, named.
printf 'const a = 1\n/** Closes a session. */\n' >"$T/agd/src/g.ts"
ag_names "doc comment on the last line on disk" "$(wj "$T/agd/src/g.ts" "const a = 1
/** Closes a session. */")" "/** Closes a session. */" "$T/agd"

# A Write of 3,000 lines with a doc comment above every tenth line names the 20 not above an
# export, and only those.
awk 'BEGIN { for (i = 1; i <= 300; i++) {
	printf "/** Doc %03d. */\n", i
	if (i % 15 == 0) printf "const v%03d = %d\n", i, i; else printf "export const v%03d = %d\n", i, i
	for (j = 1; j <= 8; j++) printf "f%d()\n", j } }' >"$T/agd/src/big.ts"
ag_names "3,000 lines, 300 doc comments" "$(jq -n --arg f "$T/agd/src/big.ts" --rawfile c "$T/agd/src/big.ts" \
	'{tool_input:{file_path:$f,content:$c}}')" "/** Doc 015. */" "$T/agd"
check_contains "20 comment block(s)" "$LAST_MSG" "3,000 lines: the count line"
check "20" "$(printf '%s\n' "$LAST_MSG" | grep -c '^\[1 line\]$')" "3,000 lines: 20 blocks quoted"
for i in 030 045 060 075 090 105 120 135 150 165 180 195 210 225 240 255 270 285 300; do
	check_contains "/** Doc $i. */" "$LAST_MSG" "3,000 lines: names doc $i"
done
check_absent "/** Doc 001. */" "$LAST_MSG" "3,000 lines: a doc above an export is not named"
check_absent "more." "$LAST_MSG" "3,000 lines: no remainder line"

# A mix names only the offenders and counts only them.
ag_names "a mix" "$(ej "a.ts" "x=1" "// why: fine reason here
a()
// bad plain one
b()
// eslint-disable
c()
// @ts-ignore
d()")" "bad plain one"
check_contains "2 comment block(s)" "$LAST_MSG" "a mix: counts the offenders only"
check_contains "// eslint-disable" "$LAST_MSG" "a mix: names the rule-less directive"
check_absent "why: fine reason here" "$LAST_MSG" "a mix: the why: line is not quoted"
check_absent "@ts-ignore" "$LAST_MSG" "a mix: the directive is not quoted"

# The cap of 20.
off21=$(awk 'BEGIN{for(i=1;i<=21;i++) printf "// offender %02d words\nf%02d()\n", i, i}')
ag_names "21 offenders" "$(ej "a.ts" "x=1" "$off21")" "// offender 01 words"
check_contains "21 comment block(s)" "$LAST_MSG" "21 offenders: all counted"
check_contains "// offender 20 words" "$LAST_MSG" "21 offenders: the 20th quoted"
check_absent "// offender 21 words" "$LAST_MSG" "21 offenders: the 21st not quoted"
check_contains "and 1 more" "$LAST_MSG" "21 offenders: the remainder line"
off20=$(awk 'BEGIN{for(i=1;i<=20;i++) printf "// offender %02d words\nf%02d()\n", i, i}')
ag_names "20 offenders" "$(ej "a.ts" "x=1" "$off20")" "// offender 20 words"
check_absent "more." "$LAST_MSG" "20 offenders: no remainder line"

# Globs, each against a doc comment above an export: silent when the path matches.
DOC_EXPORT="/** Opens a session. */
export function open() {}"
while IFS='|' read -r verdict path why; do
	[ -n "$path" ] || continue
	case $verdict in
		match) ag_silent "glob $why: $path" "$(ej "$path" "x=1" "$DOC_EXPORT")" ;;
		miss) ag_names "glob $why: $path" "$(ej "$path" "x=1" "$DOC_EXPORT")" "/** Opens a session. */" ;;
	esac
done <<'GLOBS'
match|src/x.ts|* matches a name
miss|src/sub/x.ts|* does not cross /
match|pkg/api.x/api.ts|** matches one folder
match|pkg/a/b/api.ts|** crosses /
match|pkg/api.ts|**/ matches no folder
miss|pkg/xapi.ts|**/ matches whole folders only
match|entry.ts|a leading **/ matches no folder
match|a/b/entry.ts|a leading **/ crosses /
miss|xentry.ts|a leading **/ matches whole folders only
match|top/a/b.ts|** at the end crosses /
match|gl/ue.ts|** after a name matches no text
match|glx/y/ue.ts|** after a name crosses /
miss|glue.ts|the / after ** after a name is a literal /
match|lit/a?b[c].d+e(f).ts|literal characters match themselves
miss|lit/aXb[c].d+e(f).ts|? is literal
miss|lit/a?bc.d+e(f).ts|[ is literal
miss|lit/a?b[c]Xd+e(f).ts|. is literal
miss|lit/a?b[c].dde(f).ts|+ is literal
miss|lit/a?b[c].d+ef.ts|( is literal
miss|xsrc/x.ts|the whole path, its start
miss|src/x.tsx|the whole path, its end
miss|app/src/x.ts|the whole path, no folder before it
match|q"t/x.ts|an escaped quote in the list is a quote
GLOBS

# A directive line is a block of its own and ends the block before it.
ag_names "plain comment above a directive, alone" "$(ej "a.ts" "x=1" "// plain words beside it
// eslint-disable-next-line no-console
log()")" "plain words beside it"
check_absent "eslint-disable-next-line" "$LAST_MSG" "plain comment above a directive: the directive is not in its block"
ag_names "why: above a rule-less directive" "$(ej "a.ts" "x=1" "// why: the logger writes stdout
// eslint-disable
x=1")" "// eslint-disable"
check_contains "1 comment block(s)" "$LAST_MSG" "why: above a directive: two blocks, one named"
check_absent "why: the logger" "$LAST_MSG" "why: above a directive: the why: line is a block of its own"

# A run of three stars is read as two.
put_config "$T/ag3" project '{"comments":{"style":"agentic","publicEntries":["***/x.ts","s3/***/a.ts","n3***/b.ts"]}}'
while IFS='|' read -r verdict path why; do
	[ -n "$path" ] || continue
	case $verdict in
		match) ag_silent "glob $why: $path" "$(ej "$path" "x=1" "$DOC_EXPORT")" "$T/ag3" ;;
		miss) ag_names "glob $why: $path" "$(ej "$path" "x=1" "$DOC_EXPORT")" "/** Opens a session. */" "$T/ag3" ;;
	esac
done <<'GLOBS'
match|x.ts|a leading ***/ matches no folder
match|d/e/x.ts|a leading ***/ crosses /
miss|dx.ts|a leading ***/ matches whole folders only
match|s3/a.ts|***/ after a / matches no folder
match|s3/p/q/a.ts|***/ after a / crosses /
miss|s3x/a.ts|***/ after a / matches whole folders only
match|n3/b.ts|*** after a name matches no text
miss|n3b.ts|the / after *** after a name is a literal /
GLOBS

# =========================================================================
# The project's own path: the excluded folders are tested on the path relative to the root
# =========================================================================
for md in default agentic; do
	d="$T/dist/$md/proj"
	put_config "$d" project "{\"comments\":{\"style\":\"$md\",\"publicEntries\":[]}}"
	run_hook "$HOOK" "$(wj "$d/src/a.ts" "// plain words under a dist folder
x=1")" "$d"
	check "" "$HOOK_ERR" "$md mode, a project under a dist folder: stderr empty"
	check_contains "// plain words under a dist folder" \
		"$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')" \
		"$md mode, a project under a dist folder: the comment is quoted"
	run_hook "$HOOK" "$(wj "$d/node_modules/a.ts" "// vendored words
x=1")" "$d"
	check "" "$HOOK_OUT" "$md mode, a project under a dist folder: its own node_modules is silent"
	run_hook "$HOOK" "$(wj "$d/dist/a.ts" "// built words
x=1")" "$d"
	check "" "$HOOK_OUT" "$md mode, a project under a dist folder: its own dist is silent"
	# The root and the file path spell the folder differently: a link to the root, a link above it.
	ln -s "$d" "$T/link-$md"
	run_hook "$HOOK" "$(wj "$d/src/a.ts" "// plain words under a dist folder
x=1")" "$T/link-$md"
	check_contains "// plain words under a dist folder" \
		"$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')" \
		"$md mode, a project under a dist folder, root through a link: the comment is quoted"
	run_hook "$HOOK" "$(wj "$d/dist/a.ts" "// built words
x=1")" "$T/link-$md"
	check "" "$HOOK_OUT" "$md mode, a project under a dist folder, root through a link: its own dist is silent"
	[ -e "$T/up" ] || ln -s "$T/dist" "$T/up"
	run_hook "$HOOK" "$(wj "$d/src/a.ts" "// plain words under a dist folder
x=1")" "$T/up/$md/proj"
	check_contains "// plain words under a dist folder" \
		"$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')" \
		"$md mode, a project under a dist folder, root through a linked parent: the comment is quoted"
done

# =========================================================================
# A shebang is no comment in both modes, and a quote holds no carriage return
# =========================================================================
for p in "$SCRATCH" "$T/ag"; do
	case $p in "$SCRATCH") md=default ;; *) md=agentic ;; esac
	run_hook "$HOOK" "$(wj "s.sh" "#!/bin/sh
# a real note here
x=1")" "$p"
	m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')
	check_contains "[1 line]
    # a real note here
  → x=1" "$m" "$md mode, a note under a shebang: the note alone is quoted, with its anchor"
	check_absent "#!/bin/sh" "$m" "$md mode, a note under a shebang: the shebang is not quoted"

	run_hook "$HOOK" "$(ej "e.sh" "x=0" "#!/bin/sh
# a real note here
x=1")" "$p"
	m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')
	check_absent "#!/bin/sh" "$m" "$md mode, an edit whose new text opens with a shebang: the shebang is not quoted"

	run_hook "$HOOK" "$(wj "m.sh" "echo a
# note one
#! special marker
# note two
echo b")" "$p"
	m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')
	if [ "$md" = default ]; then
		check_contains "[3 lines]
    # note one
    #! special marker
    # note two
  → echo b" "$m" "default mode, a #! line below line 1: one block that holds it"
	else
		check_contains "[1 line]
    # note one
  → #! special marker

[1 line]
    # note two
  → echo b" "$m" "agentic mode, a #! line below line 1: it splits the block"
		run_hook "$HOOK" "$(wj "m.sh" "echo a
# note one
#!/bin/sh -e # flag
next_step")" "$p"
		m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')
		check_contains "  → #!/bin/sh -e # flag" "$m" "agentic mode, a #! line that carries a comment: it is the anchor"
		check_absent "next_step" "$m" "agentic mode, a #! line that carries a comment: the anchor ends after it"
	fi

	run_hook "$HOOK" "$(ej "m.sh" "x=0" "x=1
#!/bin/sh
# a real note here")" "$p"
	m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')
	if [ "$md" = default ]; then
		check_contains "[2 lines]
    #!/bin/sh
    # a real note here" "$m" "default mode, an edit whose new text has #! on line 2: the line is quoted"
	else
		check_absent "#!/bin/sh" "$m" "agentic mode, an edit whose new text has #! on line 2: the line is not quoted"
	fi

	run_hook "$HOOK" "$(wj "c.ts" "$(printf '// a note \r\nx=1\r\ncode(); // trailing words\r\n')")" "$p"
	m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')
	check_contains "[1 line]
    // a note
  → x=1" "$m" "$md mode, CRLF: the quote is its LF twin's"
	check_contains "  → x=1

[1 line]" "$m" "$md mode, CRLF: the leading anchor ends before the trailing comment's line"
	check_contains "  → code(); // trailing words" "$m" "$md mode, CRLF: the trailing comment's anchor"
	check 0 "$(printf '%s' "$m" | LC_ALL=C tr -dc '\r' | wc -c | tr -d ' ')" "$md mode, CRLF: no carriage return in the message"

	run_hook "$HOOK" "$(wj "r.js" "// Retries three times
const n = 3; // why: the gateway drops the first two
next();")" "$p"
	m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')
	check_contains "    // Retries three times
  → const n = 3; // why: the gateway drops the first two" "$m" "$md mode, a reason on the line under: the leading anchor holds that line"
	check_absent "next()" "$m" "$md mode, a reason on the line under: the anchor ends after it"

	mkdir -p "$p/crlf"
	printf '// a disk note\r\nx=1\r\ny = 2 // trailing disk words\r\n' >"$p/crlf/d.ts"
	run_hook "$HOOK" "$(ej "$p/crlf/d.ts" "x=0" "$(printf '// a disk note\r\nx=1\r\ny = 2 // trailing disk words')")" "$p"
	m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')
	check_contains "    // a disk note
  → x=1" "$m" "$md mode, CRLF on disk: the leading anchor"
	check_contains "  → y = 2 // trailing disk words" "$m" "$md mode, CRLF on disk: the trailing anchor"
	check 0 "$(printf '%s' "$m" | LC_ALL=C tr -dc '\r' | wc -c | tr -d ' ')" "$md mode, CRLF on disk: no carriage return in the message"

	# A block comment with code after it on its line is a block of its own, quoted without that code.
	for l in "x(); /* plain note */ y();" "code(); /* plain note */ // why: a reason" \
		"const a = <div>{/* plain note */}</div>;" "const a = <div>x</div> {/* plain note */}"; do
		run_hook "$HOOK" "$(wj "mid.tsx" "$l")" "$p"
		m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')
		check_contains "[1 line]
    /* plain note */
  → $l" "$m" "$md mode, mid-line block in \"$l\": quoted alone, its line the anchor"
	done
	run_hook "$HOOK" "$(wj "mid.ts" "x(); /* why: a */ y(); // plain trailing words")" "$p"
	m=$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty')
	check_contains "2 comment block(s)" "$m" "$md mode, a mid-line block and a trailing comment: both named"
	check_contains "    // plain trailing words" "$m" "$md mode, a mid-line block and a trailing comment: the scan goes on after the close"
done

# =========================================================================
# A cat that is missing or fails: nothing printed, exit 0, in both modes
# =========================================================================
# Each bin is the logging PATH with its cat removed or replaced, so the logging PATH is the control.
real_cat=$(command -v cat)
for b in nocat failcat partcat; do
	mkdir -p "$T/$b"
	for f in "$LOGBIN"/*; do
		[ "${f##*/}" = cat ] || cp "$f" "$T/$b/"
	done
done
printf '%s\n' '#!/bin/sh' 'echo "cat: read error" >&2' 'exit 1' >"$T/failcat/cat"
printf '%s\n' '#!/bin/sh' "'$real_cat' \"\$@\"" 'exit 1' >"$T/partcat/cat"
chmod +x "$T/failcat/cat" "$T/partcat/cat"
for p in "$SCRATCH" "$T/ag"; do
	case $p in "$SCRATCH") md=default ;; *) md=agentic ;; esac
	: >"$STUB_LOG"
	run_in "$p" "$LOGBIN"
	expect_acts "$md mode, logging PATH"
	check "" "$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext' | tr -dc '\036')" \
		"$md mode, logging PATH: no RS byte in the message"
	# A firing edit starts 8 commands: the lookup's sh, 4 jq, awk, dirname and cat.
	n=$(grep -c . "$STUB_LOG")
	if [ "$n" -le 8 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $md mode, logging PATH: $n commands started, more than 8: $(tr '\n' ' ' <"$STUB_LOG")"
	fi
	run_in "$p" "$T/nocat"
	expect_idle "$md mode, no cat on PATH"
	run_in "$p" "$T/failcat"
	expect_idle "$md mode, a cat that fails"
	run_in "$p" "$T/partcat"
	expect_idle "$md mode, a cat that copies its input and then fails"
done

require_min_assertions 1298
report_and_exit
