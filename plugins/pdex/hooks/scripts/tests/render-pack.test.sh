#!/bin/sh
# skills/init/scripts/render-pack.sh — the deterministic stack-pack renderer that replaces the
# hand-rendering in `init` Step 7 and `update` Steps 2/7.
#
# What this file pins, and why each class is here:
#   * GOLDEN RENDERS. Four shipped packs are rendered from a committed fixture config and
#     byte-compared against committed expected output. That covers the shapes prose review keeps
#     getting wrong — auth's YAML list block (indent + quoting + the token sitting alone on its own
#     line inside frontmatter), e2e's digit-bearing tokens and the legitimate literal value "none",
#     zero's repeated token, and a one-token pack. A DELIBERATE template edit makes these fail; that
#     is the ratchet, not a bug. Regenerate with:
#         REGEN_RENDER_PACK_FIXTURES=1 sh render-pack.test.sh
#     and read the diff before committing it.
#   * LITERAL SUBSTITUTION. stackConfig values are user-controlled strings — paths, globs, whole
#     shell commands. A renderer built on sed would corrupt `&`, `\1` and `/`; one built on awk -v
#     would eat backslash escapes. So a value carrying all of those plus quotes and a literal
#     {{mustache}} is asserted to land byte-exact.
#   * EVERY ERROR PATH. The script absorbs errors so the model can fix and re-run, which only works
#     if each failure is distinguishable: one exit code and one named cause per class.
#
# Mutation-testing note (CONTRIBUTING's "Mutation-test any assertion you add"): every assertion
# below was checked by breaking the thing on purpose — deleting the strip pass, the guard check, the
# self-check, the `:(glob)` prefix, and the yamllist branch — and confirming this file goes red.
# --format was broken eight ways — --check-paths reading $out, the copy formatted outside
# .claude/rules/, no cd into --project-root, no `set -f`, a failed formatter's output kept, no
# .md check, no temp-dir trap, no --project-root requirement — each red.
#
# Harness pitfall, same one skills-invariants.test.sh documents: a command substitution earlier in
# an argument list than the `$?` being recorded resets `$?` to 0. Statuses here are captured into
# RP_STATUS by `run` on the line that produces them, never re-read after another command.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGIN=$(cd "$TESTS_DIR/../../.." && pwd)   # plugins/pdex
SCRIPT="$PLUGIN/skills/init/scripts/render-pack.sh"
STACKS="$PLUGIN/skills/init/stacks"
FIX="$TESTS_DIR/fixtures/render-pack"
CONFIG="$FIX/workflow.config.json"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/render-pack-test.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "$3" ] && echo "  $3"
	fi
}

# run <args…> — RP_OUT is stdout, RP_ERR stderr, RP_STATUS the exit code. Kept apart, the way the
# other three script suites do it: the summary (`stack:`, `tokens substituted:`, `warning:`,
# `paths checked:`) is a stdout contract two skills read, and every "I refused to render" message is
# stderr. Asserted against a merged stream, either could move to the other channel — a warning
# vanishing into stderr, or an error surfacing as if it were report output — and every assertion
# would stay green.
RP_OUT=""
RP_ERR=""
RP_STATUS=0
run() {
	sh "$SCRIPT" "$@" >"$WORK/.stdout" 2>"$WORK/.stderr"
	RP_STATUS=$?
	RP_OUT=$(cat "$WORK/.stdout")
	RP_ERR=$(cat "$WORK/.stderr")
}

expect_exit() {
	if [ "$RP_STATUS" = "$2" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  expected exit $2, got $RP_STATUS"
		echo "  stdout: $RP_OUT"
		echo "  stderr: $RP_ERR"
	fi
}

# expect_out — STDOUT only. Every summary line the calling skills read is asserted through here.
expect_out() {
	case "$RP_OUT" in
		*"$2"*) pass=$((pass + 1)) ;;
		*)
			fail=$((fail + 1))
			echo "FAIL: $1"
			echo "  expected stdout to contain: $2"
			echo "  stdout: $RP_OUT"
			echo "  stderr: $RP_ERR"
			;;
	esac
}

# expect_err — STDERR only. Every refusal names its cause on the error channel, which is where the
# skill's fix-and-re-run loop reads it; a cause that leaked into the report would be a contract
# change, not a wording one.
expect_err() {
	case "$RP_ERR" in
		*"$2"*) pass=$((pass + 1)) ;;
		*)
			fail=$((fail + 1))
			echo "FAIL: $1"
			echo "  expected stderr to contain: $2"
			echo "  stderr: $RP_ERR"
			echo "  stdout: $RP_OUT"
			;;
	esac
}

expect_not_out() {
	case "$RP_OUT" in
		*"$2"*)
			fail=$((fail + 1))
			echo "FAIL: $1"
			echo "  expected stdout NOT to contain: $2"
			echo "  stdout: $RP_OUT"
			;;
		*) pass=$((pass + 1)) ;;
	esac
}

# A synthetic pack, so the error cases don't depend on a shipped template's prose.
# <path> <frontmatter-and-body-before-the-reviewer-block>
write_pack() {
	target="$1"
	shift
	printf '%s\n' "$*" >"$target"
	{
		echo ""
		echo "<!-- pdex:review reads this heading verbatim to route reviewers — keep it intact if you edit this file -->"
		echo "## Reviewer"
		echo ""
		echo "Changes here are reviewed by \`reviewer-api\`."
	} >>"$target"
}

# --- Regeneration escape hatch for the goldens (see the header) ---
if [ "${REGEN_RENDER_PACK_FIXTURES:-0}" = "1" ]; then
	for st in auth e2e zero css-tokens; do
		sh "$SCRIPT" "$st" --config "$CONFIG" --template "$STACKS/$st.md" \
			--out "$FIX/expected-$st.md" >/dev/null || echo "REGEN FAILED: $st"
	done
	echo "$(basename "$0"): regenerated the golden fixtures — review the diff"
	exit 0
fi

# --- The script itself: shipped in a runnable state ---

[ -f "$SCRIPT" ]
record "render-pack.sh exists at skills/init/scripts/" $?

[ -x "$SCRIPT" ]
record "render-pack.sh is executable (chmod 755)" $?

head -1 "$SCRIPT" | grep -q '^#!/bin/sh$'
record "render-pack.sh has a POSIX sh shebang" $?

sh -n "$SCRIPT" 2>/dev/null
record "render-pack.sh parses as POSIX sh" $?

jq empty "$CONFIG" 2>/dev/null
record "the fixture config is valid JSON" $?

# The executable bit may not survive a marketplace install, so `sh <path>` has to work too —
# and the bit has to work when it does survive. Both invocations, same render.
"$SCRIPT" css-tokens --config "$CONFIG" --template "$STACKS/css-tokens.md" \
	--out "$WORK/direct.md" >/dev/null 2>&1
record "invocable directly (executable bit)" $?
run css-tokens --config "$CONFIG" --template "$STACKS/css-tokens.md" --out "$WORK/viash.md"
expect_exit "invocable via 'sh render-pack.sh …'" 0
cmp -s "$WORK/direct.md" "$WORK/viash.md"
record "both invocations produce the same bytes" $?

# --- --help: the black-box convention (agents run it first) ---

run --help
expect_exit "--help exits 0" 0
expect_out "--help prints a usage line" "Usage:"
expect_out "--help documents the exit codes" "Exit codes:"
expect_out "--help documents the unbound-paths warning code" "7  WARNING"

# --- Usage errors ---

run
expect_exit "no arguments is a usage error" 1
expect_err "…and names what is missing" "missing required argument(s)"

run --nope
expect_exit "an unknown option is a usage error" 1
expect_err "…and names the option" "unknown option: --nope"

run css-tokens --config "$CONFIG" --template "$STACKS/css-tokens.md" --out "$WORK/x.md" --check-paths
expect_exit "--check-paths without --project-root is a usage error" 1
expect_err "…and says why (no cwd is assumed)" "requires --project-root"

run css-tokens --config "$CONFIG" --template "$STACKS/nope.md" --out "$WORK/x.md"
expect_exit "an unreadable template is a usage error" 1
expect_err "…and names the template" "cannot read template"

# A link at --out, to a file or dangling, is refused and nothing is written through it.
mkdir -p "$WORK/outlink/outside"
printf 'ORIGINAL\n' >"$WORK/outlink/outside/victim.md"
ln -s outlink/outside/victim.md "$WORK/outlink-file.md"
ln -s outlink/outside/planted.md "$WORK/outlink-dangling.md"
for kind in file dangling; do
	run css-tokens --config "$CONFIG" --template "$STACKS/css-tokens.md" --out "$WORK/outlink-$kind.md"
	expect_exit "an --out that is a link ($kind) is refused with exit 1" 1
	expect_err "…as an output that can't be written ($kind)" "symbolic link"
	[ -L "$WORK/outlink-$kind.md" ]
	record "…and the link stays a link ($kind)" $?
done
check "ORIGINAL" "$(cat "$WORK/outlink/outside/victim.md")" "…its existing target is unchanged"
[ ! -e "$WORK/outlink/outside/planted.md" ]
record "…and a dangling link's target is not created" $?

# --- Golden renders ---
# Byte-compare against the committed expected output. `auth` also carries the two shapes worth
# naming separately, so a failure says which one moved.

for st in auth e2e zero css-tokens; do
	run "$st" --config "$CONFIG" --template "$STACKS/$st.md" --out "$WORK/$st.md"
	expect_exit "golden: $st renders successfully" 0
	cmp -s "$WORK/$st.md" "$FIX/expected-$st.md"
	status=$?
	detail=""
	[ "$status" -eq 0 ] || detail=$(diff "$FIX/expected-$st.md" "$WORK/$st.md" | head -20)
	record "golden: $st renders byte-identical to the committed fixture" $status "$detail"
done

# auth: {{AUTH_PATHS}} sits alone on its own line inside the frontmatter and expands to a YAML
# list block — two-space indent, single-quoted, one item per line, no trailing blank.
run auth --config "$CONFIG" --template "$STACKS/auth.md" --out "$WORK/auth.md"
expect_exit "auth renders" 0
head -5 "$WORK/auth.md" >"$WORK/auth-head"
printf -- "---\npaths:\n  - 'src/routes/auth/**'\n  - 'src/hooks.server.ts'\n---\n" >"$WORK/auth-head-expected"
cmp -s "$WORK/auth-head" "$WORK/auth-head-expected"
record "auth: {{AUTH_PATHS}} becomes an indented, single-quoted YAML list block" $? \
	"$(cat "$WORK/auth-head")"

# A single quote inside a glob is doubled — YAML's single-quoted scalar rule. Without it the
# rendered frontmatter does not parse, which is invisible until a rule silently binds nothing.
jq '.stackConfig.auth.authPaths = ["src/o'"'"'dd/**"]' "$CONFIG" >"$WORK/auth-quote.json"
run auth --config "$WORK/auth-quote.json" --template "$STACKS/auth.md" --out "$WORK/auth-quote.md"
expect_exit "auth renders a glob containing an apostrophe" 0
grep -qF "  - 'src/o''dd/**'" "$WORK/auth-quote.md"
record "auth: an apostrophe in a glob is doubled (valid single-quoted YAML)" $?

# e2e: digit-bearing token names, and "none" is a legitimate recorded value — not a missing one.
run e2e --config "$CONFIG" --template "$STACKS/e2e.md" --out "$WORK/e2e.md"
expect_exit "e2e renders" 0
grep -qF "  - 'apps/e2e/**'" "$WORK/e2e.md"
record "e2e: the digit-bearing {{E2E_DIR}} is substituted in frontmatter" $?
grep -qF '# E2E Test Rules (Playwright)' "$WORK/e2e.md"
record "e2e: {{E2E_FRAMEWORK}} is substituted in a heading" $?
grep -qF 'Run it with `pnpm test:e2e`' "$WORK/e2e.md"
record "e2e: {{E2E_TEST_CMD}} is substituted" $?
grep -qF '`none` if the project has one' "$WORK/e2e.md"
record "e2e: the literal value \"none\" renders as itself, not as a missing answer" $?

# zero: the same token in several places, all of them substituted.
run zero --config "$CONFIG" --template "$STACKS/zero.md" --out "$WORK/zero.md"
expect_exit "zero renders" 0
expect_out "zero reports every occurrence, not every distinct token" "3 distinct, 6 occurrence(s)"
zero_hits=$(grep -oF 'apps/web/src/lib/zero' "$WORK/zero.md" | wc -l | tr -d ' ')
[ "$zero_hits" = "3" ]
record "zero: every {{ZERO_LIB_DIR}} outside the stripped comment is substituted" $? \
	"expected 3 occurrences of the value, found $zero_hits"

# --- Every shipped pack renders clean against the fixture config ---
# The mapping table has to cover every token every shipped template uses; a new pack with an
# unmapped token fails here rather than in a consuming project.

for template in "$STACKS"/*.md; do
	st=$(basename "$template" .md)
	run "$st" --config "$CONFIG" --template "$template" --out "$WORK/all-$st.md"
	expect_exit "every shipped pack renders: $st" 0
	grep -qE '\{\{[A-Z0-9_]+\}\}' "$WORK/all-$st.md"
	status=$?
	[ "$status" -ne 0 ]
	record "every shipped pack renders: $st leaves no {{TOKEN}} behind" $?
done

# --- The `## Reviewer` contract survives the render byte-for-byte ---
# /pdex:review parses the heading and its guard comment out of the project's copy.

for st in auth zero e2e css-tokens; do
	tmpl_block=$(grep -A1 'pdex:review reads this heading' "$STACKS/$st.md")
	out_block=$(grep -A1 'pdex:review reads this heading' "$WORK/all-$st.md")
	[ -n "$tmpl_block" ] && [ "$tmpl_block" = "$out_block" ]
	record "$st: the guard comment and '## Reviewer' survive byte-for-byte" $?
done

# Reads the renders the every-pack loop made. A whitespace run compares as one space, so a wrap may
# fall anywhere.
for template in "$STACKS"/*.md; do
	st=$(basename "$template" .md)
	reviewer_para=$(awk '
		seen && /^[[:space:]]*$/ { if (para != "") exit; next }
		seen { para = para " " $0 }
		/^## Reviewer$/ { seen = 1 }
		END { gsub(/[[:space:]]+/, " ", para); sub(/^ /, "", para); sub(/ $/, "", para); print para }' \
		"$WORK/all-$st.md")
	case "$reviewer_para" in
		"Only with the pdex plugin: "*"Without the plugin, skip this section.") status=0 ;;
		*) status=1 ;;
	esac
	record "$st: the rendered reviewer paragraph opens with the plugin and ends with the skip sentence" \
		$status "paragraph: $reviewer_para"
done

# --- The authoring comment: stripped, and only ever the pack's own ---

grep -q 'placeholders:' "$WORK/all-auth.md"
status=$?
[ "$status" -ne 0 ]
record "auth: the multi-line authoring comment preceding the frontmatter is stripped" $?
head -1 "$WORK/all-auth.md" | grep -q '^---$'
record "auth: the rendered file therefore opens with the frontmatter" $?

grep -q 'placeholders:' "$WORK/all-e2e.md"
status=$?
[ "$status" -ne 0 ]
record "e2e: its four-line authoring comment is stripped too" $?

run auth --config "$CONFIG" --template "$STACKS/auth.md" --out "$WORK/auth2.md"
expect_out "the summary reports the strip" "authoring comment stripped: yes"

# A pack with no authoring comment keeps its first line and says so.
write_pack "$WORK/nocomment.md" "---
paths:
  - '{{TOKEN_FILE}}'
---

# No Authoring Comment Here

Tokens: {{TOKEN_FILE}}"
run css-tokens --config "$CONFIG" --template "$WORK/nocomment.md" --out "$WORK/nocomment-out.md"
expect_exit "a pack with no authoring comment renders" 0
expect_out "…and the summary says nothing was stripped" "authoring comment stripped: no"
head -1 "$WORK/nocomment-out.md" | grep -q '^---$'
record "…and its first line is preserved" $?

# --- Literal substitution: values carrying sed/awk/shell metacharacters ---
# `migrateCmd` is a whole shell command by design, so this is the realistic worst case.

NASTY='pnpm gen && sed "s/a&b/\1/" '"'"'q'"'"' "d" {{weird}} \back\slash /abs/path/'
jq --arg v "$NASTY" '.stackConfig.drizzle.migrateCmd = $v' "$CONFIG" >"$WORK/nasty.json"
run drizzle --config "$WORK/nasty.json" --template "$STACKS/drizzle.md" --out "$WORK/nasty.md"
expect_exit "a value full of metacharacters renders" 0
grep -qF "$NASTY" "$WORK/nasty.md"
record "a value with & \\1 / quotes and a literal {{weird}} lands byte-exact" $? \
	"$(grep -n 'pnpm gen' "$WORK/nasty.md" | head -2)"
grep -qF '{{weird}}' "$WORK/nasty.md"
record "a lowercase {{mustache}} inside a value is not mistaken for a leftover token" $?

# Substitution is order-independent: a value containing another pack token's text is not
# re-scanned. (MIGRATE_CMD's value mentions {{PUSH_CMD}}; PUSH_CMD is substituted in the same pass.)
jq '.stackConfig.drizzle.migrateCmd = "echo {{PUSH_CMD}} first"' "$CONFIG" >"$WORK/order.json"
run drizzle --config "$WORK/order.json" --template "$STACKS/drizzle.md" --out "$WORK/order.md"
expect_exit "a value naming another token still renders" 6
grep -qF 'echo {{PUSH_CMD}} first' "$WORK/order.md"
record "…and that other token is NOT expanded inside the value (single pass, no rescan)" $?
expect_err "…the self-check reports the survivor rather than shipping it silently" "survived into"

# --- Idempotency ---

run zero --config "$CONFIG" --template "$STACKS/zero.md" --out "$WORK/idem1.md"
expect_exit "idempotency: first render" 0
run zero --config "$CONFIG" --template "$STACKS/zero.md" --out "$WORK/idem2.md"
expect_exit "idempotency: second render" 0
cmp -s "$WORK/idem1.md" "$WORK/idem2.md"
record "rendering twice produces byte-identical output" $?

# Re-rendering over an existing output overwrites it in place rather than appending.
run zero --config "$CONFIG" --template "$STACKS/zero.md" --out "$WORK/idem1.md"
cmp -s "$WORK/idem1.md" "$WORK/idem2.md"
record "re-rendering onto an existing file replaces it, byte-identical" $?

# --- Output path handling ---

run css-tokens --config "$CONFIG" --template "$STACKS/css-tokens.md" \
	--out "$WORK/made/up/dirs/css-tokens.md"
expect_exit "a missing output directory is created" 0
[ -f "$WORK/made/up/dirs/css-tokens.md" ]
record "…and the file lands there" $?

# --- Error: config unreadable ---

run css-tokens --config "$WORK/absent.json" --template "$STACKS/css-tokens.md" --out "$WORK/e.md"
expect_exit "a missing config exits 2" 2
expect_err "…and names the file" "cannot read config: $WORK/absent.json"

# --- Error: config unparseable ---

printf '{ "stackConfig": { "css-tokens": { "tokenFile": "x" } },\n' >"$WORK/broken.json"
run css-tokens --config "$WORK/broken.json" --template "$STACKS/css-tokens.md" --out "$WORK/e.md"
expect_exit "an unparseable config exits 2" 2
expect_err "…and names the file" "config is not valid JSON: $WORK/broken.json"
expect_err "…and quotes jq's own error" "jq: "

# --- Error: no stackConfig entry for this stack ---

jq 'del(.stackConfig.zero)' "$CONFIG" >"$WORK/nozero.json"
run zero --config "$WORK/nozero.json" --template "$STACKS/zero.md" --out "$WORK/e.md"
expect_exit "a stack with no stackConfig entry exits 3" 3
expect_err "…and says which stack" "no stackConfig entry for stack 'zero'"
expect_err "…and lists the stacks that do have one" "stacks that do have one:"
expect_err "…naming a real one" "drizzle"
[ ! -f "$WORK/e.md" ]
record "…and writes nothing" $?

# --- Error: a token with no recorded value ---

jq 'del(.stackConfig.drizzle.pushCmd)' "$CONFIG" >"$WORK/nopush.json"
run drizzle --config "$WORK/nopush.json" --template "$STACKS/drizzle.md" --out "$WORK/e.md"
expect_exit "a template token with no recorded value exits 4" 4
expect_err "…and names the token" "{{PUSH_CMD}}"
expect_err "…and the config key that feeds it" "stackConfig.drizzle.pushCmd"
[ ! -f "$WORK/e.md" ]
record "…and writes nothing" $?

# `null` is a recorded decline everywhere else in this config, but a placeholder can't use one —
# a glob has no null form. It reads as unanswered, exactly as absence does.
jq '.stackConfig.drizzle.pushCmd = null' "$CONFIG" >"$WORK/nullpush.json"
run drizzle --config "$WORK/nullpush.json" --template "$STACKS/drizzle.md" --out "$WORK/e.md"
expect_exit "a null token value exits 4 as well" 4
expect_err "…naming the same key" "stackConfig.drizzle.pushCmd"

# Several missing at once are all listed, so the skill asks once rather than once per re-run.
jq 'del(.stackConfig.drizzle.pushCmd) | del(.stackConfig.drizzle.migrateCmd)' "$CONFIG" \
	>"$WORK/nopush2.json"
run drizzle --config "$WORK/nopush2.json" --template "$STACKS/drizzle.md" --out "$WORK/e.md"
expect_exit "two missing values still exit 4" 4
expect_err "…and both are listed" "2 token(s) have no recorded value"
expect_err "…the first by name" "{{MIGRATE_CMD}}"
expect_err "…the second by name" "{{PUSH_CMD}}"

# A token the mapping table doesn't know is the same failure with a different cause, said plainly.
write_pack "$WORK/unknown-token.md" "---
paths:
  - '{{TOKEN_FILE}}'
---

# Unknown

{{TOTALLY_UNKNOWN}}"
run css-tokens --config "$CONFIG" --template "$WORK/unknown-token.md" --out "$WORK/e.md"
expect_exit "an unmapped token exits 4" 4
expect_err "…and says no config key maps to it" "no config key maps to this token"
expect_err "…naming the token" "{{TOTALLY_UNKNOWN}}"

# A yamllist token fed a scalar is a config-shape error, not a crash.
jq '.stackConfig.auth.authPaths = "src/routes/auth/**"' "$CONFIG" >"$WORK/authscalar.json"
run auth --config "$WORK/authscalar.json" --template "$STACKS/auth.md" --out "$WORK/e.md"
expect_exit "{{AUTH_PATHS}} fed a string instead of an array exits 4" 4
expect_err "…and says what it needs" "must be a JSON array"

jq '.stackConfig.auth.authPaths = []' "$CONFIG" >"$WORK/authempty.json"
run auth --config "$WORK/authempty.json" --template "$STACKS/auth.md" --out "$WORK/e.md"
expect_exit "{{AUTH_PATHS}} fed an empty array exits 4" 4
expect_err "…and says a paths: block needs an entry" "empty array"

# --- Error: template corruption ---

printf -- '---\npaths:\n  - %s\n---\n\n# No reviewer heading here\n' "'src/**'" >"$WORK/noreviewer.md"
run css-tokens --config "$CONFIG" --template "$WORK/noreviewer.md" --out "$WORK/e.md"
expect_exit "a template with no '## Reviewer' heading exits 5" 5
# Named specifically: a missing heading and a missing guard comment both exit 5, so without the
# exact message the two cases are indistinguishable and either check could be dead.
expect_err "…and calls it corruption, naming the missing heading" "no exact '## Reviewer' heading"
expect_err "…and says it refused to render" "Nothing was written"
[ ! -f "$WORK/e.md" ]
record "…and really writes nothing" $?

{
	echo "---"
	echo "paths:"
	echo "  - 'src/**'"
	echo "---"
	echo ""
	echo "# Guardless"
	echo ""
	echo "## Reviewer"
	echo ""
	echo "Changes here are reviewed by \`reviewer-api\`."
} >"$WORK/noguard.md"
run css-tokens --config "$CONFIG" --template "$WORK/noguard.md" --out "$WORK/e.md"
expect_exit "a '## Reviewer' with no guard comment above it exits 5" 5
expect_err "…and says which line it looked at" "no guard comment directly above"
[ ! -f "$WORK/e.md" ]
record "…and writes nothing" $?

# --- Warning: a recorded stackConfig key the template doesn't use ---

jq '.stackConfig.drizzle.legacyKey = "left over from an older pack"' "$CONFIG" >"$WORK/orphan.json"
run drizzle --config "$WORK/orphan.json" --template "$STACKS/drizzle.md" --out "$WORK/orphan.md"
expect_exit "an unmapped stackConfig key is a warning, not an error" 0
expect_out "…named on stdout as a warning" "warning: recorded but unused: stackConfig.drizzle.legacyKey"
[ -f "$WORK/orphan.md" ]
record "…and the pack still renders" $?

# The other half: a key that maps fine but whose token the template has dropped.
write_pack "$WORK/half-svelte.md" "---
paths:
  - '{{SERVICE_LAYER_DIR}}/**'
---

# Half a pack

Services live in {{SERVICE_LAYER_DIR}}."
run svelte5 --config "$CONFIG" --template "$WORK/half-svelte.md" --out "$WORK/half.md"
expect_exit "a mapped key whose token the template dropped is a warning" 0
expect_out "…naming the key and its token" \
	"warning: recorded but unused: stackConfig.svelte5.appSrcDir -> {{APP_SRC_DIR}}"

# --- --check-paths ---

REPO="$WORK/repo"
mkdir -p "$REPO/src/routes/auth/login" "$REPO/src/lib"
printf 'x\n' >"$REPO/src/routes/auth/login/+page.svelte"
printf 'x\n' >"$REPO/src/hooks.server.ts"
printf 'x\n' >"$REPO/src/lib/keep.ts"
git -C "$REPO" init -q
git -C "$REPO" add -A >/dev/null 2>&1

# Both globs bind: `src/routes/auth/**` needs :(glob) semantics to span the nested directory.
run auth --config "$CONFIG" --template "$STACKS/auth.md" --out "$WORK/cp-ok.md" \
	--check-paths --project-root "$REPO"
expect_exit "--check-paths exits 0 when every glob binds" 0
expect_out "…and reports the counts" "paths checked: 2 bound / 0 unbound"

# One binds, one doesn't — the non-binding one is named, and the exit code is distinct.
jq '.stackConfig.auth.authPaths = ["src/routes/auth/**", "src/nowhere/**"]' "$CONFIG" \
	>"$WORK/cp-half.json"
run auth --config "$WORK/cp-half.json" --template "$STACKS/auth.md" --out "$WORK/cp-half.md" \
	--check-paths --project-root "$REPO"
expect_exit "a non-binding glob is exit 7, a warning and not a failure" 7
expect_out "…with both counts" "paths checked: 1 bound / 1 unbound"
expect_out "…naming the entry that binds nothing" "src/nowhere/**"
expect_not_out "…and not the one that binds" "- src/routes/auth/**"
# A rule with one bound entry still loads for it; saying it binds nothing sent readers after a rule
# that works.
expect_out "…and says the rule still loads for the entry that binds" "the rule still loads for its 1 bound entry"
expect_not_out "…never that it never loads" "never loads"
expect_out "…and an entry-count mismatch names both counts" "entry count (0 vs 2)"
[ -f "$WORK/cp-half.md" ]
record "…and the rendered file is still written (the skill owns the conversation)" $?

jq '.stackConfig.auth.authPaths = ["src/nowhere/**", "src/elsewhere/**"]' "$CONFIG" \
	>"$WORK/cp-none.json"
run auth --config "$WORK/cp-none.json" --template "$STACKS/auth.md" --out "$WORK/cp-none.md" \
	--check-paths --project-root "$REPO"
expect_exit "a render binding no entry is exit 7 too" 7
expect_out "…and its bound count is 0" "paths checked: 0 bound / 2 unbound"

# git's DEFAULT pathspec matching is fnmatch without FNM_PATHNAME, where a single `*` happily
# spans directory separators — so `src/*.svelte` would "bind" a file three directories down and
# a genuinely dead glob would report healthy. `:(glob)` is what makes `*` stop at a `/` and `**`
# the thing that crosses one. Both directions, since only the strict one can catch the mutation.
jq '.stackConfig.auth.authPaths = ["src/*.svelte"]' "$CONFIG" >"$WORK/cp-shallow.json"
run auth --config "$WORK/cp-shallow.json" --template "$STACKS/auth.md" --out "$WORK/cp-shallow.md" \
	--check-paths --project-root "$REPO"
expect_exit "a single-* glob does not span directories (git :(glob) semantics)" 7
expect_out "…so the nested .svelte file does not bind it" "0 bound / 1 unbound"
expect_out "…and with nothing bound the rule never loads" "no entry binds a file, so the rule never loads"

jq '.stackConfig.auth.authPaths = ["src/**/*.svelte"]' "$CONFIG" >"$WORK/cp-deep.json"
run auth --config "$WORK/cp-deep.json" --template "$STACKS/auth.md" --out "$WORK/cp-deep.md" \
	--check-paths --project-root "$REPO"
expect_exit "…while ** does span them" 0
expect_out "…binding the same file" "1 bound / 0 unbound"

# A brand-new repo legitimately matches nothing: skip the whole check rather than report
# every entry as broken.
EMPTY="$WORK/empty-repo"
mkdir -p "$EMPTY"
git -C "$EMPTY" init -q
run auth --config "$CONFIG" --template "$STACKS/auth.md" --out "$WORK/cp-empty.md" \
	--check-paths --project-root "$EMPTY"
expect_exit "an empty repo skips the check and exits 0" 0
expect_out "…saying so on stdout" "paths checked: skipped"

NOGIT="$WORK/not-a-repo"
mkdir -p "$NOGIT"
run auth --config "$CONFIG" --template "$STACKS/auth.md" --out "$WORK/cp-nogit.md" \
	--check-paths --project-root "$NOGIT"
expect_exit "a non-git directory skips the check and exits 0" 0
expect_out "…saying so on stdout" "paths checked: skipped"

# Without the flag the render says the check did not run, rather than staying silent about it.
run auth --config "$CONFIG" --template "$STACKS/auth.md" --out "$WORK/cp-off.md"
expect_out "without --check-paths the summary says so explicitly" "paths checked: not requested"

# A path containing a shell metacharacter reaches git as one argv element, not as syntax.
mkdir -p "$REPO/we ird;dir"
printf 'x\n' >"$REPO/we ird;dir/f.ts"
git -C "$REPO" add -A >/dev/null 2>&1
jq '.stackConfig.auth.authPaths = ["we ird;dir/**", "$(touch '"$WORK"'/pwned)/**"]' "$CONFIG" \
	>"$WORK/cp-inject.json"
run auth --config "$WORK/cp-inject.json" --template "$STACKS/auth.md" --out "$WORK/cp-inject.md" \
	--check-paths --project-root "$REPO"
expect_exit "an injection-shaped glob is checked, not executed" 7
expect_out "…the spaced/semicolon path binds, the injection one does not" "1 bound / 1 unbound"
[ ! -f "$WORK/pwned" ]
record "…and nothing was executed as a side effect" $?

# A shipped pack rendered against an alias-valued token, which is the shape a real project records
# when the interview accepts an import specifier. svelte5 routes reviewer-svelte over the service
# layer through its own `paths:` entry, so the alias costs that directory its reviewer entirely.
SVREPO="$WORK/svelte-repo"
mkdir -p "$SVREPO/apps/web/src/lib/components" "$SVREPO/apps/web/src/lib/stores" \
	"$SVREPO/apps/web/src/lib/services"
printf 'x\n' >"$SVREPO/apps/web/src/lib/components/Widget.svelte"
printf 'x\n' >"$SVREPO/apps/web/src/lib/stores/session.context.svelte.ts"
printf 'x\n' >"$SVREPO/apps/web/src/lib/services/api.ts"
git -C "$SVREPO" init -q
git -C "$SVREPO" add -A >/dev/null 2>&1

run svelte5 --config "$CONFIG" --template "$STACKS/svelte5.md" --out "$WORK/cp-svelte.md" \
	--check-paths --project-root "$SVREPO"
expect_exit "svelte5's path-form service layer binds" 0
expect_out "…and every entry it declares binds, the service one included" "5 bound / 0 unbound"

# --- A stackConfig key carrying a space must not answer for a different key ---
# stackConfig keys are user-written JSON, and the presence/type/length facts are read back as
# whitespace-separated fields. Put the key anywhere but last and `e2eDir extra` shifts every field
# left, so the lookup for the REAL `e2eDir` matches that line instead — reporting a recorded value
# as absent (exit 4) or claiming the wrong type for it. The extra key maps to no token, so the only
# correct outcome is that it changes nothing.
#
# The decoy is inserted FIRST, not appended: the lookup stops at its first match, so with the decoy
# after the real key the wrong line is never reached and the fixture proves nothing. That is how
# this case passed against a deliberately broken field order on the first attempt.
jq '.stackConfig.e2e = ({"e2eDir extra": "decoy"} + .stackConfig.e2e)' "$CONFIG" >"$WORK/spacey-key.json"
run e2e --config "$WORK/spacey-key.json" --template "$STACKS/e2e.md" --out "$WORK/spacey.md"
expect_exit "a space-bearing stackConfig key does not make a real key read as unrecorded" 0
expect_out "…and it is reported as recorded-but-unused, not silently dropped" \
	"warning: recorded but unused: stackConfig.e2e.e2eDir extra"

jq '.stackConfig.svelte5.serviceLayerDir = "$lib/services"' "$CONFIG" >"$WORK/cp-alias.json"
run svelte5 --config "$WORK/cp-alias.json" --template "$STACKS/svelte5.md" \
	--out "$WORK/cp-alias.md" --check-paths --project-root "$SVREPO"
expect_exit "the same value as a build-time alias is exit 7" 7
expect_out "…with only that entry unbound" "4 bound / 1 unbound"
expect_out "…named as the rendered glob, so the skill can re-ask the token behind it" \
	"warning:   - \$lib/services/**"

# react's service entry sits beside a broad `{{APP_SRC_DIR}}/**`, so the layout that makes it
# redundant is the common one — and a redundant entry is only free while it still binds. Pinned at
# the shape where the service layer is nested inside the app source: four entries, nothing unbound.
RREPO="$WORK/react-repo"
mkdir -p "$RREPO/apps/admin/src/services"
printf 'x\n' >"$RREPO/apps/admin/src/App.tsx"
printf 'x\n' >"$RREPO/apps/admin/src/legacy.jsx"
printf 'x\n' >"$RREPO/apps/admin/src/services/api.ts"
git -C "$RREPO" init -q
git -C "$RREPO" add -A >/dev/null 2>&1

run react --config "$CONFIG" --template "$STACKS/react.md" --out "$WORK/cp-react.md" \
	--check-paths --project-root "$RREPO"
expect_exit "react's service entry costs no exit 7 when it nests inside the app source" 0
expect_out "…every entry binding, the nested service one included" "4 bound / 0 unbound"

# --- Which unbound entries are actually a QUESTION ---
# Three unbound entries, three different dispositions. The repo here has a component but no context
# module and no stores directory, and its config records an alias for the service layer.
CLSREPO="$WORK/classify-repo"
mkdir -p "$CLSREPO/apps/web/src/lib/components"
printf 'x\n' >"$CLSREPO/apps/web/src/lib/components/Widget.svelte"
git -C "$CLSREPO" init -q
git -C "$CLSREPO" add -A >/dev/null 2>&1

run svelte5 --config "$WORK/cp-alias.json" --template "$STACKS/svelte5.md" \
	--out "$WORK/cls.md" --check-paths --project-root "$CLSREPO"
expect_exit "a mixed set of unbound entries is still exit 7" 7
expect_out "a literal entry is marked as having no token to re-ask" \
	"**/*.context.svelte.ts [literal entry"
expect_out "a token that bound a sibling entry is named as already answered" \
	"apps/web/src/lib/stores/** [from {{APP_SRC_DIR}}, which binds another entry"
expect_out "a token whose every entry is unbound is named bare" \
	"\$lib/services/** [from {{SERVICE_LAYER_DIR}}]"
expect_out "…and only that token is put up for re-asking" "re-ask: SERVICE_LAYER_DIR"
expect_not_out "…not the token a sibling entry proved right" "re-ask: APP_SRC_DIR"

# The same pack against a repo where every directory exists: nothing to re-ask, said explicitly
# rather than by omission, so a caller can tell the answer from a missing line.
run svelte5 --config "$CONFIG" --template "$STACKS/svelte5.md" --out "$WORK/cls-ok.md" \
	--check-paths --project-root "$SVREPO"
expect_exit "a fully bound render is exit 0" 0
expect_out "…and says the re-ask set is empty" "re-ask: none"

# An unbound LITERAL entry on its own is a report, never a question — the state a pack's own
# conventions produce (a project with no context modules) and the one that used to name no token.
write_pack "$WORK/literal-only.md" "---
paths:
  - '**/*.nothing-binds-this'
---

# Literal only

No token here."
run svelte5 --config "$CONFIG" --template "$WORK/literal-only.md" --out "$WORK/lit.md" \
	--check-paths --project-root "$SVREPO"
expect_exit "a pack whose only unbound entry is literal still reports exit 7" 7
expect_out "…and names nothing to re-ask" "re-ask: none"

# --- An apostrophe in a value, and the frontmatter it lands in ---
# A scalar substituted into a template's PRE-QUOTED entry (`  - '{{E2E_DIR}}/**'`) closes the
# quote early: `  - 'apps/o'brien/**'` is not YAML, and nothing downstream reads YAML, so the
# render exited 0 and the pack shipped broken. The occurrence inside the single-quoted scalar is
# escaped YAML's own way; every other occurrence stays byte-exact.

write_pack "$WORK/quote-pack.md" "---
paths:
  - '{{E2E_DIR}}/**'
  - \"{{E2E_DIR}}/fixtures/**\"
---

# Quoting

The suite lives in {{E2E_DIR}}, and the docs say '{{E2E_DIR}}' too."

jq --arg d "apps/o'brien" '.stackConfig.e2e.e2eDir = $d' "$CONFIG" >"$WORK/quote.json"
run e2e --config "$WORK/quote.json" --template "$WORK/quote-pack.md" --out "$WORK/quote-out.md"
expect_exit "a value containing an apostrophe renders" 0
grep -qxF "  - 'apps/o''brien/**'" "$WORK/quote-out.md"
record "…doubling the apostrophe inside the single-quoted frontmatter entry" $?
grep -qxF "  - 'apps/o'brien/**'" "$WORK/quote-out.md"
[ $? -ne 0 ]
record "…never writing the unescaped form, which is frontmatter that cannot parse" $?
quote_count=$(sed -n '3p' "$WORK/quote-out.md" | tr -cd "'" | wc -c | tr -d ' ')
[ "$((quote_count % 2))" -eq 0 ]
record "…so the rendered entry's single quotes are balanced" $? "count: $quote_count"
grep -qxF "  - \"apps/o'brien/fixtures/**\"" "$WORK/quote-out.md"
record "…a double-quoted entry is untouched — the escape is single-quote-only" $?
grep -qF "The suite lives in apps/o'brien, and the docs say 'apps/o'brien' too." "$WORK/quote-out.md"
record "…and every body occurrence stays byte-exact, apostrophes in the prose included" $?

# An apostrophe in the FRONTMATTER's own prose is not a quote: `description: the team's {{TOKEN}}`
# leaves an odd count of apostrophes ahead of the occurrence without opening any scalar, so a parity
# count doubled the value's apostrophes in a context that has no escape — wrong bytes, exit 0. The
# doubling needs the occurrence to actually sit between an opening quote that starts the value and a
# closing one after it.

write_pack "$WORK/prose-quote-pack.md" "---
paths:
  - '{{E2E_DIR}}/**'
description: the team's {{E2E_DIR}} suite
comment: don't put {{E2E_DIR}} in 'quotes'
dir: '{{E2E_DIR}}'
---

# Prose

Body: {{E2E_DIR}}"

run e2e --config "$WORK/quote.json" --template "$WORK/prose-quote-pack.md" \
	--out "$WORK/prose-quote-out.md"
expect_exit "a frontmatter carrying prose apostrophes renders" 0
grep -qxF "description: the team's apps/o'brien suite" "$WORK/prose-quote-out.md"
record "a prose apostrophe ahead of the token does not make the value's apostrophe double" $? \
	"$(sed -n '4p' "$WORK/prose-quote-out.md")"
grep -qxF "comment: don't put apps/o'brien in 'quotes'" "$WORK/prose-quote-out.md"
record "…not even when a quoted word follows the occurrence on the same line" $? \
	"$(sed -n '5p' "$WORK/prose-quote-out.md")"
grep -qxF "  - 'apps/o''brien/**'" "$WORK/prose-quote-out.md"
record "…while a genuinely quoted list entry still doubles" $?
grep -qxF "dir: 'apps/o''brien'" "$WORK/prose-quote-out.md"
record "…and so does a quoted mapping value" $?
grep -qxF "Body: apps/o'brien" "$WORK/prose-quote-out.md"
record "…and the body is byte-exact as ever" $?

# --- A single-quoted scalar inside a YAML FLOW sequence ---
# `paths: ['{{TOK}}/**']` is the same quoted scalar the block form writes, one line shorter. The
# enclosing-pair test only recognized the block openers, so a value carrying an apostrophe was NOT
# escaped there: the pack rendered frontmatter that does not parse, at exit 0 — the exact silent
# corruption the escape exists to prevent, in a shape round 1 had already fixed for block lists.

write_pack "$WORK/flow-pack.md" "---
paths: ['{{E2E_DIR}}/**', '{{E2E_DIR}}/fixtures/**']
dir: [ '{{E2E_DIR}}' ]
description: the team's {{E2E_DIR}} suite
note: [draft] don't put {{E2E_DIR}} in 'quotes'
---

# Flow

Body: {{E2E_DIR}}"

run e2e --config "$WORK/quote.json" --template "$WORK/flow-pack.md" --out "$WORK/flow-out.md"
expect_exit "a flow-sequence frontmatter renders" 0
grep -qxF "paths: ['apps/o''brien/**', 'apps/o''brien/fixtures/**']" "$WORK/flow-out.md"
record "…both items of the flow sequence are escaped — the one after '[' and the one after ','" $? \
	"$(sed -n '2p' "$WORK/flow-out.md")"
grep -qF "paths: ['apps/o'brien/**'" "$WORK/flow-out.md"
[ $? -ne 0 ]
record "…never the unescaped form, which is frontmatter that cannot parse" $?
flow_quotes=$(sed -n '2p' "$WORK/flow-out.md" | tr -cd "'" | wc -c | tr -d ' ')
[ "$((flow_quotes % 2))" -eq 0 ]
record "…so the rendered flow entry's single quotes are balanced" $? "count: $flow_quotes"
grep -qxF "dir: [ 'apps/o''brien' ]" "$WORK/flow-out.md"
record "…a spaced single-item flow sequence escapes too" $?

# Both halves of the flow test are required, or prose starts escaping: round 2's rule is that an
# apostrophe in frontmatter PROSE opens nothing, and a bracket in prose must not change that.
grep -qxF "description: the team's apps/o'brien suite" "$WORK/flow-out.md"
record "…while a prose apostrophe on a bracket-free line still escapes nothing" $? \
	"$(sed -n '4p' "$WORK/flow-out.md")"
grep -qxF "note: [draft] don't put apps/o'brien in 'quotes'" "$WORK/flow-out.md"
record "…and neither does one on a line whose bracket is prose, not a flow sequence" $? \
	"$(sed -n '5p' "$WORK/flow-out.md")"
grep -qxF "Body: apps/o'brien" "$WORK/flow-out.md"
record "…and the body is byte-exact as ever" $?

run --help
expect_out "--help states what encloses an escaped occurrence, not merely that one precedes it" \
	"between an opening"
expect_out "--help states the flow-sequence half of the rule it implements" \
	"flow sequence"
expect_out "--help says --check-paths reads both YAML list forms" "Both YAML list"

# --- --check-paths reads a FLOW sequence too ---
# The reader needed `paths:` alone on its line, so a flow sequence produced NO entries: the check
# reported `0 bound / 0 unbound` and exited 0 for a pack whose globs bind nothing — the silent
# success the check exists to prevent, reached by writing the list the other legal way. The
# brace-glob item is the comma-splitting guard: split naively it becomes two entries that name
# nothing, and the warning would report globs the pack never contained.

write_pack "$WORK/flow-paths-pack.md" "---
paths: ['{{E2E_DIR}}/**', 'src/nowhere/**', 'src/{lib,nowhere}/**']
---

# Flow paths

The suite lives in {{E2E_DIR}}."

jq '.stackConfig.e2e.e2eDir = "src/routes/auth"' "$CONFIG" >"$WORK/flow-paths.json"
run e2e --config "$WORK/flow-paths.json" --template "$WORK/flow-paths-pack.md" \
	--out "$WORK/flow-paths-out.md" --check-paths --project-root "$REPO"
expect_exit "a flow-form paths: with a non-binding entry is exit 7, not a silent pass" 7
expect_out "…every item is checked, not none of them" "paths checked: 1 bound / 2 unbound"
expect_out "…naming the entry that binds nothing" "warning:   - src/nowhere/**"
expect_out "…and the brace glob as ONE entry, comma intact" "warning:   - src/{lib,nowhere}/**"
# Exact lines, because the split halves are substrings of the entry that must be reported whole.
printf '%s\n' "$RP_OUT" | grep -qxF 'warning:   - src/{lib'
[ $? -ne 0 ]
record "…never split at the comma inside the quoted scalar" $?
printf '%s\n' "$RP_OUT" | grep -qxF 'warning:   - nowhere}/**'
[ $? -ne 0 ]
record "…in either half" $?
warn_entries=$(printf '%s\n' "$RP_OUT" | grep -c '^warning:   - ')
[ "$warn_entries" = "2" ]
record "…so exactly two entries are reported, not three" $? "counted: $warn_entries"
expect_not_out "…and not the item that does bind" "warning:   - src/routes/auth/**"

# The binding half alone must still exit 0 — otherwise "flow entries are visible" could be
# satisfied by reporting every flow entry as broken.
write_pack "$WORK/flow-ok-pack.md" "---
paths: [ '{{E2E_DIR}}/**' ]
---

# Flow paths, all binding

The suite lives in {{E2E_DIR}}."

run e2e --config "$WORK/flow-paths.json" --template "$WORK/flow-ok-pack.md" \
	--out "$WORK/flow-ok-out.md" --check-paths --project-root "$REPO"
expect_exit "a spaced single-item flow sequence whose glob binds exits 0" 0
expect_out "…and is counted as one bound entry" "paths checked: 1 bound / 0 unbound"


# --- A CRLF template is a template ---
# The `^## Reviewer$` integrity check fails on a trailing `\r`, so every pack in an autocrlf clone
# was reported CORRUPT and `init` could render nothing at all there. Carriage returns are dropped in
# the one reading path every later stage works from, and the output is always LF — which is what
# makes the two renders comparable byte for byte rather than merely both succeeding.

for st in e2e auth; do
	awk '{ printf "%s\r\n", $0 }' "$STACKS/$st.md" >"$WORK/crlf-$st.md"
	grep -q "$(printf '\r')" "$WORK/crlf-$st.md"
	record "the CRLF copy of the $st template really carries carriage returns" $?

	run "$st" --config "$CONFIG" --template "$WORK/crlf-$st.md" --out "$WORK/crlf-$st-out.md"
	expect_exit "a CRLF $st template renders instead of being called corrupt" 0
	expect_not_out "…and is never diagnosed as a missing '## Reviewer'" "template is corrupt"

	run "$st" --config "$CONFIG" --template "$STACKS/$st.md" --out "$WORK/lf-$st-out.md"
	expect_exit "…its LF twin renders too" 0

	cmp -s "$WORK/crlf-$st-out.md" "$WORK/lf-$st-out.md"
	record "…and the two outputs are byte-identical" $? \
		"$(diff "$WORK/lf-$st-out.md" "$WORK/crlf-$st-out.md" | head -4)"
	! grep -q "$(printf '\r')" "$WORK/crlf-$st-out.md"
	record "…with no stray carriage return in the output — it is always LF" $?
done

# The integrity check still fires for a template that has genuinely lost the heading: normalizing
# line endings must not become "accept anything".
awk '{ printf "%s\r\n", $0 }' "$STACKS/e2e.md" | grep -v '^## Reviewer' >"$WORK/crlf-broken.md"
run e2e --config "$CONFIG" --template "$WORK/crlf-broken.md" --out "$WORK/crlf-broken-out.md"
expect_exit "a CRLF template that really has lost '## Reviewer' is still corrupt" 5
expect_err "…and says so" "no exact '## Reviewer' heading"
[ ! -f "$WORK/crlf-broken-out.md" ]
record "…and nothing was written" $?

# --- --check-paths reverses the escape before it tests a glob ---
# Reading `src/o''dd/**` straight out of correctly-rendered YAML tests a glob nobody wrote, so a
# healthy pack reported unbound and exit 7.

mkdir -p "$REPO/src/o'dd"
printf 'x\n' >"$REPO/src/o'dd/guard.ts"
git -C "$REPO" add -A >/dev/null 2>&1
jq --arg p "src/o'dd/**" '.stackConfig.auth.authPaths = [$p]' "$CONFIG" >"$WORK/cp-quote.json"
run auth --config "$WORK/cp-quote.json" --template "$STACKS/auth.md" --out "$WORK/cp-quote.md" \
	--check-paths --project-root "$REPO"
expect_exit "an apostrophe-bearing glob over a tracked file is bound, not exit 7" 0
expect_out "…and reported bound" "paths checked: 1 bound / 0 unbound"
grep -qxF "  - 'src/o''dd/**'" "$WORK/cp-quote.md"
record "…while the rendered YAML still carries the escaped form" $?

# The same, end to end, through the shipped e2e pack: scalar escaped on the way in, unescaped on
# the way back out.
mkdir -p "$REPO/apps/o'brien/tests"
printf 'x\n' >"$REPO/apps/o'brien/tests/a.spec.ts"
git -C "$REPO" add -A >/dev/null 2>&1
run e2e --config "$WORK/quote.json" --template "$STACKS/e2e.md" --out "$WORK/e2e-quote.md" \
	--check-paths --project-root "$REPO"
expect_exit "the shipped e2e pack renders an apostrophe-bearing e2eDir and checks it" 0
expect_out "…binding the tracked file under it" "paths checked: 1 bound / 0 unbound"

# The same round trip in FLOW form, which needs its own reading of the `''` escape: one unquote()
# serves both list forms, and this is what would go red if a second copy of it appeared.
write_pack "$WORK/flow-quote-paths-pack.md" "---
paths: ['{{E2E_DIR}}/**']
---

# Flow paths with a quote

The suite lives in {{E2E_DIR}}."

run e2e --config "$WORK/quote.json" --template "$WORK/flow-quote-paths-pack.md" \
	--out "$WORK/flow-quote-paths-out.md" --check-paths --project-root "$REPO"
expect_exit "a flow entry carrying an escaped apostrophe is read back unescaped" 0
expect_out "…so the tracked file under it binds" "paths checked: 1 bound / 0 unbound"
grep -qxF "paths: ['apps/o''brien/**']" "$WORK/flow-quote-paths-out.md"
record "…while the rendered flow entry still carries the escaped form" $?

# A flow item whose scalar ENDS in an apostrophe is the one shape where YAML's `''` escape and a
# naive parity count of quotes disagree: `['apps/quirk''', 'src/…']` renders three apostrophes in a
# row, and a reader that doesn't consume the escaped pair as a unit reads the closing quote as an
# opening one — the first item then swallows the comma and the SECOND entry (the one that binds)
# never reaches the check at all.
write_pack "$WORK/flow-tailquote-pack.md" "---
paths: ['{{E2E_DIR}}', 'src/routes/auth/**']
---

# Flow paths, tail quote

The suite lives in {{E2E_DIR}}."

jq --arg d "apps/quirk'" '.stackConfig.e2e.e2eDir = $d' "$CONFIG" >"$WORK/flow-tail.json"
run e2e --config "$WORK/flow-tail.json" --template "$WORK/flow-tailquote-pack.md" \
	--out "$WORK/flow-tail-out.md" --check-paths --project-root "$REPO"
grep -qxF "paths: ['apps/quirk''', 'src/routes/auth/**']" "$WORK/flow-tail-out.md"
record "the rendered flow line really carries the three-apostrophe run" $? \
	"$(sed -n '2p' "$WORK/flow-tail-out.md")"
expect_exit "a flow item ending in an escaped apostrophe is exit 7 for the entry that binds nothing" 7
expect_out "…with BOTH items seen: the tracked one binds, the quirky directory does not" \
	"paths checked: 1 bound / 1 unbound"
expect_out "…naming the unbound one with its apostrophe unescaped" "warning:   - apps/quirk'"
expect_not_out "…and never swallowing the second item into the first" \
	"warning:   - apps/quirk', 'src/routes/auth/**"

# --- --format: the project's formatter, run where its config applies ---
# A pack this script writes never reaches the format hook, so init lands it formatted; update
# Step 2's scratch render must come out byte-identical, or every reformatted line reads as a
# template gain. The fake formatter logs its cwd and argv, appends a marker, and rewrites the
# frontmatter globs, so a --check-paths that read the formatted file would count them unbound.
cat > "$WORK/fake-fmt.sh" <<'SH'
log=$(dirname "$0")/fmt.log
pwd -P > "$log"
for a in "$@"; do printf '%s\n' "$a" >> "$log"; done
sed 's#src/routes/auth#src/reformatted#' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
echo '<!-- fmt -->' >> "$1"
SH
cat > "$WORK/fail-fmt.sh" <<'SH'
echo '<!-- fmt -->' >> "$1"
echo 'cannot parse' >&2
exit 3
SH
fmtcfg() { # fmtcfg <name> <jq filter on .commands>
	jq ".runner = \"\" | .commands = ((.commands // {}) | $2)" "$CONFIG" > "$WORK/$1.json"
}
REPO_ABS=$(cd "$REPO" && pwd -P)
fmtcfg fmt ".formatFile = \"sh $WORK/fake-fmt.sh {file}\" | .formatExtensions = [\".ts\", \".md\"]"

run auth --config "$WORK/fmt.json" --template "$STACKS/auth.md" --out "$WORK/x.md" --format
expect_exit "--format without --project-root is a usage error" 1
expect_err "…and says what it needs" "--format requires --project-root"

run auth --config "$WORK/fmt.json" --template "$STACKS/auth.md" \
	--out "$REPO/.claude/rules/auth.md" --check-paths --project-root "$REPO" --format
expect_exit "--format with a configured formatter renders, exit 0" 0
expect_out "…and reports it formatted" "formatted: yes"
grep -qxF '<!-- fmt -->' "$REPO/.claude/rules/auth.md"
record "…and the formatted text is what lands at --out" $?
expect_out "--check-paths reads the render, not what the formatter made of it" "paths checked: 2 bound / 0 unbound"
[ "$(sed -n 1p "$WORK/fmt.log")" = "$REPO_ABS" ]
record "the formatter runs with --project-root as its working directory" $? "cwd: $(sed -n 1p "$WORK/fmt.log")"
case "$(sed -n 2p "$WORK/fmt.log")" in
	"$REPO_ABS/.claude/rules/.render-pack."*/auth.md) record "…on a copy under <project-root>/.claude/rules/" 0 ;;
	*) record "…on a copy under <project-root>/.claude/rules/" 1 "file: $(sed -n 2p "$WORK/fmt.log")" ;;
esac
[ -z "$(find "$REPO/.claude/rules" -name '.render-pack.*')" ]
record "…and the copy's temp directory is gone afterwards" $?

run auth --config "$WORK/fmt.json" --template "$STACKS/auth.md" \
	--out "$WORK/scratch-auth.md" --project-root "$REPO" --format
case "$(sed -n 2p "$WORK/fmt.log")" in
	"$REPO_ABS/.claude/rules/"*) record "a scratch --out outside the project is formatted inside it too" 0 ;;
	*) record "a scratch --out outside the project is formatted inside it too" 1 "file: $(sed -n 2p "$WORK/fmt.log")" ;;
esac
cmp -s "$WORK/scratch-auth.md" "$REPO/.claude/rules/auth.md"
record "…so the scratch render is byte-identical to the landed one" $?

mkdir -p "$WORK/bare/.claude"
run auth --config "$WORK/fmt.json" --template "$STACKS/auth.md" \
	--out "$WORK/bare-auth.md" --project-root "$WORK/bare" --format
expect_out "a scratch render into a project with no .claude/rules/ is formatted" "formatted: yes"
[ -d "$WORK/bare/.claude" ] && [ ! -e "$WORK/bare/.claude/rules" ]
record "…and leaves no .claude/rules/ folder behind" $? "$(find "$WORK/bare" | tr '\n' ' ')"
rm -rf "$WORK/bare/.claude"
run auth --config "$WORK/fmt.json" --template "$STACKS/auth.md" \
	--out "$WORK/bare-auth.md" --project-root "$WORK/bare" --format
[ ! -e "$WORK/bare/.claude" ]
record "…nor a .claude/ folder in a project that had none" $? "$(find "$WORK/bare" | tr '\n' ' ')"

run auth --config "$WORK/fmt.json" --template "$STACKS/auth.md" --out "$WORK/plain-auth.md"
expect_out "without --format the summary says so" "formatted: not requested"

fmtcfg fmt-inj ".formatFile = \"sh $WORK/fake-fmt.sh {file} ;touch PWNED *\" | .formatExtensions = [\".md\"]"
run auth --config "$WORK/fmt-inj.json" --template "$STACKS/auth.md" \
	--out "$WORK/inj.md" --project-root "$REPO" --format
[ ! -e "$REPO/PWNED" ] && grep -qxF ';touch' "$WORK/fmt.log"
record "a formatFile word is one argv element, never shell syntax (invariant 6)" $?
grep -qxF '*' "$WORK/fmt.log"
record "…and a glob character in it is passed literally, never expanded" $?

fmtcfg fmt-nomd ".formatFile = \"sh $WORK/fake-fmt.sh {file}\" | .formatExtensions = [\".ts\"]"
run auth --config "$WORK/fmt-nomd.json" --template "$STACKS/auth.md" \
	--out "$WORK/nomd.md" --project-root "$REPO" --format
expect_out "formatExtensions without .md skips the formatter" "formatted: skipped (commands.formatExtensions does not list .md)"
cmp -s "$WORK/nomd.md" "$WORK/plain-auth.md"
record "…and writes the render as rendered" $?

fmtcfg fmt-none "del(.formatFile) | .formatExtensions = [\".md\"]"
run auth --config "$WORK/fmt-none.json" --template "$STACKS/auth.md" \
	--out "$WORK/none.md" --project-root "$REPO" --format
expect_out "no commands.formatFile skips the formatter" "formatted: skipped (no commands.formatFile)"

fmtcfg fmt-fail ".formatFile = \"sh $WORK/fail-fmt.sh {file}\" | .formatExtensions = [\".md\"]"
run auth --config "$WORK/fmt-fail.json" --template "$STACKS/auth.md" \
	--out "$WORK/fail.md" --project-root "$REPO" --format
expect_exit "a formatter that fails does not fail the render" 0
expect_out "…it is reported with its exit code and output" "formatted: failed (exit 3), so the render is written unformatted: cannot parse"
cmp -s "$WORK/fail.md" "$WORK/plain-auth.md"
record "…and what lands is the render, not the failed formatter's half-work" $?

# --- The mapping table is read from ../references/config-schema.md, not carried ---
# An install that lost the reference (or a script copied somewhere on its own) must fail loudly with
# its own code rather than render with an empty mapping, which would leave every {{TOKEN}} unbound
# and report the failure as a config problem. --help still has to work without it: the skills are
# told to run --help first, so that path cannot depend on the reference resolving.

orphan="$WORK/orphan/scripts"
mkdir -p "$orphan"
cp "$SCRIPT" "$orphan/render-pack.sh"

# A config that would render cleanly, so the missing reference is the only thing under test.
cat > "$WORK/.mapping-cfg.json" <<'CFG'
{"stacks":["zero"],"stackConfig":{"zero":{"zeroLibDir":"src/lib/zero","generateCmd":"gen","schemaFile":"s.ts"}}}
CFG

sh "$orphan/render-pack.sh" --help >/dev/null 2>&1
record "--help works from a copy with no ../references/ beside it" $?

sh "$orphan/render-pack.sh" zero --config "$WORK/.mapping-cfg.json" \
	--template "$STACKS/zero.md" --out "$WORK/.mapping-out.md" >/dev/null 2>"$WORK/.mapping-err"
status=$?
[ "$status" = 8 ]
record "a missing schema reference exits 8, not a bad render" $? "got exit $status"

grep -qF 'config-schema.md' "$WORK/.mapping-err"
record "…and the message names the file it could not read" $?

# The other half, and the one that matters more: the reference is THERE but its table no longer
# parses. That must not degrade into "every token is unmapped" — which is exit 4 with a message
# telling the maintainer to add a row that is already on screen.
forked="$WORK/forked"
mkdir -p "$forked"
cp -R "$PLUGIN/skills/init/scripts" "$PLUGIN/skills/init/references" "$forked/"
sed 's/^\(| *`[a-z0-9-]*` *| *`[A-Za-z0-9]*` *| *`{{[A-Z0-9_]*}}` *\)| *`[a-z]*` *|.*$/\1|/' \
	"$PLUGIN/skills/init/references/config-schema.md" > "$forked/references/config-schema.md"

sh "$forked/scripts/render-pack.sh" zero --config "$WORK/.mapping-cfg.json" \
	--template "$STACKS/zero.md" --out "$WORK/.mapping-out2.md" >/dev/null 2>"$WORK/.mapping-err2"
status=$?
[ "$status" = 8 ]
record "a present-but-unparseable mapping table exits 8, not a bad render" $? "got exit $status"

grep -qF 'unreadable' "$WORK/.mapping-err2"
record "…and says the table is there but unreadable, not missing" $?

# Tabs and carriage returns are tolerated on purpose: the doc's own JSON example is tab-indented, and
# nothing in this repo pins line endings.
tr ' ' '\t' < "$PLUGIN/skills/init/references/config-schema.md" > "$forked/references/config-schema.md"
sh "$forked/scripts/render-pack.sh" zero --config "$WORK/.mapping-cfg.json" \
	--template "$STACKS/zero.md" --out "$WORK/.mapping-out3.md" >/dev/null 2>&1
record "a tab-aligned mapping table still renders" $?

awk '{ printf "%s\r\n", $0 }' "$PLUGIN/skills/init/references/config-schema.md" \
	> "$forked/references/config-schema.md"
sh "$forked/scripts/render-pack.sh" zero --config "$WORK/.mapping-cfg.json" \
	--template "$STACKS/zero.md" --out "$WORK/.mapping-out4.md" >/dev/null 2>&1
record "a CRLF reference still renders" $?

report_and_exit
