#!/bin/sh
# skills/init/scripts/settings-surgery.sh — the deterministic halves of the two `.claude/settings.json`
# procedures in skills/init/references/plugin-enablement.md.
#
# What this file pins, and why each class is here:
#   * NOTHING IS WRITTEN ON A REFUSAL. `settings.json` is hand-edited, so an unparseable file is a
#     normal state, and a merge computed from a partial read silently drops a project's unrelated
#     settings. Every refusal path is asserted byte-identical before/after, not merely non-zero.
#   * A NO-OP DOES NOT REWRITE THE FILE. `prune-hooks` finding nothing and `enable` finding the key
#     already `true` report and leave the bytes and the mtime alone — otherwise every re-run churns
#     the user's own JSON formatting for free.
#   * THE MARKETPLACE NAME IS A SEGMENT, NEVER A LEVEL COUNT. The cache fixture carries a per-version
#     directory below the marketplace segment for exactly that reason; a level count returns the
#     wrong name on it, and Claude Code has already moved that level once.
#   * NEVER GUESS A DEAD KEY. The dead-key signal is reported only when the installed name actually
#     resolves; unresolvable is `unknown`, which is `update` Step 2's cue to record no finding.
#   * EVERY EXIT CODE. The script absorbs errors so the skill can fix and re-run, which only works if
#     each failure is distinguishable: one code and one named cause per class.
#
# Mutation-testing note (CONTRIBUTING's "Mutation-test any assertion you add"): the key assertions
# below were checked by breaking the thing on purpose — deleting the `$before > 0` guards in the
# cascade, the no-op early exits, the ambiguity refusal, the `-z "$MP_NAME"` dead-key guard, and the
# `plugins/cache` segment lookup — and confirming this file goes red for each, and green again on
# revert.
#
# Harness pitfall, same one skills-invariants.test.sh documents: a command substitution earlier in an
# argument list than the `$?` being recorded resets `$?` to 0. Statuses here are captured into
# SS_STATUS by `run`, or into a variable on the line that produces them, never re-read later.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGIN=$(cd "$TESTS_DIR/../../.." && pwd)   # plugins/pdex
SCRIPT="$PLUGIN/skills/init/scripts/settings-surgery.sh"
FIX="$TESTS_DIR/fixtures/settings-surgery"
CACHE_ROOT="$FIX/cache-root/plugins/cache/acme-marketplace/pdex"
CHECKOUT_ROOT="$FIX/checkout-root/plugins/pdex"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/settings-surgery-test.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

# inspect --plugin-root and enable --share read a known marketplaces file; its default lookup points
# into $WORK so no run reads this machine's.
CLAUDE_CODE_PLUGIN_CACHE_DIR="$WORK/no-plugin-cache"
export CLAUDE_CODE_PLUGIN_CACHE_DIR
unset CLAUDE_CONFIG_DIR
# --user-settings derives its path from HOME, so no run may see this machine's home.
HOME="$WORK/home"
export HOME

record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "$3" ] && echo "  $3"
	fi
}

# run <args…> — SS_OUT is stdout, SS_ERR is stderr, SS_ALL is both, SS_STATUS the exit code.
# Kept apart because `resolve-marketplace` puts the answer on stdout and the provenance on stderr,
# and an assertion that can't tell them apart can't catch the two being swapped.
SS_OUT=""
SS_ERR=""
SS_ALL=""
SS_STATUS=0
run() {
	sh "$SCRIPT" "$@" >"$WORK/.stdout" 2>"$WORK/.stderr"
	SS_STATUS=$?
	SS_OUT=$(cat "$WORK/.stdout")
	SS_ERR=$(cat "$WORK/.stderr")
	SS_ALL="$SS_OUT
$SS_ERR"
}

expect_exit() {
	if [ "$SS_STATUS" = "$2" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  expected exit $2, got $SS_STATUS"
		echo "  output: $SS_ALL"
	fi
}

expect_out() {
	case "$SS_ALL" in
		*"$2"*) pass=$((pass + 1)) ;;
		*)
			fail=$((fail + 1))
			echo "FAIL: $1"
			echo "  expected output to contain: $2"
			echo "  output: $SS_ALL"
			;;
	esac
}

expect_not_out() {
	case "$SS_ALL" in
		*"$2"*)
			fail=$((fail + 1))
			echo "FAIL: $1"
			echo "  expected output NOT to contain: $2"
			echo "  output: $SS_ALL"
			;;
		*) pass=$((pass + 1)) ;;
	esac
}

expect_stdout_is() {
	if [ "$SS_OUT" = "$2" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  expected stdout to be exactly: $2"
		echo "  stdout was:                    $SS_OUT"
	fi
}

# stage <fixture-basename> <dest-name> — copy a fixture into $WORK and keep a pristine twin beside
# it, so "nothing was written" is a byte comparison rather than a guess.
stage() {
	cp "$FIX/$1" "$WORK/$2"
	cp "$FIX/$1" "$WORK/$2.pristine"
}

assert_untouched() {
	cmp -s "$WORK/$2" "$WORK/$2.pristine"
	status=$?
	detail=""
	[ "$status" -eq 0 ] || detail=$(diff "$WORK/$2.pristine" "$WORK/$2" | head -10)
	record "$1" "$status" "$detail"
}

# --- The script itself: shipped in a runnable state ---

[ -f "$SCRIPT" ]
record "settings-surgery.sh exists at skills/init/scripts/" $?

[ -x "$SCRIPT" ]
record "settings-surgery.sh is executable (chmod 755)" $?

head -1 "$SCRIPT" | grep -q '^#!/bin/sh$'
record "settings-surgery.sh has a POSIX sh shebang" $?

sh -n "$SCRIPT" 2>/dev/null
record "settings-surgery.sh parses as POSIX sh" $?

for f in "$FIX"/*.json; do
	jq empty "$f" 2>/dev/null
	status=$?
	fname=$(basename "$f")
	record "fixture $fname is valid JSON" "$status"
done

jq -e '.name == "fixture-marketplace"' "$FIX/checkout-root/.claude-plugin/marketplace.json" >/dev/null
record "the checkout fixture's marketplace manifest carries a distinct name" $?

# The executable bit may not survive a marketplace install, so `sh <path>` has to work too.
"$SCRIPT" resolve-marketplace --plugin-root "$CACHE_ROOT" >"$WORK/direct.txt" 2>/dev/null
record "invocable directly (executable bit)" $?
run resolve-marketplace --plugin-root "$CACHE_ROOT"
expect_exit "invocable via 'sh settings-surgery.sh …'" 0
printf '%s\n' "$SS_OUT" | cmp -s - "$WORK/direct.txt"
record "both invocations produce the same answer" $?

# --- --help: the black-box convention (agents run it first) ---

run --help
expect_exit "--help exits 0" 0
expect_out "--help prints a usage line" "Usage:"
expect_out "--help documents the exit codes" "Exit codes:"
for sub in resolve-marketplace inspect enable prune-hooks; do
	expect_out "--help documents the $sub subcommand" "  $sub"
done
for code in 0 1 2 3 4 5 6; do
	expect_out "--help documents exit code $code" "
  $code  "
done
expect_out "--help states the never-write-on-a-parse-error rule" "NOTHING is written"

# The conservative predicate and WHY it is conservative are both part of the contract an agent reads
# before invoking this: a suspect line is only actionable if the reader knows nothing will touch it.
expect_out "--help names the two spellings that are ours, and only those" \
	"exactly two spellings and nothing else"
expect_out "--help states the path-segment boundary as the rule for the relative spelling" \
	"IMMEDIATELY BEFORE"
expect_out "--help names the suspect class" "is a SUSPECT"
expect_out "…and says prune-hooks reports rather than removes them" "suspects_left"
expect_out "--help states the risk asymmetry the rule is chosen on" "not symmetric"
expect_out "…naming the loss a false positive causes" "DELETES another plugin's hook"
expect_out "…and that shell-quote parsing is what it refuses to do" \
	"shell quoting, which three review rounds"

# --- Usage errors ---

run
expect_exit "no arguments is a usage error" 1
expect_out "…and names what is missing" "missing subcommand"

run frobnicate --settings "$WORK/x.json"
expect_exit "an unknown subcommand is a usage error" 1
expect_out "…and names it" "unknown subcommand: frobnicate"

run inspect --nope
expect_exit "an unknown option is a usage error" 1
expect_out "…and names the option" "unknown option: --nope"

run inspect
expect_exit "inspect without --settings is a usage error" 1
expect_out "…and says which argument" "requires --settings"

run resolve-marketplace
expect_exit "resolve-marketplace without --plugin-root is a usage error" 1
expect_out "…and says which argument" "requires --plugin-root"

run enable --settings "$WORK/x.json"
expect_exit "enable without --key is a usage error" 1
expect_out "…and says which argument" "requires --key"

for bad_key in pdex "@marketplace" "pdex@" "a@b@c"; do
	run enable --settings "$WORK/x.json" --key "$bad_key"
	expect_exit "enable rejects the malformed key '$bad_key'" 1
	expect_out "…saying what the shape must be" "exactly <plugin>@<marketplace>"
done
[ ! -f "$WORK/x.json" ]
record "…and none of those refusals created the settings file" $?

run resolve-marketplace --plugin-root "$WORK/no-such-dir"
expect_exit "a --plugin-root that isn't a directory is a usage error" 1
expect_out "…and names it" "not a directory"

# --- resolve-marketplace: the two non-interactive lookups, in order ---

run resolve-marketplace --plugin-root "$CACHE_ROOT"
expect_exit "an installed-copy path resolves" 0
expect_stdout_is "…the name alone is on stdout, ready to use as a value" "acme-marketplace"
expect_out "…and the provenance says which lookup answered" "the path segment after plugins/cache/"

# The whole point of "a segment, never a count of levels": a per-version directory below the
# marketplace segment (Claude Code grew one) must not shift the answer.
run resolve-marketplace --plugin-root "$CACHE_ROOT/v0.7.1"
expect_exit "a deeper plugin root under the same cache still resolves" 0
expect_stdout_is "…to the same segment — the lookup is a segment, not a level count" "acme-marketplace"

run resolve-marketplace --plugin-root "$CHECKOUT_ROOT"
expect_exit "a repo checkout with no plugins/cache/ segment resolves" 0
expect_stdout_is "…from the enclosing marketplace manifest" "fixture-marketplace"
expect_out "…and says so" "the enclosing marketplace manifest"

# Order matters: the path segment is checked BEFORE the manifest, because an installed copy is the
# case where a checked-out manifest would be the wrong answer.
mkdir -p "$WORK/both/plugins/cache/installed-name"
cp -R "$FIX/checkout-root" "$WORK/both/plugins/cache/installed-name/repo"
run resolve-marketplace --plugin-root "$WORK/both/plugins/cache/installed-name/repo/plugins/pdex"
expect_exit "a root satisfying both lookups resolves" 0
expect_stdout_is "…via the cache path segment, which is checked first" "installed-name"

mkdir -p "$WORK/lonely"
run resolve-marketplace --plugin-root "$WORK/lonely"
expect_exit "neither lookup resolving is its own exit code" 3
expect_out "…naming both lookups that came up empty" "plugins/cache/<marketplace>"
expect_out "…and the manifest one" ".claude-plugin/marketplace.json"
expect_out "…and telling the caller to ask, with the canonical default" "offering pdex"
[ -z "$SS_OUT" ]
record "…and prints no name on stdout, so no caller can mistake it for an answer" $?

# A manifest with no readable `name` is not a resolution.
mkdir -p "$WORK/nameless/plugins/pdex" "$WORK/nameless/.claude-plugin"
printf '{ "plugins": [] }\n' >"$WORK/nameless/.claude-plugin/marketplace.json"
run resolve-marketplace --plugin-root "$WORK/nameless/plugins/pdex"
expect_exit "a manifest with no name does not resolve" 3
expect_out "…and says which file disappointed it" "no readable"

# --- inspect: report-only, and it says so by never touching the file ---

stage settings-fork-key.json insp.json
run inspect --settings "$WORK/insp.json"
expect_exit "inspect on a healthy file exits 0" 0
assert_untouched "inspect writes nothing" insp.json
expect_out "…reporting the file is present" "settings_present: yes"
expect_out "…and parses" "settings_parses: yes"
expect_out "…the prefix it matched on" "enabled_prefix: pdex@"
expect_out "…one prefix-matched key" "enabled_keys: 1"
expect_out "…listing it with its value" "enabled_key: pdex@acme-marketplace = true"
expect_not_out "…and not the unrelated plugin's key" "some-other-plugin@another-marketplace"

# Dead key: only ever reported when the installed name actually resolves.
expect_out "with no --plugin-root the dead-key signal is unknown, never guessed" \
	"dead_key: unknown (marketplace name not resolvable"
expect_out "…and the resolution line says it wasn't requested" "resolved_marketplace: (not requested"

run inspect --settings "$WORK/insp.json" --plugin-root "$CHECKOUT_ROOT"
expect_exit "inspect with a resolvable plugin root exits 0" 0
expect_out "…resolving the installed name" "resolved_marketplace: fixture-marketplace"
expect_out "…and calling the recorded key dead, with both names" \
	"dead_key: yes (recorded acme-marketplace, resolved fixture-marketplace)"

run inspect --settings "$WORK/insp.json" --plugin-root "$CACHE_ROOT"
expect_exit "inspect against the marketplace the key names exits 0" 0
expect_out "…and the same key is NOT dead there" \
	"dead_key: no (recorded acme-marketplace, resolved acme-marketplace)"

# An unresolvable root is the same "never guess" branch, reached the other way.
run inspect --settings "$WORK/insp.json" --plugin-root "$WORK/lonely"
expect_exit "inspect with an unresolvable plugin root still exits 0" 0
expect_out "…reporting the name as unresolved" "resolved_marketplace: (unresolved)"
expect_out "…and the dead-key signal as unknown rather than a guess" "dead_key: unknown"

stage settings-two-keys.json insp2.json
run inspect --settings "$WORK/insp2.json" --plugin-root "$CACHE_ROOT"
expect_exit "inspect on a doubly-enabled project exits 0" 0
expect_out "…counting both" "enabled_keys: 2"
expect_out "…listing the first" "enabled_key: pdex@acme-marketplace = true"
expect_out "…and the second" "enabled_key: pdex@pdex = true"
expect_out "…and refusing a dead-key verdict without exactly one key" \
	"dead_key: unknown (2 prefix-matched key(s)"
assert_untouched "inspect on a doubly-enabled project writes nothing" insp2.json

printf '{ "theme": "dark" }\n' >"$WORK/nokeys.json"
run inspect --settings "$WORK/nokeys.json"
expect_exit "inspect on a settings file with no enabledPlugins exits 0" 0
expect_out "…reporting zero keys" "enabled_keys: 0"
expect_out "…and no hook entries of ours" "plugin_hook_entries: 0"
expect_out "…nor any suspect" "plugin_hook_suspects: 0"

run inspect --settings "$WORK/absent-entirely.json"
expect_exit "an absent settings file is its own exit code" 5
expect_out "…said plainly in the report" "settings_present: no"
[ ! -f "$WORK/absent-entirely.json" ]
record "…and inspect did not create it" $?

# --- inspect counts the duplicate plugin-hook entries, in both spellings ---

stage settings-mixed-hooks.json insp3.json
run inspect --settings "$WORK/insp3.json"
expect_exit "inspect on a file with plugin hooks exits 0" 0
expect_out "…counting every plugin-owned entry" "plugin_hook_entries: 3"
expect_out "…the \${CLAUDE_PLUGIN_ROOT} spelling" \
	"plugin_hook_command: \${CLAUDE_PLUGIN_ROOT}/hooks/scripts/check-before-commit.sh"
expect_out "…the machine-absolute spelling" \
	"plugin_hook_command: /home/dev/src/thing/plugins/pdex/hooks/scripts/lint-format-file.sh"
expect_out "…and an installed copy's cache path" \
	"plugin_hook_command: /Users/dev/.claude/plugins/cache/acme-marketplace/pdex/hooks/scripts/block-env-file-read.sh"
expect_not_out "…while the project's own hook is not counted as ours" "project-own.sh"
expect_out "…and a file whose entries all resolve cleanly has no suspects" "plugin_hook_suspects: 0"
assert_untouched "inspect on a hooks-bearing file writes nothing" insp3.json

# --- An unparseable settings file: refused by every subcommand, nothing written ---

BROKEN='{
  "enabledPlugins": { "pdex@acme-marketplace": true },
}
'
for sub in inspect enable prune-hooks; do
	printf '%s' "$BROKEN" >"$WORK/broken.json"
	cp "$WORK/broken.json" "$WORK/broken.json.pristine"
	if [ "$sub" = "enable" ]; then
		run "$sub" --settings "$WORK/broken.json" --key pdex@pdex
	else
		run "$sub" --settings "$WORK/broken.json"
	fi
	expect_exit "$sub refuses an unparseable settings.json with exit 2" 2
	expect_out "…quoting jq's own error ($sub)" "jq: "
	assert_untouched "…and $sub leaves the file byte-identical" broken.json
done
expect_out "the refusal says the plugin stays unenabled until it's repaired" "repair"

# --- Unusable shapes: parses, but a key we must touch is the wrong type ---

printf '{ "enabledPlugins": ["pdex@x"] }\n' >"$WORK/shape.json"
cp "$WORK/shape.json" "$WORK/shape.json.pristine"
run enable --settings "$WORK/shape.json" --key pdex@pdex
expect_exit "enable refuses an enabledPlugins that is not an object" 6
expect_out "…naming the type it found" "is a array, not an object"
assert_untouched "…and writes nothing" shape.json

run inspect --settings "$WORK/shape.json"
expect_exit "inspect reports the same unusable shape with the same code" 6
expect_out "…in the report" "enabled_keys: unknown"

printf '{ "hooks": [] }\n' >"$WORK/shape2.json"
cp "$WORK/shape2.json" "$WORK/shape2.json.pristine"
run prune-hooks --settings "$WORK/shape2.json"
expect_exit "prune-hooks refuses a hooks key that is not an object" 6
assert_untouched "…and writes nothing" shape2.json

# Both hook counts have to say `unknown` on an unusable shape. A zero there reads as "nothing of
# ours and nothing suspicious" about a file that was never walked.
run inspect --settings "$WORK/shape2.json"
expect_exit "inspect reports an unusable hooks type with the same code" 6
expect_out "…on the entries line" "plugin_hook_entries: unknown (hooks is a array"
expect_out "…and on the suspects line, so it cannot read as zero" \
	"plugin_hook_suspects: unknown (hooks is a array"

# --- enable: creating an absent file, parent directory and all ---

run enable --settings "$WORK/made/up/dirs/settings.json" --key pdex@pdex
expect_exit "an absent settings file is created" 0
expect_out "…and the report says created" "written (created)"
[ -f "$WORK/made/up/dirs/settings.json" ]
record "…the file lands under its created parent directories" $?
jq -e '.enabledPlugins["pdex@pdex"] == true' \
	"$WORK/made/up/dirs/settings.json" >/dev/null
record "…with the key set to true" $?
jq -e 'has("hooks") | not' "$WORK/made/up/dirs/settings.json" >/dev/null
record "…and no \"hooks\" key was added" $?
jq -e '(keys | length) == 1' "$WORK/made/up/dirs/settings.json" >/dev/null
record "…and nothing else was invented either" $?

# --- enable: the fork-named key is kept, not doubled ---

stage settings-fork-key.json fork.json
touch -t 202001010000 "$WORK/fork.json"
touch -t 202001010001 "$WORK/mtime-ref"
run enable --settings "$WORK/fork.json" --key pdex@acme-marketplace
expect_exit "enabling the key already recorded exits 0" 0
expect_out "…reporting it unchanged rather than rewriting it" "unchanged (already enabled)"
assert_untouched "…the bytes are identical (a no-op must not churn formatting)" fork.json
newer=$(find "$WORK/fork.json" -newer "$WORK/mtime-ref")
[ -z "$newer" ]
record "…and the file was not even opened for writing (mtime unchanged)" $? "newer: $newer"

# The canonical key on a fork-named project is the failure the prefix rule exists to prevent.
run enable --settings "$WORK/fork.json" --key pdex@pdex
expect_exit "adding a second pdex@ key is refused" 4
expect_out "…saying the plugin would be enabled twice" "enabled twice"
expect_out "…listing the recorded key" "pdex@acme-marketplace"
expect_out "…and the one that was asked for" "pdex@pdex"
expect_out "…and telling the caller to ask first, then use --replace" "--replace"
assert_untouched "…and nothing was written — the prose owes the user a question" fork.json

# The decided answer, executed: one write, old key gone, new key present.
run enable --settings "$WORK/fork.json" --key pdex@pdex \
	--replace pdex@acme-marketplace
expect_exit "--replace resolves the ask in a single write" 0
expect_out "…naming what it removed" "removed: pdex@acme-marketplace"
jq -e '.enabledPlugins["pdex@pdex"] == true' "$WORK/fork.json" >/dev/null
record "…the decided key is enabled" $?
jq -e '.enabledPlugins | has("pdex@acme-marketplace") | not' "$WORK/fork.json" >/dev/null
record "…the replaced key is gone" $?
jq -e '.enabledPlugins["some-other-plugin@another-marketplace"] == true' "$WORK/fork.json" >/dev/null
record "…and another plugin's enabledPlugins entry survived" $?

# Everything outside enabledPlugins comes through byte-exact, values included: settings.json holds
# whole shell commands and env values, and a renderer that mangles `&`, `\1` or quotes is silent.
before_rest=$(jq -cS 'del(.enabledPlugins)' "$WORK/fork.json.pristine")
after_rest=$(jq -cS 'del(.enabledPlugins)' "$WORK/fork.json")
[ "$before_rest" = "$after_rest" ]
record "every settings key outside enabledPlugins survives a merge byte-exact" $? \
	"before: $before_rest
after:  $after_rest"
awkward=$(jq -r '.env.AWKWARD' "$WORK/fork.json")
[ "$awkward" = 'a & b \1 / '"'"'q'"'"' "d" {{x}} $(touch /tmp/settings-surgery-pwned) `id`' ]
record "a value carrying & \\1 quotes and a command substitution lands byte-exact" $? "got: $awkward"
[ ! -f /tmp/settings-surgery-pwned ]
record "…and nothing in it was executed as a side effect" $?

# --replace has to name a key that is really there, and really ours.
stage settings-fork-key.json fork2.json
run enable --settings "$WORK/fork2.json" --key pdex@pdex \
	--replace pdex@typo
expect_exit "--replace naming an absent key is a usage error" 1
expect_out "…and says to inspect first" "inspect"
assert_untouched "…and writes nothing" fork2.json

run enable --settings "$WORK/fork2.json" --key pdex@pdex \
	--replace some-other-plugin@another-marketplace
expect_exit "--replace naming another plugin's key is a usage error" 1
assert_untouched "…and that plugin's entry is untouched" fork2.json

run enable --settings "$WORK/fork2.json" --key pdex@acme-marketplace \
	--replace pdex@acme-marketplace
expect_exit "--replace naming the key being written is a usage error" 1
assert_untouched "…and writes nothing" fork2.json

# Three keys need two --replace flags; one is not enough, and the refusal says so again.
stage settings-two-keys.json three.json
run enable --settings "$WORK/three.json" --key pdex@new-marketplace \
	--replace pdex@acme-marketplace
expect_exit "one --replace against two recorded keys still leaves two" 4
assert_untouched "…so nothing is written" three.json
run enable --settings "$WORK/three.json" --key pdex@new-marketplace \
	--replace pdex@acme-marketplace --replace pdex@pdex
expect_exit "--replace is repeatable, once per key the user dropped" 0
remaining=$(jq -r '.enabledPlugins | keys[] | select(startswith("pdex@"))' "$WORK/three.json")
[ "$remaining" = "pdex@new-marketplace" ]
record "…and exactly one pdex@ key remains" $? "remaining: $remaining"

# A key whose value is the STRING "true" is not enabled either, and it is the shape most likely to
# be typed by hand. `| tostring == "true"` could not tell it from the boolean, so the one write that
# would have repaired it was skipped and the report claimed "already enabled" about a plugin Claude
# Code does not read as enabled. The boolean-true no-op above (`fork.json`, the mtime assertion) is
# the fixture that guards the other direction — both have to hold at once.
stage settings-string-true-value.json strtrue.json
run enable --settings "$WORK/strtrue.json" --key pdex@acme-marketplace
expect_exit "a key recorded as the string \"true\" is rewritten, not short-circuited" 0
expect_out "…and reported as a write" "written (updated)"
expect_not_out "…never as an already-enabled no-op" "unchanged (already enabled)"
jq -e '.enabledPlugins["pdex@acme-marketplace"] == true' "$WORK/strtrue.json" >/dev/null
record "…with a BOOLEAN true in the file afterwards" $?
jq -e '.enabledPlugins["pdex@acme-marketplace"] | type == "boolean"' \
	"$WORK/strtrue.json" >/dev/null
record "…and no string left behind" $?
jq -e '.model == "opus"' "$WORK/strtrue.json" >/dev/null
record "…while the project's unrelated settings survive the repair" $?

# Every other non-boolean value is the same answer: enable's job is to enable.
printf '{ "enabledPlugins": { "pdex@acme-marketplace": 1 } }\n' >"$WORK/numtrue.json"
run enable --settings "$WORK/numtrue.json" --key pdex@acme-marketplace
expect_exit "a key recorded as the number 1 is rewritten too" 0
jq -e '.enabledPlugins["pdex@acme-marketplace"] == true' "$WORK/numtrue.json" >/dev/null
record "…to boolean true" $?

# A key present but `false` is not "already enabled" — that's the state that looks healthy and isn't.
printf '{ "enabledPlugins": { "pdex@acme-marketplace": false } }\n' >"$WORK/off.json"
run enable --settings "$WORK/off.json" --key pdex@acme-marketplace
expect_exit "a recorded-but-false key is turned on" 0
expect_out "…and reported as a write" "written (updated)"
jq -e '.enabledPlugins["pdex@acme-marketplace"] == true' "$WORK/off.json" >/dev/null
record "…the value is now true" $?

# A marketplace name is a directory name, so it can carry shell metacharacters. It reaches jq as an
# argument, never as syntax.
NASTY_KEY="pdex@my;fork \$(touch $WORK/pwned) 'q'"
run enable --settings "$WORK/nasty.json" --key "$NASTY_KEY"
expect_exit "a marketplace name full of metacharacters is written, not executed" 0
landed=$(jq -r '.enabledPlugins | keys[0]' "$WORK/nasty.json")
[ "$landed" = "$NASTY_KEY" ]
record "…and lands byte-exact as a key" $? "got: $landed"
[ ! -f "$WORK/pwned" ]
record "…with no side effect" $?

# --- enable never touches a "hooks" block that is already there ---

stage settings-mixed-hooks.json withhooks.json
run enable --settings "$WORK/withhooks.json" --key pdex@pdex
expect_exit "enable on a file with a hooks block exits 0" 0
before_hooks=$(jq -cS '.hooks' "$WORK/withhooks.json.pristine")
after_hooks=$(jq -cS '.hooks' "$WORK/withhooks.json")
[ "$before_hooks" = "$after_hooks" ]
record "enable leaves an existing \"hooks\" block exactly as it found it" $?

# --- prune-hooks: both spellings, mixed among the project's own hooks ---

stage settings-mixed-hooks.json prune.json
run prune-hooks --settings "$WORK/prune.json"
expect_exit "prune-hooks on a file with plugin hooks exits 0" 0
expect_out "…reporting how many entries it removed" "removed: 3"
expect_out "…and that the hooks key survived" "hooks_key: kept"

leftover=$(grep -c 'pdex/hooks/scripts\|CLAUDE_PLUGIN_ROOT' "$WORK/prune.json")
[ "$leftover" = "0" ]
record "no entry resolving to this plugin's hooks/scripts/ survives, in either spelling" $? \
	"leftover matches: $leftover"

# The project's own hooks are the whole point: a matcher of theirs must come through untouched, and
# a mixed matcher must keep its own entry rather than being collected with the plugin's.
before_read=$(jq -cS '.hooks.PreToolUse[] | select(.matcher == "Read")' "$WORK/prune.json.pristine")
after_read=$(jq -cS '.hooks.PreToolUse[] | select(.matcher == "Read")' "$WORK/prune.json")
[ -n "$before_read" ] && [ "$before_read" = "$after_read" ]
record "a project-only matcher survives byte-identical" $? \
	"before: $before_read
after:  $after_read"
before_stop=$(jq -cS '.hooks.Stop' "$WORK/prune.json.pristine")
after_stop=$(jq -cS '.hooks.Stop' "$WORK/prune.json")
[ -n "$before_stop" ] && [ "$before_stop" = "$after_stop" ]
record "a whole project-only event array survives byte-identical" $? \
	"before: $before_stop
after:  $after_stop"
mixed=$(jq -cS '.hooks.PreToolUse[] | select(.matcher == "Bash") | .hooks' "$WORK/prune.json")
[ "$mixed" = '[{"command":"$CLAUDE_PROJECT_DIR/.claude/hooks/project-own.sh","type":"command"}]' ]
record "a matcher holding one plugin hook and one project hook keeps the project's" $? "got: $mixed"

# Cascade, one level at a time: an emptied matcher goes, then an emptied event array.
jq -e '[.hooks.PreToolUse[] | select(.matcher == "Write|Edit")] | length == 0' \
	"$WORK/prune.json" >/dev/null
record "a matcher left with no hooks is pruned" $?
jq -e '.hooks | has("PostToolUse") | not' "$WORK/prune.json" >/dev/null
record "an event array left with no matchers is pruned" $?
jq -e '.hooks | has("PreToolUse") and has("Stop")' "$WORK/prune.json" >/dev/null
record "…while the events that still hold something are kept" $?
before_rest=$(jq -cS 'del(.hooks)' "$WORK/prune.json.pristine")
after_rest=$(jq -cS 'del(.hooks)' "$WORK/prune.json")
[ "$before_rest" = "$after_rest" ]
record "every settings key outside hooks survives the prune byte-exact" $?

# The cascade prunes what THIS pass emptied and nothing else. A matcher the project already left
# empty survives a write we do make elsewhere — otherwise the prune quietly edits structure it was
# never asked about, which the no-write path can't catch (it never writes).
printf '%s\n' '{ "hooks": { "Notification": [], "PreToolUse": [ { "matcher": "Bash", "hooks": [] }, { "matcher": "Write", "hooks": [ { "type": "command", "command": "${CLAUDE_PLUGIN_ROOT}/hooks/scripts/x.sh" } ] } ] } }' \
	>"$WORK/mixedempty.json"
run prune-hooks --settings "$WORK/mixedempty.json"
expect_exit "a real removal beside already-empty structure exits 0" 0
expect_out "…removing only ours" "removed: 1"
survivor=$(jq -cS '.hooks.PreToolUse' "$WORK/mixedempty.json")
[ "$survivor" = '[{"hooks":[],"matcher":"Bash"}]' ]
record "…and the matcher the project left empty is not collected with it" $? "got: $survivor"
jq -e '.hooks | has("Notification")' "$WORK/mixedempty.json" >/dev/null
record "…nor is the event array the project left empty" $?

# The full cascade: nothing but plugin hooks, so the top-level key goes too.
stage settings-plugin-hooks-only.json allours.json
run prune-hooks --settings "$WORK/allours.json"
expect_exit "prune-hooks on an all-plugin hooks block exits 0" 0
expect_out "…removing both entries" "removed: 2"
expect_out "…and saying the key was deleted" "hooks_key: deleted"
jq -e 'has("hooks") | not' "$WORK/allours.json" >/dev/null
record "the top-level \"hooks\" key is deleted once it is empty" $?
jq -e '.model == "opus"' "$WORK/allours.json" >/dev/null
record "…and the project's unrelated settings are still there" $?

# --- prune-hooks: a no-op never rewrites the file ---

run prune-hooks --settings "$WORK/allours.json"
expect_exit "a second prune finds nothing and exits 0" 0
expect_out "…reporting zero" "removed: 0"
expect_out "…and saying it changed nothing" "unchanged"

stage settings-fork-key.json nohooks.json
touch -t 202001010000 "$WORK/nohooks.json"
touch -t 202001010001 "$WORK/mtime-ref2"
run prune-hooks --settings "$WORK/nohooks.json"
expect_exit "prune-hooks on a file with no hooks block exits 0" 0
expect_out "…reporting zero removed" "removed: 0"
assert_untouched "…and leaves the bytes alone" nohooks.json
newer=$(find "$WORK/nohooks.json" -newer "$WORK/mtime-ref2")
[ -z "$newer" ]
record "…without rewriting the file at all (mtime unchanged)" $? "newer: $newer"

# A hooks block holding only hooks the project wrote is the same no-op, and the one most likely to
# be broken by a needle that matches too much.
printf '%s\n' '{ "hooks": { "PreToolUse": [ { "matcher": "Bash", "hooks": [ { "type": "command", "command": "/home/dev/hooks/pdex-ish.sh" } ] } ] } }' \
	>"$WORK/theirs.json"
cp "$WORK/theirs.json" "$WORK/theirs.json.pristine"
run prune-hooks --settings "$WORK/theirs.json"
expect_exit "a hooks block of the project's own hooks exits 0" 0
expect_out "…removing nothing" "removed: 0"
assert_untouched "…and is left byte-identical" theirs.json

# An empty structure the project left behind is not this pass's to collect: with nothing of ours to
# remove there is no write at all, so the emptiness survives.
printf '%s\n' '{ "hooks": { "PreToolUse": [ { "matcher": "Bash", "hooks": [] } ] } }' \
	>"$WORK/emptymatcher.json"
cp "$WORK/emptymatcher.json" "$WORK/emptymatcher.json.pristine"
run prune-hooks --settings "$WORK/emptymatcher.json"
expect_exit "an already-empty matcher with nothing of ours exits 0" 0
expect_out "…removing nothing" "removed: 0"
assert_untouched "…and is not collected as a side effect" emptymatcher.json

run prune-hooks --settings "$WORK/never-existed.json"
expect_exit "prune-hooks on an absent settings file exits 0" 0
expect_out "…with nothing to prune" "removed: 0"
[ ! -f "$WORK/never-existed.json" ]
record "…and does not create the file" $?

# --- A FOREIGN plugin whose name merely ENDS in this one's ---
# `pdex/hooks/scripts/` is a substring of `my-pdex/hooks/scripts/`, so an
# unanchored needle counted another plugin's hooks in `inspect` and DELETED them in `prune-hooks`.
# The needle carries the `/` path boundary now, so neither of these is ours; both carry the needle,
# so both are SUSPECTS — named for the user, touched by nothing.

stage settings-foreign-plugin-hooks.json foreign.json
run inspect --settings "$WORK/foreign.json"
expect_exit "inspect on a settings holding only a foreign plugin's hooks exits 0" 0
expect_out "…counting none of them as ours" "plugin_hook_entries: 0"
expect_not_out "…and claiming neither as ours" \
	"plugin_hook_command: /Users/dev/.claude/plugins/cache/other-marketplace/my-pdex/hooks/scripts/gate.sh"
expect_not_out "…nor the other near-miss" \
	"plugin_hook_command: sh /opt/plugins/notpdex/hooks/scripts/x.sh"
expect_out "…while both are reported as suspects, since they do carry the needle" \
	"plugin_hook_suspects: 2"
expect_out "…the name-ends-in-ours one by name" \
	"plugin_hook_suspect: /Users/dev/.claude/plugins/cache/other-marketplace/my-pdex/hooks/scripts/gate.sh"
expect_out "…and the other near-miss too" \
	"plugin_hook_suspect: sh /opt/plugins/notpdex/hooks/scripts/x.sh"

run prune-hooks --settings "$WORK/foreign.json"
expect_exit "prune-hooks leaves a foreign plugin's hooks alone" 0
expect_out "…removing nothing" "removed: 0"
expect_out "…while saying how many suspects it deliberately left" "suspects_left: 2"
assert_untouched "…and leaves the file byte-identical" foreign.json
jq -e '[.hooks.PreToolUse[0].hooks[].command] | length == 2' "$WORK/foreign.json" >/dev/null
record "…with both foreign hook entries still present" $?

# The same file with one of OURS beside them: ours goes, theirs stays. The absolute cache path is
# ours by the `/` boundary. The bare relative entry beside it is NOT — see the reversal note below;
# it carries the needle at offset 0, where there is no preceding character to prove the segment.
stage settings-foreign-and-ours.json mixedforeign.json
run prune-hooks --settings "$WORK/mixedforeign.json"
expect_exit "prune-hooks on a matcher holding both exits 0" 0
expect_out "…removing exactly the one that is ours" "removed: 1"
expect_out "…naming the absolute one" \
	"removed_command: /Users/dev/.claude/plugins/cache/acme-marketplace/pdex/hooks/scripts/check-before-commit.sh"
expect_not_out "…never the bare relative one, which no plugin version wrote" \
	"removed_command: pdex/hooks/scripts/relative-spelling.sh"
expect_out "…and reporting the two it left as suspects" "suspects_left: 2"
expect_not_out "…never the foreign plugin's" \
	"removed_command: /Users/dev/.claude/plugins/cache/other-marketplace/my-pdex/hooks/scripts/gate.sh"
jq -e '[.hooks.PreToolUse[0].hooks[].command]
	== ["/Users/dev/.claude/plugins/cache/other-marketplace/my-pdex/hooks/scripts/gate.sh",
	    "pdex/hooks/scripts/relative-spelling.sh"]' \
	"$WORK/mixedforeign.json" >/dev/null
record "…and the foreign hook and the bare relative one are what is left standing" $?

# --- An interpreter-prefixed relative command: THE ROUND-2 EXPECTATION, DELIBERATELY REVERSED ---
# `sh pdex/hooks/scripts/x.sh` used to be pruned. Round 2 made it ours by widening the
# boundary to a character class (whitespace, quotes) and round 3 had to make that class
# quote-state-aware, which round 4 broke twice more. The class is gone: the ONLY boundary for the
# relative needle is a `/` immediately before it. So this spelling — and the same one without the
# interpreter — is now a SUSPECT: reported by `inspect`, never removed by `prune-hooks`.
#
# Why the reversal is safe rather than a regression: no plugin version ever WROTE a bare relative
# command (the documented forms are `${CLAUDE_PLUGIN_ROOT}/…` and machine-absolute), so nothing this
# plugin produced stops being cleaned up. What it buys is that a stranger's hook can no longer be
# deleted by a boundary rule about quoting — the one error direction that destroys data.

stage settings-interpreter-prefixed-hooks.json interp.json
run inspect --settings "$WORK/interp.json"
expect_exit "inspect on an interpreter-prefixed relative command exits 0" 0
expect_out "…claiming none of the three as ours" "plugin_hook_entries: 0"
expect_not_out "…the bare relative spelling included" \
	"plugin_hook_command: sh pdex/hooks/scripts/check-before-commit.sh"
expect_out "…all three reported as suspects instead" "plugin_hook_suspects: 3"
expect_out "…the relative one named whole, interpreter included" \
	"plugin_hook_suspect: sh pdex/hooks/scripts/check-before-commit.sh"
expect_out "…the foreign plugin whose name ends in ours" \
	"plugin_hook_suspect: sh /Users/dev/.claude/plugins/cache/other-marketplace/my-pdex/hooks/scripts/gate.sh"
expect_out "…and the other near-miss" \
	"plugin_hook_suspect: sh /opt/plugins/notpdex/hooks/scripts/x.sh"

run prune-hooks --settings "$WORK/interp.json"
expect_exit "prune-hooks removes nothing from it" 0
expect_out "…exactly nothing" "removed: 0"
expect_out "…saying how many suspects it left" "suspects_left: 3"
assert_untouched "…and the file is byte-identical" interp.json
jq -e '[.hooks.PreToolUse[0].hooks[].command]
	== ["sh pdex/hooks/scripts/check-before-commit.sh",
	    "sh /Users/dev/.claude/plugins/cache/other-marketplace/my-pdex/hooks/scripts/gate.sh",
	    "sh /opt/plugins/notpdex/hooks/scripts/x.sh"]' "$WORK/interp.json" >/dev/null
record "…all three commands left standing, byte for byte" $?

# --- A FOREIGN plugin installed under a SPACE-BEARING directory name ---
# `'…/cache/acme-marketplace/my pdex/hooks/scripts/gate.sh'` was counted as ours and DELETED
# by round 2's flat character class, because the occurrence is preceded by a space. Under the `/`
# boundary it is simply not ours, with no quote reasoning involved — and neither is the
# interpreter-prefixed relative entry beside it. This fixture holds all four shapes at once, so a
# predicate that fixes one by breaking another cannot pass: three suspects (two space-bearing foreign
# names, one bare relative) and exactly one ours (the ${CLAUDE_PLUGIN_ROOT} token).

stage settings-space-named-foreign-hooks.json spacedir.json
run inspect --settings "$WORK/spacedir.json"
expect_exit "inspect on a settings mixing space-named foreign hooks with ours exits 0" 0
expect_out "…counting exactly the one that is ours" "plugin_hook_entries: 1"
expect_out "…the \${CLAUDE_PLUGIN_ROOT} one" \
	"plugin_hook_command: \${CLAUDE_PLUGIN_ROOT}/hooks/scripts/lint-format-file.sh"
expect_out "…and reporting the other three as suspects" "plugin_hook_suspects: 3"
expect_not_out "…never claiming the single-quoted 'my pdex' path" \
	"plugin_hook_command: sh '/Users/dev/.claude/plugins/cache/acme-marketplace/my pdex/hooks/scripts/gate.sh'"
expect_not_out "…nor the double-quoted 'another pdex' one" \
	"plugin_hook_command: sh \"/opt/plugins/another pdex/hooks/scripts/x.sh\""
expect_out "…the single-quoted one is a suspect" \
	"plugin_hook_suspect: sh '/Users/dev/.claude/plugins/cache/acme-marketplace/my pdex/hooks/scripts/gate.sh'"
expect_out "…so is the double-quoted one" \
	"plugin_hook_suspect: sh \"/opt/plugins/another pdex/hooks/scripts/x.sh\""
expect_out "…and so is the bare relative spelling" \
	"plugin_hook_suspect: sh pdex/hooks/scripts/check-before-commit.sh"
assert_untouched "…and inspect wrote nothing" spacedir.json

run prune-hooks --settings "$WORK/spacedir.json"
expect_exit "prune-hooks on the same file exits 0" 0
expect_out "…removing exactly one" "removed: 1"
expect_out "…naming it" \
	"removed_command: \${CLAUDE_PLUGIN_ROOT}/hooks/scripts/lint-format-file.sh"
expect_out "…and reporting the three it left" "suspects_left: 3"
jq -e '[.hooks.PreToolUse[0].hooks[].command]
	== ["sh '"'"'/Users/dev/.claude/plugins/cache/acme-marketplace/my pdex/hooks/scripts/gate.sh'"'"'",
	    "sh \"/opt/plugins/another pdex/hooks/scripts/x.sh\"",
	    "sh pdex/hooks/scripts/check-before-commit.sh"]' \
	"$WORK/spacedir.json" >/dev/null
record "…and all three suspects are left standing, byte for byte" $?

# --- The three shapes round 4 found, in one fixture ---
# Each one broke a different piece of the quote-tracking machinery that is now gone:
#   * `"…/it'pdex/hooks/scripts/…"` — an apostrophe INSIDE a double-quoted path was read as
#     a word opener, so a stranger's plugin was counted and would have been deleted. It carries the
#     needle preceded by `'`, so it is a suspect and nothing more.
#   * a backslash-escaped quote ahead of an absolute own-hook path — the quote walker could not see
#     the escape, so its state was wrong and OUR OWN hook went unmatched. The `/` boundary doesn't
#     care: it is ours, and it is pruned.
#   * `sh -c '…/plugins/pdex/hooks/scripts/x.sh'` — a quoted INNER command. The old rule hid
#     it (the needle sat inside an unclosed quote); the `/` boundary works there because quoting is
#     no longer consulted at all.

stage settings-quote-boundary-hooks.json qbound.json
run inspect --settings "$WORK/qbound.json"
expect_exit "inspect on the quote-boundary fixture exits 0" 0
expect_out "…counting the two absolute own-hook commands as ours" "plugin_hook_entries: 2"
expect_out "…the one behind a backslash-escaped quote" \
	"plugin_hook_command: sh -c \"echo \\\"checking\\\"; /Users/dev/.claude/plugins/cache/acme-marketplace/pdex/hooks/scripts/check-before-commit.sh\""
expect_out "…and the one inside a single-quoted inner command" \
	"plugin_hook_command: sh -c '/home/dev/src/thing/plugins/pdex/hooks/scripts/lint-format-file.sh'"
expect_out "…while the apostrophe-glued foreign name is a suspect" "plugin_hook_suspects: 1"
expect_out "…named" \
	"plugin_hook_suspect: sh \"/opt/plugins/it'pdex/hooks/scripts/gate.sh\""
expect_not_out "…and never claimed as ours" \
	"plugin_hook_command: sh \"/opt/plugins/it'pdex/hooks/scripts/gate.sh\""
assert_untouched "…and inspect wrote nothing" qbound.json

run prune-hooks --settings "$WORK/qbound.json"
expect_exit "prune-hooks on it exits 0" 0
expect_out "…removing exactly the two that are ours" "removed: 2"
expect_out "…and reporting the suspect it left" "suspects_left: 1"
jq -e '[.hooks.PreToolUse[0].hooks[].command]
	== ["sh \"/opt/plugins/it'"'"'pdex/hooks/scripts/gate.sh\""]' \
	"$WORK/qbound.json" >/dev/null
record "…leaving the apostrophe-glued foreign hook as the one entry standing" $?

# --- Every spelling hooks.json wires, quoted or as an older init copied it unquoted, is ours ---
# Derived from the live hooks.json, so a respelling there that the predicate misses fails here.
wired_now=$(jq -c '[.. | objects | select(.type? == "command") | .command]' "$PLUGIN/hooks/hooks.json")
wired_n=$(printf '%s' "$wired_now" | jq 'length')
[ "$wired_n" -ge 6 ]
record "hooks.json yields its wired commands to copy into a settings fixture" $? "got $wired_n"
jq -n --argjson now "$wired_now" '{ hooks: { PreToolUse: [ { matcher: "Bash", hooks: (
	(($now + ($now | map(gsub("\""; "")))
		+ ["\"/Users/my name/.claude/plugins/cache/acme-marketplace/pdex/hooks/scripts/lint-format-file.sh\""])
	| map({ type: "command", command: . }))
	+ [{ type: "command", command: "$CLAUDE_PROJECT_DIR/.claude/hooks/project-own.sh" }]) } ] } }' \
	>"$WORK/spellings.json"
record "the every-spelling settings fixture builds" $?
ours_n=$((wired_n * 2 + 1))
run inspect --settings "$WORK/spellings.json"
expect_exit "inspect on every wired spelling, quoted and unquoted, exits 0" 0
expect_out "…claiming each one as ours, plus a quoted absolute path with a space" \
	"plugin_hook_entries: $ours_n"
expect_out "…with no suspect among them" "plugin_hook_suspects: 0"
run prune-hooks --settings "$WORK/spellings.json"
expect_exit "prune-hooks on them exits 0" 0
expect_out "…removing every one" "removed: $ours_n"
jq -e '[.hooks.PreToolUse[0].hooks[].command] == ["$CLAUDE_PROJECT_DIR/.claude/hooks/project-own.sh"]' \
	"$WORK/spellings.json" >/dev/null
record "…leaving only the project's own hook" $?

# --- An enabledPlugins VALUE that itself contains \` = \` ---
# The dead-key check used to re-parse its own `<key> = <value>` report line, so a string value like
# `x = y` moved the cut and turned a live key into `pdex@acme-marketplace = x`, reported
# dead against the install it actually names. The key list travels in its own channel now; the
# report line is presentation.

stage settings-value-with-equals.json eqvalue.json
run inspect --settings "$WORK/eqvalue.json" --plugin-root "$CACHE_ROOT"
expect_exit "inspect on a key whose value contains ' = ' exits 0" 0
expect_out "…finding exactly one prefix-matched key" "enabled_keys: 1"
expect_out "…and printing the whole line for a human" \
	"enabled_key: pdex@acme-marketplace = x = y"
expect_out "…while the key itself is read from the key channel, so it is NOT dead" \
	"dead_key: no (recorded acme-marketplace, resolved acme-marketplace)"
expect_not_out "…never carrying the value into the recorded name" "recorded acme-marketplace = x"
expect_not_out "…and never reported dead" "dead_key: yes"
assert_untouched "…and inspect wrote nothing" eqvalue.json

# --- A marketplace name containing a space ---
# The inspect report line is `<key> = <value>`; cutting the key at the FIRST space truncated
# `pdex@my fork` to `pdex@my` and called the live key dead.

SPACE_ROOT="$FIX/space-cache-root/plugins/cache/my fork/pdex/v0.1.0"
run resolve-marketplace --plugin-root "$SPACE_ROOT"
expect_exit "a marketplace name with a space resolves" 0
expect_stdout_is "…as the whole segment" "my fork"

stage settings-space-marketplace.json spacekey.json
run inspect --settings "$WORK/spacekey.json" --plugin-root "$SPACE_ROOT"
expect_exit "inspect against it exits 0" 0
expect_out "…finding exactly one prefix-matched key" "enabled_keys: 1"
expect_out "…reporting it whole" "enabled_key: pdex@my fork = true"
expect_out "…and the resolved name whole" "resolved_marketplace: my fork"
expect_out "…so the live key is NOT dead" "dead_key: no (recorded my fork, resolved my fork)"
expect_not_out "…never truncated at the first space" "recorded my,"
expect_not_out "…and never reported dead" "dead_key: yes"
assert_untouched "…and inspect wrote nothing" spacekey.json

# The signal still fires in the direction it is for: a recorded name that really is stale.
run inspect --settings "$WORK/spacekey.json" --plugin-root "$CACHE_ROOT"
expect_exit "…while a genuinely stale key against another install exits 0" 0
expect_out "…and is still reported dead, both names whole" \
	"dead_key: yes (recorded my fork, resolved acme-marketplace)"

# --- allow-store: the plan store's two rules in permissions.allow ---

AS_ROOT=/home/dev/.store
AS_EDIT='Edit(//home/dev/.store/**)'
AS_READ='Read(//home/dev/.store/**)'
AS_BOTH='["Edit(//home/dev/.store/**)","Read(//home/dev/.store/**)"]'
NL='
'
TAB=$(printf '\t')

# as_put <name> <json> — a settings file and its pristine twin.
as_put() {
	printf '%s\n' "$2" >"$WORK/$1"
	cp "$WORK/$1" "$WORK/$1.pristine"
}
as_allow() { jq -c '.permissions.allow' "$WORK/$1"; }
as_added() { printf 'settings: %s\nedit_rule: %s\nread_rule: %s' "$1" "$2" "$3"; }
as_checked() {
	printf 'settings: %s\nsettings_present: %s\nedit_rule: %s\nread_rule: %s' "$1" "$2" "$3" "$4"
}
as_mtime_pin() {
	touch -t 202001010000 "$WORK/$1"
	touch -t 202001010001 "$WORK/$1.mref"
}
as_mtime_kept() {
	newer=$(find "$WORK/$2" -newer "$WORK/$2.mref")
	[ -z "$newer" ]
	record "$1" $? "newer: $newer"
}

run --help
expect_out "--help gives the allow-store usage line" \
	"allow-store --settings <path> --store-root <dir> [--check]"
expect_out "--help documents the allow-store subcommand" "  allow-store  "
expect_out "--help documents --store-root" "  --store-root <dir>"
expect_out "--help documents --check" "  --check"
expect_out "--help says allow-store takes the user-level settings file" "user-level settings file"
# The exit-6 text is the lines from its entry to the next exit-code entry.
help_exit6=$(printf '%s\n' "$SS_OUT" | awk '/^  6 /{p=1; print; next} p && /^  [0-9] /{exit} p')
check_contains "permissions.allow" "$help_exit6" "--help names permissions.allow under exit 6"
expect_out "--help says an ASCII control character" "an ASCII control character"
expect_out "--help names the UTF-8 refusal" "not valid UTF-8"
grep -qF -e '.claude-pdex' -e '.claude/plans' "$SCRIPT"
[ $? -eq 1 ]
record "the script holds no plan-store path of its own" $?

as_new="$WORK/as/new/dir/settings.json"
run allow-store --settings "$as_new" --store-root "$AS_ROOT" --check
expect_exit "allow-store --check on an absent file exits 0" 0
expect_stdout_is "…reporting it absent and both rules absent" "$(as_checked "$as_new" no absent absent)"
[ ! -e "$WORK/as" ]
record "…and creates neither the file nor its directory" $?

run allow-store --settings "$as_new" --store-root "$AS_ROOT"
expect_exit "allow-store on an absent file exits 0" 0
expect_stdout_is "…reporting both rules added" "$(as_added "$as_new" added added)"
[ -d "$WORK/as/new/dir" ]
record "…creating the parent directory" $?
check "{\"permissions\":{\"allow\":$AS_BOTH}}" "$(jq -c . "$as_new" 2>&1)" \
	"…and a file holding the two rules, Edit first, and nothing else"

run allow-store --settings "$as_new" --store-root "$AS_ROOT" --check
expect_exit "allow-store --check after the add exits 0" 0
expect_stdout_is "…reporting both rules present" "$(as_checked "$as_new" yes present present)"

# Unrelated keys, permissions without allow.
as_put askeys.json '{ "env": { "A": "x & y \\1" }, "enabledPlugins": { "p@m": true }, "hooks": { "Stop": [ { "hooks": [ { "type": "command", "command": "echo hi" } ] } ] }, "permissions": { "deny": [ "Bash(rm:*)" ], "defaultMode": "acceptEdits" } }'
run allow-store --settings "$WORK/askeys.json" --store-root "$AS_ROOT" --check
expect_exit "allow-store --check on a file with no allow exits 0" 0
expect_stdout_is "…reporting both rules absent" "$(as_checked "$WORK/askeys.json" yes absent absent)"
assert_untouched "…and writes nothing" askeys.json
run allow-store --settings "$WORK/askeys.json" --store-root "$AS_ROOT"
expect_exit "allow-store on a file with no allow exits 0" 0
expect_stdout_is "…reporting both added" "$(as_added "$WORK/askeys.json" added added)"
check "$AS_BOTH" "$(as_allow askeys.json)" "…creating permissions.allow with the two rules"
check "$(jq -S 'del(.permissions.allow)' "$WORK/askeys.json.pristine")" \
	"$(jq -S 'del(.permissions.allow)' "$WORK/askeys.json")" \
	"…and every other key, permissions.deny and defaultMode included, compares equal"

# Other allow entries, one of them not a string.
as_put asothers.json '{ "permissions": { "allow": [ "Bash(ls:*)", 42, { "k": "v" }, null, "Read(//elsewhere/**)" ] } }'
run allow-store --settings "$WORK/asothers.json" --store-root "$AS_ROOT" --check
expect_stdout_is "allow-store --check beside other entries reports both absent" \
	"$(as_checked "$WORK/asothers.json" yes absent absent)"
assert_untouched "…and writes nothing" asothers.json
run allow-store --settings "$WORK/asothers.json" --store-root "$AS_ROOT"
expect_exit "allow-store beside other entries exits 0" 0
check '["Bash(ls:*)",42,{"k":"v"},null,"Read(//elsewhere/**)","Edit(//home/dev/.store/**)","Read(//home/dev/.store/**)"]' \
	"$(as_allow asothers.json)" "…keeping every entry in order and appending Edit then Read"

# Both present: no write at all.
as_put asboth.json '{"permissions":{"allow":["Read(//home/dev/.store/**)",  "Bash(ls:*)","Edit(//home/dev/.store/**)"]},   "model":"opus"}'
as_mtime_pin asboth.json
run allow-store --settings "$WORK/asboth.json" --store-root "$AS_ROOT" --check
expect_exit "allow-store --check with both rules present exits 0" 0
expect_stdout_is "…reporting both present" "$(as_checked "$WORK/asboth.json" yes present present)"
assert_untouched "…writing nothing" asboth.json
run allow-store --settings "$WORK/asboth.json" --store-root "$AS_ROOT"
expect_exit "allow-store with both rules present exits 0" 0
expect_stdout_is "…reporting both present" "$(as_added "$WORK/asboth.json" present present)"
assert_untouched "…leaving the bytes identical" asboth.json
as_mtime_kept "…and the mtime unchanged" asboth.json

# One present: only the other is added.
as_put asread.json '{ "permissions": { "allow": [ "Read(//home/dev/.store/**)", "Bash(ls:*)" ] } }'
run allow-store --settings "$WORK/asread.json" --store-root "$AS_ROOT" --check
expect_stdout_is "allow-store --check with only Read present says so" \
	"$(as_checked "$WORK/asread.json" yes absent present)"
assert_untouched "…and writes nothing" asread.json
run allow-store --settings "$WORK/asread.json" --store-root "$AS_ROOT"
expect_stdout_is "allow-store with only Read present adds Edit alone" \
	"$(as_added "$WORK/asread.json" added present)"
check '["Read(//home/dev/.store/**)","Bash(ls:*)","Edit(//home/dev/.store/**)"]' \
	"$(as_allow asread.json)" "…appended at the end"

as_put asedit.json '{ "permissions": { "allow": [ "Edit(//home/dev/.store/**)", "Bash(ls:*)" ] } }'
run allow-store --settings "$WORK/asedit.json" --store-root "$AS_ROOT" --check
expect_stdout_is "allow-store --check with only Edit present says so" \
	"$(as_checked "$WORK/asedit.json" yes present absent)"
run allow-store --settings "$WORK/asedit.json" --store-root "$AS_ROOT"
expect_stdout_is "allow-store with only Edit present adds Read alone" \
	"$(as_added "$WORK/asedit.json" present added)"
check '["Edit(//home/dev/.store/**)","Bash(ls:*)","Read(//home/dev/.store/**)"]' \
	"$(as_allow asedit.json)" "…appended at the end"

# A near miss is not a match.
for near in \
	'"Edit(/home/dev/.store/**)", "Read(/home/dev/.store/**)"' \
	'"Edit(//home/dev/.store//**)", "Read(//home/dev/.store//**)"' \
	'"Edit(//home/dev/.store2/**)", "Read(//home/dev/.store2/**)"' \
	'"Write(//home/dev/.store/**)"'
do
	as_put asnear.json "{ \"permissions\": { \"allow\": [ $near ] } }"
	run allow-store --settings "$WORK/asnear.json" --store-root "$AS_ROOT" --check
	expect_stdout_is "allow-store --check reports [$near] as no match" \
		"$(as_checked "$WORK/asnear.json" yes absent absent)"
	assert_untouched "…and writes nothing [$near]" asnear.json
	run allow-store --settings "$WORK/asnear.json" --store-root "$AS_ROOT"
	expect_stdout_is "allow-store adds both rules beside [$near]" \
		"$(as_added "$WORK/asnear.json" added added)"
	check "$(jq -c --arg e "$AS_EDIT" --arg r "$AS_READ" '.permissions.allow + [$e, $r]' \
		"$WORK/asnear.json.pristine")" "$(as_allow asnear.json)" "…keeping the near miss [$near]"
done

# The rule match is case-sensitive.
as_put ascase.json '{ "permissions": { "allow": [ "edit(//home/dev/.store/**)", "READ(//home/dev/.store/**)" ] } }'
run allow-store --settings "$WORK/ascase.json" --store-root "$AS_ROOT" --check
expect_stdout_is "allow-store --check reports a rule differing only in case as absent" \
	"$(as_checked "$WORK/ascase.json" yes absent absent)"
run allow-store --settings "$WORK/ascase.json" --store-root "$AS_ROOT"
expect_stdout_is "allow-store adds both rules beside ones differing only in case" \
	"$(as_added "$WORK/ascase.json" added added)"
check '["edit(//home/dev/.store/**)","READ(//home/dev/.store/**)","Edit(//home/dev/.store/**)","Read(//home/dev/.store/**)"]' \
	"$(as_allow ascase.json)" "…keeping the lower-case ones"

# --check belongs to allow-store alone.
as_put ascheck.json '{ "model": "opus" }'
for sub in enable prune-hooks inspect resolve-marketplace; do
	run "$sub" --settings "$WORK/ascheck.json" --key pdex@m --plugin-root "$CHECKOUT_ROOT" --check
	expect_exit "$sub with --check is refused with exit 1" 1
	check_contains "--check" "$SS_ERR" "…naming it ($sub)"
	check 1 "$(printf '%s\n' "$SS_ERR" | wc -l | tr -d ' ')" "…on one stderr line ($sub)"
	assert_untouched "…leaving the file byte-identical ($sub)" ascheck.json
done
rm -f "$WORK/ascheck-absent.json"
run enable --settings "$WORK/ascheck-absent.json" --key pdex@m --check
expect_exit "enable --check on an absent file is refused with exit 1" 1
[ ! -e "$WORK/ascheck-absent.json" ]
record "…and the file stays absent" $?

# Unparseable and unusable shapes: refused in both modes, nothing written.
as_put asbad.json '{ "permissions": { "allow": [], }, }'
as_put asperm.json '{ "permissions": "allow-all", "model": "opus" }'
as_put asallow.json '{ "permissions": { "allow": { "Edit": true } } }'
for mode in write check; do
	flag=""
	[ "$mode" = "check" ] && flag="--check"
	run allow-store --settings "$WORK/asbad.json" --store-root "$AS_ROOT" $flag
	expect_exit "allow-store ($mode) refuses unparseable JSON with exit 2" 2
	check_contains "jq: " "$SS_ERR" "…quoting jq's error ($mode)"
	assert_untouched "…and writes nothing ($mode)" asbad.json
	run allow-store --settings "$WORK/asperm.json" --store-root "$AS_ROOT" $flag
	expect_exit "allow-store ($mode) refuses a permissions that is not an object with exit 6" 6
	check_contains ".permissions in $WORK/asperm.json is a string" "$SS_ERR" "…naming the type ($mode)"
	assert_untouched "…and writes nothing ($mode)" asperm.json
	run allow-store --settings "$WORK/asallow.json" --store-root "$AS_ROOT" $flag
	expect_exit "allow-store ($mode) refuses a permissions.allow that is not an array with exit 6" 6
	check_contains ".permissions.allow in $WORK/asallow.json is a object" "$SS_ERR" \
		"…naming the type ($mode)"
	assert_untouched "…and writes nothing ($mode)" asallow.json
done

# Refused store roots: exit 1, one stderr line, nothing written, an absent file left absent.
as_put asrefuse.json '{ "permissions": { "allow": [ "Bash(ls:*)" ] } }'
as_refuse() {
	r_label=$1
	r_needle=$2
	shift 2
	run allow-store --settings "$WORK/asrefuse.json" "$@"
	expect_exit "$r_label is refused with exit 1" 1
	check_contains "$r_needle" "$SS_ERR" "…naming the cause ($r_label)"
	check 1 "$(printf '%s\n' "$SS_ERR" | wc -l | tr -d ' ')" "…on one stderr line ($r_label)"
	assert_untouched "…leaving the file byte-identical ($r_label)" asrefuse.json
	run allow-store --settings "$WORK/asrefuse-absent/settings.json" "$@"
	expect_exit "…and on an absent file ($r_label)" 1
	[ ! -e "$WORK/asrefuse-absent" ]
	record "…which stays absent ($r_label)" $?
}
as_refuse "a missing --store-root" "requires --store-root"
as_refuse "an empty --store-root" "--store-root is empty" --store-root ""
as_refuse "--store-root /" "is the file system root" --store-root /
as_refuse "--store-root ///" "is the file system root" --store-root ///
as_refuse "a relative --store-root" "must start with /" --store-root home/dev/.store
as_refuse "a --store-root with a line break" "control character" --store-root "/home/dev/a${NL}b"
as_refuse "a --store-root ending in a line break" "control character" --store-root "/home/dev/a${NL}"
as_refuse "a --store-root with a tab" "control character" --store-root "/home/dev/a${TAB}b"
for c in '(' ')' '*' '?' '[' ']' '{' '}'; do
	as_refuse "a --store-root holding $c" "'$c'" --store-root "/home/dev/a${c}b"
	check_contains "would not mean this folder" "$SS_ERR" "…saying why ($c)"
done
as_refuse "a refused --store-root under --check" "'*'" --store-root '/home/dev/a*b' --check

# A control byte or a non-UTF-8 root is refused the same way under every shell and locale.
as_shells="/bin/sh"
command -v dash >/dev/null 2>&1 && as_shells="/bin/sh $(command -v dash)"
for sh_bin in $as_shells; do
	for loc in C en_US.UTF-8; do
		for spec in 'tab:\t' 'cr:\r' 'lf:\n' 'byte 1:\001' 'byte 127:\177'; do
			root=$(printf "/home/dev/a${spec#*:}b")
			env LC_ALL=$loc "$sh_bin" "$SCRIPT" allow-store --settings "$WORK/asrefuse.json" \
				--store-root "$root" >/dev/null 2>"$WORK/.stderr"
			st=$?
			check 1 "$st" "a --store-root with ${spec%%:*} is refused [$sh_bin $loc]"
			check_contains "control character" "$(cat "$WORK/.stderr")" "…as a control character [${spec%%:*} $sh_bin $loc]"
		done
		root=$(printf '/home/dev/a\205b')
		env LC_ALL=$loc "$sh_bin" "$SCRIPT" allow-store --settings "$WORK/asrefuse.json" \
			--store-root "$root" >/dev/null 2>"$WORK/.stderr"
		st=$?
		check 1 "$st" "a --store-root that is not UTF-8 is refused [$sh_bin $loc]"
		check_contains "not valid UTF-8" "$(cat "$WORK/.stderr")" "…saying so [$sh_bin $loc]"
		rm -f "$WORK/asaccent.json"
		env LC_ALL=$loc "$sh_bin" "$SCRIPT" allow-store --settings "$WORK/asaccent.json" \
			--store-root "/home/é/.store" >/dev/null 2>&1
		st=$?
		check 0 "$st" "a --store-root holding a UTF-8 letter is accepted [$sh_bin $loc]"
		check '["Edit(//home/é/.store/**)","Read(//home/é/.store/**)"]' "$(as_allow asaccent.json 2>&1)" \
			"…and the rules hold it byte for byte [$sh_bin $loc]"
	done
done

# Trailing slashes are dropped; a space is allowed and kept.
for root in /home/dev/.store/ /home/dev/.store///; do
	rm -f "$WORK/astrail.json"
	run allow-store --settings "$WORK/astrail.json" --store-root "$root"
	expect_exit "allow-store with --store-root $root exits 0" 0
	check "$AS_BOTH" "$(as_allow astrail.json 2>&1)" "…giving the same rules as without the slash ($root)"
done
run allow-store --settings "$WORK/asspace.json" --store-root "/home/dev/my store"
expect_exit "allow-store with a space in --store-root exits 0" 0
check '["Edit(//home/dev/my store/**)","Read(//home/dev/my store/**)"]' "$(as_allow asspace.json 2>&1)" \
	"…and the rules hold the space"

# --- allow-store on a linked, protected or unusable settings file ---

as_mode() { ls -ln "$1" | cut -c1-10; }
as_entries() { ls -A "$1" | tr '\n' ' '; }
as_one_line() { check 1 "$(printf '%s\n' "$SS_ERR" | wc -l | tr -d ' ')" "$1"; }
AS_NOT_ROOT=yes
[ "$(id -u)" -eq 0 ] && AS_NOT_ROOT=""

# A link is followed to its target, which is rewritten; the link stays as it is.
mkdir -p "$WORK/asl/dot" "$WORK/asl/home"
as_put asl/dot/settings.json '{ "model": "opus" }'
ln -s "$WORK/asl/dot/settings.json" "$WORK/asl/home/settings.json"
run allow-store --settings "$WORK/asl/home/settings.json" --store-root "$AS_ROOT" --check
expect_exit "allow-store --check through a link exits 0" 0
expect_stdout_is "…reporting the target present, under the path as given" \
	"$(as_checked "$WORK/asl/home/settings.json" yes absent absent)"
run allow-store --settings "$WORK/asl/home/settings.json" --store-root "$AS_ROOT"
expect_exit "allow-store through a link exits 0" 0
expect_stdout_is "…reporting both added, under the path as given" \
	"$(as_added "$WORK/asl/home/settings.json" added added)"
[ -L "$WORK/asl/home/settings.json" ]
record "…the link is still a link" $?
check "$WORK/asl/dot/settings.json" "$(readlink "$WORK/asl/home/settings.json")" "…pointing where it did"
check "$AS_BOTH" "$(as_allow asl/dot/settings.json)" "…and the target holds the two rules"
check "opus" "$(jq -r .model "$WORK/asl/dot/settings.json")" "…beside its other keys"
check "settings.json settings.json.pristine " "$(as_entries "$WORK/asl/dot")" \
	"…and no temporary file is left beside the target"
check "settings.json " "$(as_entries "$WORK/asl/home")" "…nor beside the link"

# A chain of relative links: each target is read against the directory of the link holding it.
mkdir -p "$WORK/asl/c1" "$WORK/asl/c2"
as_put asl/c2/real.json '{ "model": "opus" }'
as_put asl/c1/real.json '{ "decoy": true }'
ln -s ../c2/hop "$WORK/asl/c1/settings.json"
ln -s real.json "$WORK/asl/c2/hop"
run allow-store --settings "$WORK/asl/c1/settings.json" --store-root "$AS_ROOT"
expect_exit "allow-store through a chain of relative links exits 0" 0
check "$AS_BOTH" "$(as_allow asl/c2/real.json)" "…writing the final target, each hop read beside its link"
assert_untouched "…not a same-named file beside the first link" asl/c1/real.json
[ -L "$WORK/asl/c1/settings.json" ] && [ -L "$WORK/asl/c2/hop" ]
record "…and both links stay links" $?

# 40 links are followed; 41, or a loop, is exit 1 with nothing created.
mkdir -p "$WORK/asl/chain"
as_put asl/chain/real.json '{}'
prev=real.json
i=1
while [ "$i" -le 41 ]; do
	ln -s "$prev" "$WORK/asl/chain/l$i"
	prev=l$i
	i=$((i + 1))
done
run allow-store --settings "$WORK/asl/chain/l40" --store-root "$AS_ROOT"
expect_exit "allow-store through 40 links exits 0" 0
check "$AS_BOTH" "$(as_allow asl/chain/real.json)" "…writing the final target"
as_put asl/chain/real.json '{}'
before=$(as_entries "$WORK/asl/chain")
run allow-store --settings "$WORK/asl/chain/l41" --store-root "$AS_ROOT"
expect_exit "allow-store through 41 links is refused with exit 1" 1
check_contains "$WORK/asl/chain/l41" "$SS_ERR" "…naming the path"
as_one_line "…on one stderr line (41 links)"
assert_untouched "…writing nothing (41 links)" asl/chain/real.json
check "$before" "$(as_entries "$WORK/asl/chain")" "…and creating nothing (41 links)"
mkdir -p "$WORK/asl/loop"
ln -s b "$WORK/asl/loop/a"
ln -s a "$WORK/asl/loop/b"
for flag in "" --check; do
	run allow-store --settings "$WORK/asl/loop/a" --store-root "$AS_ROOT" $flag
	expect_exit "allow-store on a link loop is refused with exit 1 [$flag]" 1
	as_one_line "…on one stderr line (loop) [$flag]"
	check "a b " "$(as_entries "$WORK/asl/loop")" "…and creates nothing (loop) [$flag]"
done

# A link to an absent file in an existing directory: --check reports it absent, a write creates it.
mkdir -p "$WORK/asl/d1" "$WORK/asl/d2"
ln -s "$WORK/asl/d2/new.json" "$WORK/asl/d1/settings.json"
run allow-store --settings "$WORK/asl/d1/settings.json" --store-root "$AS_ROOT" --check
expect_exit "allow-store --check on a link to an absent file exits 0" 0
expect_stdout_is "…reporting it absent" "$(as_checked "$WORK/asl/d1/settings.json" no absent absent)"
check "" "$(as_entries "$WORK/asl/d2")" "…and creating nothing"
run allow-store --settings "$WORK/asl/d1/settings.json" --store-root "$AS_ROOT"
expect_exit "allow-store on a link to an absent file exits 0" 0
expect_stdout_is "…reporting both added" "$(as_added "$WORK/asl/d1/settings.json" added added)"
check "{\"permissions\":{\"allow\":$AS_BOTH}}" "$(jq -c . "$WORK/asl/d2/new.json" 2>&1)" \
	"…creating the target with the two rules"
[ -L "$WORK/asl/d1/settings.json" ]
record "…and the link stays a link" $?

# A link to an absent file in an absent directory: refused, no directory made.
mkdir -p "$WORK/asl/d3"
ln -s "$WORK/asl/d4/sub/new.json" "$WORK/asl/d3/settings.json"
run allow-store --settings "$WORK/asl/d3/settings.json" --store-root "$AS_ROOT"
expect_exit "allow-store on a link into an absent directory is refused with exit 1" 1
as_one_line "…on one stderr line (absent target directory)"
[ ! -e "$WORK/asl/d4" ]
record "…and creates no directory" $?

# The rewritten file keeps its permission bits.
for m in 600 640; do
	as_put "asmode$m.json" '{ "model": "opus" }'
	chmod "$m" "$WORK/asmode$m.json"
	want=$(as_mode "$WORK/asmode$m.json")
	run allow-store --settings "$WORK/asmode$m.json" --store-root "$AS_ROOT"
	expect_exit "allow-store on a mode $m file exits 0" 0
	check "$AS_BOTH" "$(as_allow "asmode$m.json")" "…adding the two rules (mode $m)"
	check "$want" "$(as_mode "$WORK/asmode$m.json")" "…and the file keeps mode $m"
done
mkdir -p "$WORK/asl/m"
as_put asl/m/real.json '{}'
chmod 600 "$WORK/asl/m/real.json"
ln -s real.json "$WORK/asl/m/settings.json"
run allow-store --settings "$WORK/asl/m/settings.json" --store-root "$AS_ROOT"
expect_exit "allow-store through a link to a mode 600 file exits 0" 0
check "-rw-------" "$(as_mode "$WORK/asl/m/real.json")" "…and the target keeps mode 600"

# The replacement file is made beside the link's final target, so a read-only link directory suffices.
if [ -n "$AS_NOT_ROOT" ]; then
	mkdir -p "$WORK/asl/ro" "$WORK/asl/rotgt"
	as_put asl/rotgt/real.json '{}'
	ln -s "$WORK/asl/rotgt/real.json" "$WORK/asl/ro/settings.json"
	ro_before=$(as_entries "$WORK/asl/ro")
	chmod 555 "$WORK/asl/ro"
	run allow-store --settings "$WORK/asl/ro/settings.json" --store-root "$AS_ROOT"
	chmod 755 "$WORK/asl/ro"
	expect_exit "allow-store through a link in a read-only directory exits 0" 0
	check "{\"permissions\":{\"allow\":$AS_BOTH}}" "$(jq -c . "$WORK/asl/rotgt/real.json" 2>&1)" \
		"…the target holds the two rules (read-only link directory)"
	[ -L "$WORK/asl/ro/settings.json" ]
	record "…and the link stays a link (read-only link directory)" $?
	check "$ro_before" "$(as_entries "$WORK/asl/ro")" "…and the read-only directory holds the same entries"
fi

# A directory, directly or through a link: exit 1 in both modes, nothing written or created.
mkdir -p "$WORK/asl/dir/settings.json" "$WORK/asl/dirlink"
ln -s "$WORK/asl/dir/settings.json" "$WORK/asl/dirlink/settings.json"
for p in "$WORK/asl/dir/settings.json" "$WORK/asl/dirlink/settings.json"; do
	for flag in "" --check; do
		run allow-store --settings "$p" --store-root "$AS_ROOT" $flag
		expect_exit "allow-store on a directory is refused with exit 1 [$p $flag]" 1
		check_contains "$WORK/asl/dir/settings.json" "$SS_ERR" "…naming the path [$p $flag]"
		check_contains "not a regular file" "$SS_ERR" "…and the cause [$p $flag]"
		as_one_line "…on one stderr line [$p $flag]"
		check "" "$(as_entries "$WORK/asl/dir/settings.json")" "…writing nothing into it [$p $flag]"
		check "settings.json " "$(as_entries "$WORK/asl/dir")" "…nor beside it [$p $flag]"
	done
done

# A file that cannot be read: exit 1 in both modes. One that cannot be written: exit 1 on a write,
# reported as usual under --check.
if [ -n "$AS_NOT_ROOT" ]; then
	mkdir -p "$WORK/asl/unr"
	as_put asl/unr/settings.json '{}'
	chmod 200 "$WORK/asl/unr/settings.json"
	for flag in "" --check; do
		run allow-store --settings "$WORK/asl/unr/settings.json" --store-root "$AS_ROOT" $flag
		expect_exit "allow-store on an unreadable file is refused with exit 1 [$flag]" 1
		check_contains "$WORK/asl/unr/settings.json" "$SS_ERR" "…naming the path (unreadable) [$flag]"
		check_contains "not readable" "$SS_ERR" "…and the cause (unreadable) [$flag]"
		as_one_line "…on one stderr line (unreadable) [$flag]"
		check "settings.json settings.json.pristine " "$(as_entries "$WORK/asl/unr")" \
			"…creating nothing (unreadable) [$flag]"
	done
	chmod 600 "$WORK/asl/unr/settings.json"
	assert_untouched "…and the unreadable file was not written" asl/unr/settings.json

	mkdir -p "$WORK/asl/unw"
	as_put asl/unw/settings.json '{ "model": "opus" }'
	chmod 444 "$WORK/asl/unw/settings.json"
	run allow-store --settings "$WORK/asl/unw/settings.json" --store-root "$AS_ROOT"
	expect_exit "allow-store on an unwritable file is refused with exit 1" 1
	check_contains "$WORK/asl/unw/settings.json" "$SS_ERR" "…naming the path (unwritable)"
	check_contains "not writable" "$SS_ERR" "…and the cause (unwritable)"
	as_one_line "…on one stderr line (unwritable)"
	assert_untouched "…writing nothing (unwritable)" asl/unw/settings.json
	check "-r--r--r--" "$(as_mode "$WORK/asl/unw/settings.json")" "…leaving the file in place, mode 444"
	check "settings.json settings.json.pristine " "$(as_entries "$WORK/asl/unw")" \
		"…and creating nothing (unwritable)"
	run allow-store --settings "$WORK/asl/unw/settings.json" --store-root "$AS_ROOT" --check
	expect_exit "allow-store --check on a readable, unwritable file exits 0" 0
	expect_stdout_is "…reporting it as usual" \
		"$(as_checked "$WORK/asl/unw/settings.json" yes absent absent)"
	chmod 644 "$WORK/asl/unw/settings.json"
fi

# A file that is not one JSON value is exit 2; one value that is not an object is exit 6.
mkdir -p "$WORK/asl/val"
as_val() {
	v_label=$1
	v_code=$2
	v_needle=$3
	for flag in "" --check; do
		run allow-store --settings "$WORK/asl/val/settings.json" --store-root "$AS_ROOT" $flag
		expect_exit "allow-store on $v_label exits $v_code [$flag]" "$v_code"
		check_contains "$v_needle" "$SS_ERR" "…saying so ($v_label) [$flag]"
		check_contains "$WORK/asl/val/settings.json" "$SS_ERR" "…naming the path ($v_label) [$flag]"
		as_one_line "…on one stderr line ($v_label) [$flag]"
		assert_untouched "…writing nothing ($v_label) [$flag]" asl/val/settings.json
		check "settings.json settings.json.pristine " "$(as_entries "$WORK/asl/val")" \
			"…and creating nothing ($v_label) [$flag]"
	done
}
: >"$WORK/asl/val/settings.json"
cp "$WORK/asl/val/settings.json" "$WORK/asl/val/settings.json.pristine"
as_val "an empty file" 2 "not one JSON value"
printf ' \n\t\n' >"$WORK/asl/val/settings.json"
cp "$WORK/asl/val/settings.json" "$WORK/asl/val/settings.json.pristine"
as_val "a file of white space" 2 "not one JSON value"
as_put asl/val/settings.json '{ "a": 1 } { "b": 2 }'
as_val "two JSON values" 2 "not one JSON value"
as_put asl/val/settings.json 'not json at all'
as_val "text that does not parse" 2 "not one JSON value"
check_contains "jq: " "$SS_ERR" "…quoting jq's error on that one line"
for v in null '[]' '"x"' 1 true; do
	as_put asl/val/settings.json "$v"
	t=$(jq -r type "$WORK/asl/val/settings.json")
	as_val "a file holding $v" 6 "is of type $t, not an object"
done

run --help
# Each phrase is read from the lines of its own exit-code entry in the help.
help_exit_lines() { printf '%s\n' "$SS_OUT" | awk -v n="$1" '$1 == n && /^  [0-9] /{p=1; print; next} p && /^  [0-9] /{exit} p'; }
check_contains "not a regular file" "$(help_exit_lines 1)" "--help names a non-regular allow-store settings under exit 1"
check_contains "not one JSON value" "$(help_exit_lines 2)" "--help names a file of no or several values under exit 2"
check_contains "allow-store, the file holds one value that is not an object" "$(help_exit_lines 6)" \
	"--help names a settings value that is not an object under exit 6"
check_contains "settings_present: no" "$(help_exit_lines 1)" "--help says --check on an absent link target is exit 0 under exit 1"

# Usage errors.
run allow-store --store-root "$AS_ROOT"
expect_exit "allow-store without --settings is a usage error" 1
expect_out "…naming it" "requires --settings"
run allow-store --settings "$WORK/asusage.json" --store-root "$AS_ROOT" --bogus
expect_exit "allow-store with an unknown flag is a usage error" 1
expect_out "…naming it" "unknown option: --bogus"
run allow-store --settings "$WORK/asusage.json" --store-root
expect_exit "--store-root with no value is a usage error" 1
[ ! -e "$WORK/asusage.json" ]
record "…and none of those created the settings file" $?

# --- --user-settings: the script derives the user-level settings path itself ---

# us_run <HOME|-unset> <CLAUDE_CONFIG_DIR|-unset> <args…> — like run, with those two set or unset.
us_run() {
	(
		if [ "$1" = -unset ]; then unset HOME; else HOME=$1; export HOME; fi
		if [ "$2" = -unset ]; then unset CLAUDE_CONFIG_DIR; else CLAUDE_CONFIG_DIR=$2; export CLAUDE_CONFIG_DIR; fi
		shift 2
		sh "$SCRIPT" "$@" >"$WORK/.stdout" 2>"$WORK/.stderr"
	)
	SS_STATUS=$?
	SS_OUT=$(cat "$WORK/.stdout")
	SS_ERR=$(cat "$WORK/.stderr")
	SS_ALL="$SS_OUT
$SS_ERR"
}
US="$WORK/us"
US_KEY="pdex@acme-marketplace"
mkdir -p "$US/config" "$US/home" "$US/home-empty" "$US/home-only"

us_run "$US/home" "$US/config" allow-store --user-settings --store-root "$AS_ROOT"
expect_exit "allow-store --user-settings with CLAUDE_CONFIG_DIR set exits 0" 0
expect_stdout_is "…naming the settings file in CLAUDE_CONFIG_DIR" "$(as_added "$US/config/settings.json" added added)"
check "$AS_BOTH" "$(jq -c '.permissions.allow' "$US/config/settings.json" 2>&1)" "…and writing both rules there"
[ ! -e "$US/home/.claude" ]
record "…and nothing under HOME" $?

us_run "$US/home-only" -unset allow-store --user-settings --store-root "$AS_ROOT"
expect_exit "allow-store --user-settings with CLAUDE_CONFIG_DIR unset exits 0" 0
expect_stdout_is "…naming the settings file under HOME" "$(as_added "$US/home-only/.claude/settings.json" added added)"
check "$AS_BOTH" "$(jq -c '.permissions.allow' "$US/home-only/.claude/settings.json" 2>&1)" "…and writing both rules there"

us_run "$US/home-empty" "" allow-store --user-settings --store-root "$AS_ROOT" --check
expect_exit "allow-store --check --user-settings with an empty CLAUDE_CONFIG_DIR exits 0" 0
expect_stdout_is "…reading the settings file under HOME" \
	"$(as_checked "$US/home-empty/.claude/settings.json" no absent absent)"
us_run "$US/home-empty" "" allow-store --user-settings --store-root "$AS_ROOT"
expect_stdout_is "…and allow-store with an empty CLAUDE_CONFIG_DIR names the file under HOME" \
	"$(as_added "$US/home-empty/.claude/settings.json" added added)"
check "$AS_BOTH" "$(jq -c '.permissions.allow' "$US/home-empty/.claude/settings.json" 2>&1)" "…and writes both rules there"

us_run "$US/home" "$US/config" inspect --user-settings
expect_exit "inspect --user-settings on a file without the plugin key exits 0" 0
expect_out "…naming the file it read" "settings: $US/config/settings.json
"
us_run "$US/home" -unset inspect --user-settings
expect_exit "inspect --user-settings with no file under HOME exits 5" 5
expect_out "…naming the path it looked at" "settings: $US/home/.claude/settings.json
settings_present: no"

as_put usboth.json '{ "model": "opus" }'
for sub in inspect allow-store; do
	us_run "$US/home" "$US/config" "$sub" --user-settings --settings "$WORK/usboth.json" --store-root "$AS_ROOT"
	expect_exit "$sub with --user-settings and --settings is a usage error" 1
	check_contains "--user-settings and --settings" "$SS_ERR" "…naming both ($sub)"
	check "" "$SS_OUT" "…printing no report ($sub)"
	us_run "$US/home" "$US/config" "$sub" --settings "$WORK/usboth.json" --user-settings --store-root "$AS_ROOT"
	expect_exit "$sub with --settings before --user-settings is a usage error too" 1
done
us_run "$US/home" "$US/config" allow-store --user-settings --settings "" --store-root "$AS_ROOT"
expect_exit "allow-store with --user-settings and an empty --settings is a usage error" 1
assert_untouched "…and none wrote the --settings file" usboth.json
[ ! -e "$US/home/.claude" ]
record "…nor anything under HOME" $?

for sub in enable prune-hooks resolve-marketplace; do
	us_run "$US/home" "$US/config" "$sub" --user-settings --key "$US_KEY" --plugin-root "$CHECKOUT_ROOT"
	expect_exit "$sub with --user-settings is a usage error" 1
	check_contains "--user-settings applies to inspect and allow-store only" "$SS_ERR" "…naming it ($sub)"
done

for us_case in "unset unset" "empty empty" "unset empty" "empty unset"; do
	us_h=${us_case% *}
	us_c=${us_case#* }
	[ "$us_h" = unset ] && us_h=-unset || us_h=""
	[ "$us_c" = unset ] && us_c=-unset || us_c=""
	for sub in inspect allow-store; do
		us_run "$us_h" "$us_c" "$sub" --user-settings --store-root "$AS_ROOT"
		expect_exit "$sub --user-settings with HOME and CLAUDE_CONFIG_DIR $us_case is a usage error" 1
		check_contains "--user-settings needs CLAUDE_CONFIG_DIR or HOME" "$SS_ERR" "…naming both variables ($sub, $us_case)"
		check "" "$SS_OUT" "…printing no report ($sub, $us_case)"
	done
done

rm -f "$US/config/settings.json"
us_run "$US/home" "$US/config" allow-store --settings "$WORK/usplain.json" --store-root "$AS_ROOT"
expect_exit "allow-store --settings with CLAUDE_CONFIG_DIR set exits 0" 0
expect_stdout_is "…naming the --settings file" "$(as_added "$WORK/usplain.json" added added)"
[ ! -e "$US/config/settings.json" ] && [ ! -e "$US/home/.claude" ]
record "…and touching neither CLAUDE_CONFIG_DIR nor HOME" $?
us_run "$US/home" "$US/config" inspect --settings "$WORK/usplain.json"
expect_out "inspect --settings with CLAUDE_CONFIG_DIR set reads the --settings file" "settings: $WORK/usplain.json
"

run --help
expect_out "--help gives the inspect --user-settings usage line" \
	"inspect --user-settings [--plugin-root <dir>] [--marketplaces <file>]"
expect_out "--help gives the allow-store --user-settings usage line" \
	"allow-store --user-settings --store-root <dir> [--check]"
expect_out "--help documents --user-settings" "  --user-settings  "
expect_out "--help names the --user-settings path" 'CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json'
# The default for the user's Claude Code folder is written once, for both of its uses.
check 1 "$(grep -c 'CLAUDE_CONFIG_DIR:-\$HOME' "$SCRIPT" | tr -d ' ')" \
	"the script spells the config-folder default in one line"

# --- enable --share: the marketplace's address into extraKnownMarketplaces ---

SH_KEY=pdex@acme-marketplace
KM_GH="$WORK/km-github.json"
jq -n '{
	"acme-marketplace": { source: { source: "github", repo: "acme/plugins", path: "sub" },
		installLocation: "/x/acme", lastUpdated: "2026-01-01T00:00:00.000Z" },
	"other": { source: { source: "directory", path: "/y" } } }' >"$KM_GH"
cp "$KM_GH" "$KM_GH.pristine"
SH_BASE='{ "model": "opus", "extraKnownMarketplaces": { "other-mkt": { "source": { "source": "github", "repo": "x/other" } } }, "env": { "A": "1" } }'

as_put shgh.json "$SH_BASE"
run enable --settings "$WORK/shgh.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
expect_exit "enable --share with a github source exits 0" 0
expect_stdout_is "…reporting the key, the share entry added and one write" "key: $SH_KEY
share: added
settings: $WORK/shgh.json written (updated)"
check '{"source":{"source":"github","repo":"acme/plugins"}}' \
	"$(jq -c '.extraKnownMarketplaces["acme-marketplace"]' "$WORK/shgh.json")" \
	"…writing only source and repo"
check true "$(jq -c --arg k "$SH_KEY" '.enabledPlugins[$k]' "$WORK/shgh.json")" "…and the key, in the same write"
check '["other-mkt","acme-marketplace"]' "$(jq -c '.extraKnownMarketplaces | keys_unsorted' "$WORK/shgh.json")" \
	"…after the other extraKnownMarketplaces entry"
check "$(jq -c '.extraKnownMarketplaces["other-mkt"]' "$WORK/shgh.json.pristine")" \
	"$(jq -c '.extraKnownMarketplaces["other-mkt"]' "$WORK/shgh.json")" "…which is unchanged"
check '["model","extraKnownMarketplaces","env","enabledPlugins"]' "$(jq -c 'keys_unsorted' "$WORK/shgh.json")" \
	"…and every settings key keeps its order"
check "$(jq -cS 'del(.enabledPlugins, .extraKnownMarketplaces)' "$WORK/shgh.json.pristine")" \
	"$(jq -cS 'del(.enabledPlugins, .extraKnownMarketplaces)' "$WORK/shgh.json")" "…and its value"
assert_untouched "…and the known marketplaces file is not written" km-github.json

as_put shon.json '{ "enabledPlugins": { "pdex@acme-marketplace": true } }'
run enable --settings "$WORK/shon.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
expect_exit "enable --share with the key already true and no entry exits 0" 0
expect_stdout_is "…writing the entry all the same" "key: $SH_KEY
share: added
settings: $WORK/shon.json written (updated)"
check '{"source":{"source":"github","repo":"acme/plugins"}}' \
	"$(jq -c '.extraKnownMarketplaces["acme-marketplace"]' "$WORK/shon.json")" "…which the file now holds"

cp "$WORK/shgh.json" "$WORK/shgh.json.pristine"
as_mtime_pin shgh.json
run enable --settings "$WORK/shgh.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
expect_exit "enable --share with both keys already as wanted exits 0" 0
expect_stdout_is "…reporting the entry present and nothing written" "key: $SH_KEY
share: present
settings: $WORK/shgh.json unchanged (already enabled)"
assert_untouched "…leaving the bytes identical" shgh.json
as_mtime_kept "…and the mtime unchanged" shgh.json

# git with a ref, without one, with an empty one; a github ref that is not a string is dropped.
KM_GIT="$WORK/km-git.json"
jq -n '{
	m1: { source: { source: "git", url: "https://git.example/p.git", ref: "v1.2" } },
	m2: { source: { source: "git", url: "https://git.example/p.git" } },
	m3: { source: { source: "git", url: "https://git.example/p.git", ref: "" } },
	m4: { source: { source: "github", repo: "o/r", ref: 5 } },
	m5: { source: { source: "github", repo: "o/r", ref: "main" } } }' >"$KM_GIT"
for spec in \
	'm1|{"source":{"source":"git","url":"https://git.example/p.git","ref":"v1.2"}}' \
	'm2|{"source":{"source":"git","url":"https://git.example/p.git"}}' \
	'm3|{"source":{"source":"git","url":"https://git.example/p.git"}}' \
	'm4|{"source":{"source":"github","repo":"o/r"}}' \
	'm5|{"source":{"source":"github","repo":"o/r","ref":"main"}}'
do
	m=${spec%%|*}
	rm -f "$WORK/shgit.json"
	run enable --settings "$WORK/shgit.json" --key "pdex@$m" --share --marketplaces "$KM_GIT"
	expect_exit "enable --share for $m exits 0" 0
	check "${spec#*|}" "$(jq -c --arg m "$m" '.extraKnownMarketplaces[$m]' "$WORK/shgit.json" 2>&1)" \
		"…writing source, address and only a non-empty string ref ($m)"
done

# An http(s) address loses its user[:password]@ part and says so; an ssh address is a login, kept.
KM_CRED="$WORK/km-cred.json"
jq -n '{
	c1: { source: { source: "git", url: "https://user:token@host/o/r.git" } },
	c2: { source: { source: "git", url: "http://user@host/o/r.git" } },
	c3: { source: { source: "git", url: "git@github.com:o/r.git" } },
	c4: { source: { source: "git", url: "ssh://git@host/o/r.git" } } }' >"$KM_CRED"
for spec in \
	'c1|https://host/o/r.git|yes' \
	'c2|http://host/o/r.git|yes' \
	'c3|git@github.com:o/r.git|no' \
	'c4|ssh://git@host/o/r.git|no'
do
	m=${spec%%|*}
	rest=${spec#*|}
	rm -f "$WORK/shcred.json"
	run enable --settings "$WORK/shcred.json" --key "pdex@$m" --share --marketplaces "$KM_CRED"
	expect_exit "enable --share for $m exits 0" 0
	check "${rest%|*}" "$(jq -r --arg m "$m" '.extraKnownMarketplaces[$m].source.url' "$WORK/shcred.json" 2>&1)" \
		"…sharing the address $m without credentials"
	if [ "${rest#*|}" = yes ]; then
		expect_out "…and saying they were left out ($m)" "credentials left out of the shared address"
	else
		expect_not_out "…with no credentials notice ($m)" "credentials left out"
	fi
done

# The notice comes only with an entry this run adds: not for one present or kept.
rm -f "$WORK/shcred.json"
run enable --settings "$WORK/shcred.json" --key "pdex@c1" --share --marketplaces "$KM_CRED"
run enable --settings "$WORK/shcred.json" --key "pdex@c1" --share --marketplaces "$KM_CRED"
expect_out "enable --share again on a credentialed address reports the entry present" "share: present"
expect_not_out "…with no credentials notice" "credentials left out"
as_put shcred.json '{ "extraKnownMarketplaces": { "c1": { "source": { "source": "git", "url": "https://user:token@host/o/r.git" } } } }'
run enable --settings "$WORK/shcred.json" --key "pdex@c1" --share --marketplaces "$KM_CRED"
expect_out "enable --share beside an entry holding the credentials reports it kept" "share: kept"
expect_not_out "…with no credentials notice" "credentials left out"

# Each refusal: exit 7, one stderr line opening with its word, nothing written or created.
as_put shref.json '{ "model": "opus" }'
sh_refuse() {
	r_label=$1
	r_word=$2
	run enable --settings "$WORK/shref.json" --key "$SH_KEY" --share --marketplaces "$3"
	expect_exit "--share with $r_label is refused with exit 7" 7
	case "$SS_ERR" in "$r_word: "*) r_st=0 ;; *) r_st=1 ;; esac
	record "…on a line that starts with '$r_word: ' ($r_label)" "$r_st" "stderr: $SS_ERR"
	check 1 "$(printf '%s\n' "$SS_ERR" | wc -l | tr -d ' ')" "…on one stderr line ($r_label)"
	check "" "$SS_OUT" "…with nothing on stdout ($r_label)"
	assert_untouched "…writing nothing, not the enabledPlugins key either ($r_label)" shref.json
	run enable --settings "$WORK/shref-absent/settings.json" --key "$SH_KEY" --share --marketplaces "$3"
	expect_exit "…and on an absent settings file ($r_label)" 7
	[ ! -e "$WORK/shref-absent" ]
	record "…which stays absent ($r_label)" $?
}
km_r="$WORK/km-refuse.json"
km_case() { printf '%s\n' "$3" >"$km_r"; sh_refuse "$1" "$2" "$km_r"; }
sh_refuse "an absent marketplaces file" unreadable "$WORK/km-absent.json"
mkdir -p "$WORK/km-dir.json"
sh_refuse "a marketplaces path that is a directory" unreadable "$WORK/km-dir.json"
if [ -n "$AS_NOT_ROOT" ]; then
	printf '{}\n' >"$WORK/km-unr.json"
	chmod 000 "$WORK/km-unr.json"
	sh_refuse "an unreadable marketplaces file" unreadable "$WORK/km-unr.json"
	chmod 600 "$WORK/km-unr.json"
fi
: >"$km_r"
sh_refuse "an empty marketplaces file" malformed "$km_r"
km_case "a marketplaces file that does not parse" malformed '{ "acme-marketplace": '
km_case "a marketplaces file of two values" malformed '{} {}'
km_case "a marketplaces file holding an array" malformed '[ { "acme-marketplace": {} } ]'
km_case "no entry for the marketplace" unlisted '{ "other": { "source": { "source": "github", "repo": "o/r" } } }'
km_case "a directory source" local '{ "acme-marketplace": { "source": { "source": "directory", "path": "/src/m" } } }'
check_contains "a local folder gives a teammate no address" "$SS_ERR" "…saying a local folder gives a teammate no address"
km_case "a file source" local '{ "acme-marketplace": { "source": { "source": "file", "path": "/src/m.json" } } }'
km_case "another source kind" unsupported '{ "acme-marketplace": { "source": { "source": "npm", "package": "p" } } }'
check_contains "npm" "$SS_ERR" "…naming the kind"
km_case "a source kind with a line break" unsupported '{ "acme-marketplace": { "source": { "source": "a\nSECRET" } } }'
km_case "an entry with no source" unsupported '{ "acme-marketplace": { "installLocation": "/x" } }'
km_case "an entry that is not an object" unsupported '{ "acme-marketplace": "github" }'
km_case "a github source with no repo" incomplete '{ "acme-marketplace": { "source": { "source": "github", "url": "https://x/y" } } }'
km_case "a github repo that is not a string" incomplete '{ "acme-marketplace": { "source": { "source": "github", "repo": 5 } } }'
km_case "an empty github repo" incomplete '{ "acme-marketplace": { "source": { "source": "github", "repo": "" } } }'
km_case "a git source with no url" incomplete '{ "acme-marketplace": { "source": { "source": "git", "repo": "o/r" } } }'
km_case "a git url that is null" incomplete '{ "acme-marketplace": { "source": { "source": "git", "url": null } } }'

case "$SS_ERR" in *SECRET*) r_st=1 ;; *) r_st=0 ;; esac
record "…and the refusal does not print the kind" "$r_st" "stderr: $SS_ERR"
km_case "a source kind with a tab" unsupported '{ "acme-marketplace": { "source": { "source": "a\tb" } } }'

# A --key holding a control character is a usage error, with or without --share, nothing written.
as_put shctl.json '{ "model": "opus" }'
for ck in "pdex@acme${NL}marketplace" "pd${NL}ex@acme-marketplace" "pdex@acme-marketplace${NL}" "pdex@acme${TAB}m"; do
	for sh_flag in "" "--share"; do
		run enable --settings "$WORK/shctl.json" --key "$ck" $sh_flag --marketplaces "$KM_GH"
		expect_exit "a --key with a control character is a usage error (${sh_flag:-no --share})" 1
		check 1 "$(printf '%s\n' "$SS_ERR" | wc -l | tr -d ' ')" "…on one stderr line"
		check "" "$SS_OUT" "…with nothing on stdout"
		assert_untouched "…writing nothing" shctl.json
	done
done

# An entry already in extraKnownMarketplaces is never changed.
as_put shpresent.json '{ "enabledPlugins": { "pdex@acme-marketplace": false }, "extraKnownMarketplaces": { "acme-marketplace": { "source": { "repo": "acme/plugins", "source": "github" }, "autoUpdate": true } } }'
run enable --settings "$WORK/shpresent.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
expect_exit "enable --share beside an equal entry exits 0" 0
expect_out "…reporting it present" "share: present"
expect_out "…and the key written" "written (updated)"
check "$(jq -c '.extraKnownMarketplaces' "$WORK/shpresent.json.pristine")" \
	"$(jq -c '.extraKnownMarketplaces' "$WORK/shpresent.json")" "…leaving the entry as it was"

as_put shdiff.json '{ "extraKnownMarketplaces": { "acme-marketplace": { "source": { "source": "github", "repo": "fork/plugins" } } } }'
run enable --settings "$WORK/shdiff.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
expect_exit "enable --share beside a differing entry exits 0" 0
expect_stdout_is "…reporting the entry kept and the key written" "key: $SH_KEY
share: kept (differs from the known source)
settings: $WORK/shdiff.json written (updated)"
check "$(jq -c '.extraKnownMarketplaces' "$WORK/shdiff.json.pristine")" \
	"$(jq -c '.extraKnownMarketplaces' "$WORK/shdiff.json")" "…leaving the differing entry as it was"
check true "$(jq -c --arg k "$SH_KEY" '.enabledPlugins[$k]' "$WORK/shdiff.json")" "…while the key is enabled"
cp "$WORK/shdiff.json" "$WORK/shdiff.json.pristine"
as_mtime_pin shdiff.json
run enable --settings "$WORK/shdiff.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
expect_exit "enable --share with the key enabled and a differing entry exits 0" 0
expect_out "…reporting the entry kept" "share: kept (differs from the known source)"
expect_out "…and nothing written" "unchanged (already enabled)"
assert_untouched "…leaving the bytes identical (differing entry)" shdiff.json
as_mtime_kept "…and the mtime unchanged (differing entry)" shdiff.json

for v in '[]' '"acme"'; do
	as_put shekm.json "{ \"extraKnownMarketplaces\": $v }"
	t=$(jq -r '.extraKnownMarketplaces | type' "$WORK/shekm.json")
	run enable --settings "$WORK/shekm.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
	expect_exit "enable --share on an extraKnownMarketplaces of type $t exits 6" 6
	check_contains ".extraKnownMarketplaces in $WORK/shekm.json is a $t" "$SS_ERR" "…naming the type ($t)"
	assert_untouched "…and writes nothing ($t)" shekm.json
done

# The rules enable had before --share are checked first.
printf '%s' "$BROKEN" >"$WORK/shbroken.json"
cp "$WORK/shbroken.json" "$WORK/shbroken.json.pristine"
run enable --settings "$WORK/shbroken.json" --key "$SH_KEY" --share --marketplaces "$WORK/km-absent.json"
expect_exit "enable --share on unparseable settings exits 2 before any share refusal" 2
assert_untouched "…and writes nothing (unparseable)" shbroken.json
as_put shepshape.json '{ "enabledPlugins": [] }'
run enable --settings "$WORK/shepshape.json" --key "$SH_KEY" --share --marketplaces "$WORK/km-absent.json"
expect_exit "enable --share on an enabledPlugins array exits 6 before any share refusal" 6
assert_untouched "…and writes nothing (enabledPlugins array)" shepshape.json
stage settings-fork-key.json shfork.json
run enable --settings "$WORK/shfork.json" --key pdex@pdex --share \
	--marketplaces "$WORK/km-absent.json"
expect_exit "enable --share with a second key exits 4, which wins over a share refusal" 4
check_absent "unreadable:" "$SS_ERR" "…and the share refusal is not reached"
assert_untouched "…and writes nothing (two keys)" shfork.json
run enable --settings "$WORK/shfork.json" --key pdex@pdex --share \
	--marketplaces "$WORK/km-absent.json" --replace pdex@typo
expect_exit "enable --share with a --replace naming no entry exits 1 before any share refusal" 1
assert_untouched "…and writes nothing (bad --replace)" shfork.json
stage settings-two-keys.json shtwo.json
run enable --settings "$WORK/shtwo.json" --key "$SH_KEY" --replace pdex@pdex \
	--share --marketplaces "$KM_GH"
expect_exit "enable --share with --replace exits 0" 0
expect_out "…naming what it removed" "removed: pdex@pdex"
expect_out "…and the share entry added" "share: added"
check '["pdex@acme-marketplace"]' \
	"$(jq -c '[.enabledPlugins | keys[] | select(startswith("pdex@"))]' "$WORK/shtwo.json")" \
	"…leaving one pdex@ key"
as_put shstr.json '{ "enabledPlugins": { "pdex@acme-marketplace": "true" }, "extraKnownMarketplaces": { "acme-marketplace": { "source": { "source": "github", "repo": "acme/plugins" } } } }'
run enable --settings "$WORK/shstr.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
expect_exit "enable --share on a string \"true\" with the entry present exits 0" 0
expect_out "…rewriting the value" "written (updated)"
expect_out "…with the entry present" "share: present"
check true "$(jq -c --arg k "$SH_KEY" '.enabledPlugins[$k]' "$WORK/shstr.json")" "…to boolean true"

# A marketplace name and a repo holding shell syntax travel as values.
SH_NASTY_MKT="my;fork \$(touch $WORK/pwned-mkt) 'q'"
SH_NASTY_REPO="o/r\"q \$HOME \`touch $WORK/pwned-repo\` \$(touch $WORK/pwned-repo)"
jq -n --arg m "$SH_NASTY_MKT" --arg r "$SH_NASTY_REPO" '{ ($m): { source: { source: "github", repo: $r } } }' \
	>"$WORK/km-nasty.json"
run enable --settings "$WORK/shnasty.json" --key "pdex@$SH_NASTY_MKT" --share \
	--marketplaces "$WORK/km-nasty.json"
expect_exit "enable --share with a repo holding a quote, a dollar sign and a backtick exits 0" 0
check "$SH_NASTY_REPO" "$(jq -r --arg m "$SH_NASTY_MKT" '.extraKnownMarketplaces[$m].source.repo' "$WORK/shnasty.json" 2>&1)" \
	"…writing the repo unchanged under the marketplace name"
[ ! -e "$WORK/pwned-mkt" ] && [ ! -e "$WORK/pwned-repo" ]
record "…with no side effect" $?

# An entry that exists and is not an object is kept; a null extraKnownMarketplaces is absent.
for v in '"acme"' '7' '[1]'; do
	as_put shnon.json "{ \"extraKnownMarketplaces\": { \"acme-marketplace\": $v } }"
	run enable --settings "$WORK/shnon.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
	expect_exit "enable --share beside an entry $v exits 0" 0
	expect_out "…reporting the entry kept" "share: kept (differs from the known source)"
	check "{\"acme-marketplace\":$v}" "$(jq -c '.extraKnownMarketplaces' "$WORK/shnon.json")" "…leaving the entry as it was ($v)"
done
as_put shnull.json '{ "extraKnownMarketplaces": null, "model": "opus" }'
run enable --settings "$WORK/shnull.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
expect_exit "enable --share on a null extraKnownMarketplaces exits 0" 0
expect_out "…reporting the entry added" "share: added"
check '{"source":{"source":"github","repo":"acme/plugins"}}' \
	"$(jq -c '.extraKnownMarketplaces["acme-marketplace"]' "$WORK/shnull.json")" "…writing the known source"
check "extraKnownMarketplaces" "$(jq -r 'keys_unsorted[0]' "$WORK/shnull.json")" "…with the key in its place"

# Without --share: no change, and the marketplaces file is never consulted.
# run_env <NAME=value>… -- <args…>: like run, with the two lookup variables unset and these set.
run_env() {
	(
		unset CLAUDE_CODE_PLUGIN_CACHE_DIR CLAUDE_CONFIG_DIR
		while [ "$1" != "--" ]; do export "$1"; shift; done
		shift
		sh "$SCRIPT" "$@" >"$WORK/.stdout" 2>"$WORK/.stderr"
	)
	SS_STATUS=$?
	SS_OUT=$(cat "$WORK/.stdout")
	SS_ERR=$(cat "$WORK/.stderr")
	SS_ALL="$SS_OUT
$SS_ERR"
}
mkdir -p "$WORK/km7"
printf '%s\n' '{ "acme-marketplace": { "source": { "source": "directory", "path": "/src/m" } } }' \
	>"$WORK/km7/known_marketplaces.json"
as_put shplain.json '{ "model": "opus" }'
run_env "CLAUDE_CODE_PLUGIN_CACHE_DIR=$WORK/km7" -- enable --settings "$WORK/shplain.json" --key "$SH_KEY" --share
expect_exit "the marketplaces file in the cache folder makes --share refuse" 7
assert_untouched "…writing nothing" shplain.json
run_env "CLAUDE_CODE_PLUGIN_CACHE_DIR=$WORK/km7" -- enable --settings "$WORK/shplain.json" --key "$SH_KEY"
expect_exit "the same enable without --share exits 0" 0
expect_stdout_is "…reporting exactly what enable reported before --share existed" "key: $SH_KEY
settings: $WORK/shplain.json written (updated)"
check "" "$SS_ERR" "…with nothing on stderr"
check '{"model":"opus","enabledPlugins":{"pdex@acme-marketplace":true}}' \
	"$(jq -c . "$WORK/shplain.json")" "…and no extraKnownMarketplaces key"

# The read itself: a jq on PATH logs its arguments, then runs the real one. Without --share no jq
# call names the marketplaces file; with --share one does, so the log can see a read.
mkdir -p "$WORK/jqspy"
REAL_JQ=$(command -v jq)
printf '%s\n' '#!/bin/sh' 'printf "%s\n" "$*" >>"$JQ_SPY_LOG"' "exec \"$REAL_JQ\" \"\$@\"" >"$WORK/jqspy/jq"
chmod +x "$WORK/jqspy/jq"
JQ_SPY_LOG="$WORK/jqspy.log"
export JQ_SPY_LOG
: >"$JQ_SPY_LOG"
as_put shspy.json '{ "model": "opus" }'
run_env "CLAUDE_CODE_PLUGIN_CACHE_DIR=$WORK/km7" "PATH=$WORK/jqspy:$PATH" -- enable --settings "$WORK/shspy.json" --key "$SH_KEY"
expect_exit "enable without --share, with a spy jq first on PATH, exits 0" 0
[ -s "$JQ_SPY_LOG" ]
record "…and the spy saw the script's jq calls" $?
check_absent "known_marketplaces.json" "$(cat "$JQ_SPY_LOG")" "…none of them naming the marketplaces file"
as_put shspy.json '{ "model": "opus" }'
run_env "CLAUDE_CODE_PLUGIN_CACHE_DIR=$WORK/km7" "PATH=$WORK/jqspy:$PATH" -- enable --settings "$WORK/shspy.json" --key "$SH_KEY" --share
expect_exit "enable --share through the spy exits 7 on the directory source" 7
check_contains "known_marketplaces.json" "$(cat "$JQ_SPY_LOG")" "…and the spy log does name the file"

for sub in inspect prune-hooks allow-store resolve-marketplace; do
	run "$sub" --settings "$WORK/shref.json" --plugin-root "$CHECKOUT_ROOT" --store-root "$AS_ROOT" --share
	expect_exit "$sub with --share is refused with exit 1" 1
	check_contains "--share applies to enable only" "$SS_ERR" "…naming it ($sub)"
done
for sub in enable prune-hooks allow-store resolve-marketplace; do
	run "$sub" --settings "$WORK/shref.json" --key "$SH_KEY" --plugin-root "$CHECKOUT_ROOT" \
		--store-root "$AS_ROOT" --marketplaces "$KM_GH"
	expect_exit "$sub with --marketplaces and no --share is refused with exit 1" 1
	check_contains "--marketplaces applies to enable --share and inspect only" "$SS_ERR" "…naming it ($sub)"
done
assert_untouched "…and none of those wrote the settings file" shref.json

# The default marketplaces file: the cache folder, then CLAUDE_CONFIG_DIR, then HOME.
for d in cache config/plugins home/.claude/plugins; do
	mkdir -p "$WORK/dp/$d"
	jq -n --arg r "from/${d%%/*}" '{ "acme-marketplace": { source: { source: "github", repo: $r } } }' \
		>"$WORK/dp/$d/known_marketplaces.json"
done
DP_CACHE="CLAUDE_CODE_PLUGIN_CACHE_DIR=$WORK/dp/cache"
DP_CONFIG="CLAUDE_CONFIG_DIR=$WORK/dp/config"
DP_HOME="HOME=$WORK/dp/home"
dp_case() {
	dp_label=$1
	dp_want=$2
	shift 2
	rm -f "$WORK/shdp.json"
	run_env "$@" -- enable --settings "$WORK/shdp.json" --key "$SH_KEY" --share
	expect_exit "enable --share with $dp_label exits 0" 0
	check "$dp_want" "$(jq -r '.extraKnownMarketplaces["acme-marketplace"].source.repo' "$WORK/shdp.json" 2>&1)" \
		"…reading the marketplaces file of $dp_label"
}
dp_case "all three set" from/cache "$DP_CACHE" "$DP_CONFIG" "$DP_HOME"
dp_case "an empty CLAUDE_CODE_PLUGIN_CACHE_DIR" from/config "CLAUDE_CODE_PLUGIN_CACHE_DIR=" "$DP_CONFIG" "$DP_HOME"
dp_case "only HOME" from/home "$DP_HOME"
dp_case "an empty CLAUDE_CONFIG_DIR" from/home "CLAUDE_CONFIG_DIR=" "$DP_HOME"

# --- inspect: marketplace_source ---

stage settings-fork-key.json inspkm.json
km_kind() {
	run inspect --settings "$WORK/inspkm.json" --plugin-root "$CACHE_ROOT" --marketplaces "$2"
	expect_exit "inspect with $1 exits 0" 0
	expect_out "…reporting marketplace_source: $3 ($1)" "
marketplace_source: $3
"
}
km_kind "a github entry" "$KM_GH" github
assert_untouched "…and inspect wrote neither the marketplaces file" km-github.json
assert_untouched "…nor the settings" inspkm.json
printf '%s\n' '{ "acme-marketplace": { "source": { "source": "directory", "path": "/src/m" } } }' >"$km_r"
km_kind "a directory entry" "$km_r" directory
printf '%s\n' '{ "acme-marketplace": { "source": { "source": "npm" } } }' >"$km_r"
km_kind "another kind" "$km_r" npm
km_kind "an absent marketplaces file" "$WORK/km-absent.json" unknown
printf '%s\n' 'not json' >"$km_r"
km_kind "a marketplaces file that does not parse" "$km_r" unknown
printf '%s\n' '{ "other": { "source": { "source": "github", "repo": "o/r" } } }' >"$km_r"
km_kind "no entry for the marketplace" "$km_r" unknown
printf '%s\n' '{ "acme-marketplace": { "source": { "source": 5 } } }' >"$km_r"
km_kind "a kind that is not a string" "$km_r" unknown
printf '%s\n' '{ "acme-marketplace": { "source": { "source": "a\nb" } } }' >"$km_r"
km_kind "a kind with a line break" "$km_r" unknown
check 1 "$(printf '%s\n' "$SS_OUT" | grep -c '^marketplace_source:')" "…on one marketplace_source line"
assert_untouched "…and inspect wrote the settings file in none of these" inspkm.json
run_env "$DP_CACHE" -- inspect --settings "$WORK/inspkm.json" --plugin-root "$CACHE_ROOT"
expect_out "inspect reads the default marketplaces file" "marketplace_source: github"
run inspect --settings "$WORK/inspkm.json" --plugin-root "$WORK/lonely" --marketplaces "$KM_GH"
expect_out "inspect with an unresolved name reports marketplace_source: unknown" "marketplace_source: unknown"
run inspect --settings "$WORK/inspkm.json" --marketplaces "$KM_GH"
expect_exit "inspect with --marketplaces and no --plugin-root exits 0" 0
expect_not_out "…and prints no marketplace_source line" "marketplace_source:"
run inspect --settings "$WORK/km-absent-settings.json" --plugin-root "$CACHE_ROOT" --marketplaces "$WORK/km-absent.json"
expect_exit "inspect on absent settings and an absent marketplaces file keeps exit 5" 5
[ ! -e "$WORK/km-absent.json" ] && [ ! -e "$WORK/km-absent-settings.json" ]
record "…and creates neither" $?

# --- inspect: download_reference ---

# dr_line — the stdout line right after marketplace_source:, empty when there is none.
dr_line() { printf '%s\n' "$SS_OUT" | awk 'p { print; exit } /^marketplace_source:/ { p = 1 }'; }
# dr_case <label> <settings> <marketplaces> <want> <exit> [plugin-root]
dr_case() {
	run inspect --settings "$2" --plugin-root "${6:-$CACHE_ROOT}" --marketplaces "$3"
	expect_exit "inspect exits $5 ($1)" "$5"
	check "download_reference: $4" "$(dr_line)" "…printing download_reference: $4 after marketplace_source ($1)"
	check 1 "$(printf '%s\n' "$SS_OUT" | grep -c '^download_reference:')" "…on one download_reference line ($1)"
	dr_err=$SS_ERR
	run inspect --settings "$2"
	check "$SS_ERR" "$dr_err" "…adding nothing to what inspect prints on stderr without --plugin-root ($1)"
}
dr_km() { printf '%s\n' "$1" >"$WORK/drkm.json"; }

# absent: no entry for the name, whatever else the settings file holds.
as_put drplain.json '{ "model": "opus" }'
dr_case "no extraKnownMarketplaces key" "$WORK/drplain.json" "$KM_GH" absent 0
dr_case "an absent settings file" "$WORK/dr-no-settings.json" "$KM_GH" absent 5
[ ! -e "$WORK/dr-no-settings.json" ]
record "…which inspect does not create" $?
as_put drother.json '{ "extraKnownMarketplaces": { "other-mkt": { "source": { "source": "github", "repo": "x/other" } } } }'
dr_case "an entry for another name only" "$WORK/drother.json" "$KM_GH" absent 0
as_put drnull.json '{ "extraKnownMarketplaces": null }'
dr_case "a null extraKnownMarketplaces" "$WORK/drnull.json" "$KM_GH" absent 0
printf 'null\n' >"$WORK/drnullfile.json"
dr_case "a settings file holding null" "$WORK/drnullfile.json" "$KM_GH" absent 0
run enable --settings "$WORK/drnullfile.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
expect_out "…and enable --share on it reports share: added" "share: added"
as_put drtwokeys.json '{ "enabledPlugins": { "pdex@acme-marketplace": true, "pdex@other-mkt": true } }'
dr_case "two pdex@ keys, a github source, no entry" "$WORK/drtwokeys.json" "$KM_GH" absent 0
dr_case "an enabledPlugins array" "$WORK/shepshape.json" "$KM_GH" absent 6

# present and differs, for github and git, with and without ref. Each known source is paired with
# the entry that equals it and an entry that differs from it in the ref alone.
for spec in \
	'github|"repo":"acme/plugins"|"repo":"acme/plugins","ref":"main"' \
	'github|"repo":"acme/plugins","ref":"main"|"repo":"acme/plugins","ref":"dev"' \
	'git|"url":"https://git.example/p.git"|"url":"https://git.example/p.git","ref":"v1"' \
	'git|"url":"https://git.example/p.git","ref":"v1"|"url":"https://git.example/p.git"'
do
	dk=${spec%%|*}; rest=${spec#*|}; dsame=${rest%%|*}; ddiff=${rest#*|}
	dr_km "{ \"acme-marketplace\": { \"source\": { \"source\": \"$dk\", $dsame, \"path\": \"sub\" }, \"installLocation\": \"/x\" } }"
	as_put drsame.json "{ \"extraKnownMarketplaces\": { \"acme-marketplace\": { \"source\": { $dsame, \"source\": \"$dk\" }, \"autoUpdate\": true } } }"
	dr_case "$dk {$dsame} beside an equal entry" "$WORK/drsame.json" "$WORK/drkm.json" present 0
	as_put drdiff.json "{ \"extraKnownMarketplaces\": { \"acme-marketplace\": { \"source\": { \"source\": \"$dk\", $ddiff } } } }"
	dr_case "$dk {$dsame} beside {$ddiff}" "$WORK/drdiff.json" "$WORK/drkm.json" differs 0
done
as_put drfork.json '{ "extraKnownMarketplaces": { "acme-marketplace": { "source": { "source": "github", "repo": "fork/plugins" } } } }'
dr_case "a differing repo" "$WORK/drfork.json" "$KM_GH" differs 0
as_put drstr.json '{ "extraKnownMarketplaces": { "acme-marketplace": "acme" } }'
dr_case "an entry that is not an object" "$WORK/drstr.json" "$KM_GH" differs 0
for v in '[]' '"acme"'; do
	as_put drekm.json "{ \"extraKnownMarketplaces\": $v }"
	dr_case "an extraKnownMarketplaces $v" "$WORK/drekm.json" "$KM_GH" differs 0
	dr_case "an extraKnownMarketplaces $v, the marketplaces file absent" "$WORK/drekm.json" "$WORK/km-absent.json" differs 0
done

# none: every refusal of --share (exit 7), an unresolved name, a settings file not one object.
dr_case "an unresolved name" "$WORK/drplain.json" "$KM_GH" none 0 "$WORK/lonely"
dr_case "an unresolved name, extraKnownMarketplaces an array" "$WORK/drekm.json" "$KM_GH" none 0 "$WORK/lonely"
dr_case "an absent marketplaces file" "$WORK/drplain.json" "$WORK/km-absent.json" none 0
dr_case "an absent marketplaces file and no settings file" "$WORK/dr-no-settings.json" "$WORK/km-absent.json" none 5
dr_case "a marketplaces path that is a directory" "$WORK/drplain.json" "$WORK/km-dir.json" none 0
if [ -n "$AS_NOT_ROOT" ]; then
	cp "$KM_GH" "$WORK/drkm-unr.json"
	chmod 000 "$WORK/drkm-unr.json"
	dr_case "an unreadable marketplaces file" "$WORK/drplain.json" "$WORK/drkm-unr.json" none 0
	chmod 600 "$WORK/drkm-unr.json"
fi
for spec in \
	'a marketplaces file that does not parse|{ "acme-marketplace": ' \
	'a marketplaces file of two values|{} {}' \
	'a marketplaces file holding an array|[ { "acme-marketplace": {} } ]' \
	'no entry for the name|{ "other": { "source": { "source": "github", "repo": "o/r" } } }' \
	'a directory source|{ "acme-marketplace": { "source": { "source": "directory", "path": "/src/m" } } }' \
	'a file source|{ "acme-marketplace": { "source": { "source": "file", "path": "/src/m.json" } } }' \
	'another source kind|{ "acme-marketplace": { "source": { "source": "npm", "package": "p" } } }' \
	'a source kind with a line break|{ "acme-marketplace": { "source": { "source": "github\nx", "repo": "o/r" } } }' \
	'a github source with no repo|{ "acme-marketplace": { "source": { "source": "github" } } }' \
	'an empty github repo|{ "acme-marketplace": { "source": { "source": "github", "repo": "" } } }' \
	'a github repo that is not a string|{ "acme-marketplace": { "source": { "source": "github", "repo": 5 } } }' \
	'a git source with no url|{ "acme-marketplace": { "source": { "source": "git", "repo": "o/r" } } }' \
	'an empty git url|{ "acme-marketplace": { "source": { "source": "git", "url": "" } } }'
do
	dr_km "${spec#*|}"
	dr_case "${spec%%|*}" "$WORK/drplain.json" "$WORK/drkm.json" none 0
done
: >"$WORK/drkm.json"
dr_case "an empty marketplaces file" "$WORK/drplain.json" "$WORK/drkm.json" none 0
dr_km '{ "acme-marketplace": { "source": { "source": "directory", "path": "/src/m" } } }'
dr_case "a directory source beside an entry" "$WORK/drsame.json" "$WORK/drkm.json" none 0
: >"$WORK/drempty.json"
dr_case "an empty settings file" "$WORK/drempty.json" "$KM_GH" none 6
printf '{} {}\n' >"$WORK/drtwo.json"
dr_case "a settings file of two values" "$WORK/drtwo.json" "$KM_GH" none 6
printf '[]\n' >"$WORK/drarr.json"
dr_case "a settings file holding an array" "$WORK/drarr.json" "$KM_GH" none 6
run inspect --settings "$WORK/shbroken.json" --plugin-root "$CACHE_ROOT" --marketplaces "$KM_GH"
expect_exit "inspect on unparseable settings keeps exit 2" 2
expect_not_out "…printing neither marketplace_source nor download_reference" "_source:"
check_absent "download_reference" "$SS_OUT" "…and no download_reference line"

# The line follows --marketplaces, else the default file; without --plugin-root it is not printed.
run_env "$DP_CACHE" -- inspect --settings "$WORK/drplain.json" --plugin-root "$CACHE_ROOT"
check "download_reference: absent" "$(dr_line)" "inspect reads the default marketplaces file for download_reference"
run_env "$DP_CACHE" -- inspect --settings "$WORK/drplain.json" --plugin-root "$CACHE_ROOT" --marketplaces "$WORK/drkm.json"
check "download_reference: none" "$(dr_line)" "…and --marketplaces overrides it"
run inspect --settings "$WORK/drplain.json" --marketplaces "$KM_GH"
expect_exit "inspect with --marketplaces and no --plugin-root exits 0" 0
check_absent "download_reference" "$SS_OUT" "…and prints no download_reference line"

# inspect writes nothing, bytes or mtime, to either file.
cp "$KM_GH" "$WORK/drkmw.json"
cp "$KM_GH" "$WORK/drkmw.json.pristine"
for f in drplain.json drsame.json drekm.json drkmw.json; do as_mtime_pin "$f"; done
for f in drplain.json drsame.json drekm.json; do
	run inspect --settings "$WORK/$f" --plugin-root "$CACHE_ROOT" --marketplaces "$WORK/drkmw.json"
	assert_untouched "inspect leaves the settings bytes as they were ($f)" "$f"
	as_mtime_kept "…and its mtime ($f)" "$f"
done
assert_untouched "…and the marketplaces file's bytes" drkmw.json
as_mtime_kept "…and its mtime" drkmw.json

# What inspect calls absent, enable --share adds; inspect then calls it present.
run inspect --settings "$WORK/drplain.json" --plugin-root "$CACHE_ROOT" --marketplaces "$KM_GH"
check "download_reference: absent" "$(dr_line)" "before enable --share, inspect reports absent"
run enable --settings "$WORK/drplain.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
expect_out "…enable --share adds the entry" "share: added"
run inspect --settings "$WORK/drplain.json" --plugin-root "$CACHE_ROOT" --marketplaces "$KM_GH"
check "download_reference: present" "$(dr_line)" "…and inspect then reports present"
run enable --settings "$WORK/drfork.json" --key "$SH_KEY" --share --marketplaces "$KM_GH"
expect_out "on a state inspect calls differs, enable --share keeps the entry" "share: kept"

# A name and a repo holding shell syntax travel as values.
DR_NASTY_MKT="my;fork \$(touch pwned-dr) 'q'"
mkdir -p "$WORK/drn/plugins/cache/$DR_NASTY_MKT/pdex"
jq -n --arg m "$DR_NASTY_MKT" --arg r "$SH_NASTY_REPO" '{ ($m): { source: { source: "github", repo: $r } } }' >"$WORK/drn-km.json"
jq -n --arg m "$DR_NASTY_MKT" --arg r "$SH_NASTY_REPO" '{ extraKnownMarketplaces: { ($m): { source: { source: "github", repo: $r } } } }' >"$WORK/drn.json"
(cd "$WORK" && sh "$SCRIPT" inspect --settings "$WORK/drn.json" --plugin-root "$WORK/drn/plugins/cache/$DR_NASTY_MKT/pdex" \
	--marketplaces "$WORK/drn-km.json" >"$WORK/.stdout" 2>&1)
check_contains "download_reference: present" "$(cat "$WORK/.stdout")" "a name and a repo holding shell syntax compare as values"
[ ! -e "$WORK/pwned-dr" ] && [ ! -e "$WORK/pwned-repo" ]
record "…with no side effect" $?

# One rule for what --share writes: the comparison exists once in the script.
check 1 "$(grep -c 'then "present"' "$SCRIPT")" "the script holds one copy of the share comparison"

# --- --help states the share contract ---

run --help
expect_out "--help gives the --share usage" "[--share [--marketplaces <file>]]"
expect_out "--help documents --share" "  --share  "
expect_out "--help documents --marketplaces" "  --marketplaces <file>"
expect_out "--help names the cache-folder default" "CLAUDE_CODE_PLUGIN_CACHE_DIR}/known_marketplaces.json"
expect_out "--help names the config-folder default" 'CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/known_marketplaces.json'
expect_out "--help documents exit code 7" "
  7  "
for w in "share: added" "share: present" "share: kept (differs from the known source)" "marketplace_source: <kind>"; do
	expect_out "--help states the report line '$w'" "$w"
done
expect_out "--help states the download_reference line" "'download_reference: <state>'"
for w in "absent    the entry is missing and the address can be shared" "present   the entry's source equals" \
	"differs   the entry's source differs" "none      every other case"; do
	expect_out "--help tables the download_reference value '${w%% *}'" "
                          $w"
done
for w in unreadable malformed unlisted local unsupported incomplete; do
	check_contains "
       $w " "$(help_exit_lines 7)" "--help tables the reason word '$w' under exit 7"
done
check_contains "a local folder gives a" "$(help_exit_lines 7)" "--help says why a local source is refused"
check_contains "extraKnownMarketplaces present and not an object" "$(help_exit_lines 6)" \
	"--help names extraKnownMarketplaces under exit 6"

# --- enable and prune-hooks write as allow-store does: links kept, mode kept, a directory refused ---

SW_KEY=pdex@acme-marketplace
SW_OWNED='{ "model": "opus", "hooks": { "PostToolUse": [ { "matcher": "Edit", "hooks": [ { "type": "command", "command": "${CLAUDE_PLUGIN_ROOT}/hooks/scripts/x.sh" } ] } ] } }'
# sw_run <enable|prune-hooks> <path> — the subcommand on <path>, with the key enable needs.
sw_run() {
	if [ "$1" = enable ]; then
		run enable --settings "$2" --key "$SW_KEY"
	else
		run prune-hooks --settings "$2"
	fi
}
# sw_written <enable|prune-hooks> <file> — 0 when <file> holds what the subcommand writes.
sw_written() {
	if [ "$1" = enable ]; then
		jq -e --arg k "$SW_KEY" '.enabledPlugins[$k] == true and .model == "opus"' "$2" >/dev/null 2>&1
	else
		jq -e '. == {"model": "opus"}' "$2" >/dev/null 2>&1
	fi
}

for sub in enable prune-hooks; do
	d="$WORK/sw/$sub"
	mkdir -p "$d/dot" "$d/home" "$d/c1" "$d/c2" "$d/m"

	# An absolute link: the target is rewritten, the link stays, no temp file is left.
	as_put "sw/$sub/dot/settings.json" "$SW_OWNED"
	chmod 600 "$WORK/sw/$sub/dot/settings.json"
	ln -s "$d/dot/settings.json" "$d/home/settings.json"
	sw_run "$sub" "$d/home/settings.json"
	expect_exit "$sub through a link exits 0" 0
	[ -L "$d/home/settings.json" ]
	record "…the link is still a link ($sub)" $?
	check "$d/dot/settings.json" "$(readlink "$d/home/settings.json")" "…pointing where it did ($sub)"
	sw_written "$sub" "$d/dot/settings.json"
	record "…and the target holds the write ($sub)" $?
	check "-rw-------" "$(as_mode "$d/dot/settings.json")" "…keeping the target's mode 600 ($sub)"
	check "settings.json settings.json.pristine " "$(as_entries "$d/dot")" \
		"…with no temporary file beside the target ($sub)"
	check "settings.json " "$(as_entries "$d/home")" "…nor beside the link ($sub)"

	# A chain of relative links: each hop is read against its own link's directory.
	as_put "sw/$sub/c2/real.json" "$SW_OWNED"
	as_put "sw/$sub/c1/real.json" '{ "decoy": true }'
	ln -s ../c2/hop "$d/c1/settings.json"
	ln -s real.json "$d/c2/hop"
	sw_run "$sub" "$d/c1/settings.json"
	expect_exit "$sub through a chain of relative links exits 0" 0
	sw_written "$sub" "$d/c2/real.json"
	record "…writing the final target ($sub)" $?
	assert_untouched "…not a same-named file beside the first link ($sub)" "sw/$sub/c1/real.json"
	[ -L "$d/c1/settings.json" ] && [ -L "$d/c2/hop" ]
	record "…and both links stay links ($sub)" $?

	# A regular file keeps its permission bits.
	for m in 600 640; do
		as_put "sw/$sub/m/s$m.json" "$SW_OWNED"
		chmod "$m" "$d/m/s$m.json"
		want=$(as_mode "$d/m/s$m.json")
		sw_run "$sub" "$d/m/s$m.json"
		expect_exit "$sub on a mode $m file exits 0" 0
		sw_written "$sub" "$d/m/s$m.json"
		record "…writing it (mode $m, $sub)" $?
		check "$want" "$(as_mode "$d/m/s$m.json")" "…and the file keeps mode $m ($sub)"
	done

	# A directory, directly or through a link: exit 1, nothing written into it or beside it.
	mkdir -p "$d/dir/settings.json" "$d/dirlink"
	ln -s "$d/dir/settings.json" "$d/dirlink/settings.json"
	for p in "$d/dir/settings.json" "$d/dirlink/settings.json"; do
		sw_run "$sub" "$p"
		expect_exit "$sub on a directory is refused with exit 1 [$p]" 1
		check_contains "not a regular file" "$SS_ERR" "…naming the cause [$p]"
		check_contains "$p" "$SS_ERR" "…and the path [$p]"
		as_one_line "…on one stderr line [$p]"
		check "" "$SS_OUT" "…reporting nothing on stdout [$p]"
		check "" "$(as_entries "$d/dir/settings.json")" "…writing nothing into it [$p]"
		check "settings.json " "$(as_entries "$d/dir")" "…nor beside it [$p]"
	done
done

# inspect, report-only, reads a directory as an absent file: update Step 2 and personal-setup act
# on its report and its exit 5, and have no rule for an exit 1.
for p in "$WORK/sw/enable/dir/settings.json" "$WORK/sw/enable/dirlink/settings.json"; do
	run inspect --settings "$p"
	expect_exit "inspect on a directory exits 5, as for an absent file [$p]" 5
	expect_stdout_is "…printing the absent-file report [$p]" "settings: $p
settings_present: no
enabled_prefix: pdex@
enabled_keys: 0
resolved_marketplace: (not requested — no --plugin-root)
dead_key: unknown (0 prefix-matched key(s), needs exactly one)
plugin_hook_entries: 0
plugin_hook_suspects: 0"
	check "" "$SS_ERR" "…and nothing on stderr [$p]"
	check "" "$(as_entries "$WORK/sw/enable/dir/settings.json")" "…writing nothing into it [$p]"
done
run enable --settings "$WORK/sw/enable/dir/settings.json" --key "$SW_KEY" --share \
	--marketplaces "$WORK/sw/no-marketplaces.json"
expect_exit "enable --share on a directory is refused with exit 1 before the marketplace is read" 1
check_contains "not a regular file" "$SS_ERR" "…naming the directory, not the marketplace (enable --share)"
run --help
check_contains "for enable, prune-hooks and allow-store: --settings, followed through its symbolic links, ends at" \
	"$(help_exit_lines 1 | LC_ALL=C tr -s ' \n' '  ')" "--help limits the non-regular refusal under exit 1 to the writing subcommands"
check_contains "a directory" "$(help_exit_lines 5)" "--help says inspect reads a directory as absent under exit 5"

# enable on a link to an absent file: the target is created beside it and the link kept; a target
# in an absent directory is refused and no directory is made.
mkdir -p "$WORK/sw/new/a" "$WORK/sw/new/b"
ln -s "$WORK/sw/new/b/new.json" "$WORK/sw/new/a/settings.json"
run enable --settings "$WORK/sw/new/a/settings.json" --key "$SW_KEY"
expect_exit "enable on a link to an absent file exits 0" 0
expect_out "…reporting it created" "written (created)"
check "{\"enabledPlugins\":{\"$SW_KEY\":true}}" "$(jq -c . "$WORK/sw/new/b/new.json" 2>&1)" \
	"…creating the target"
[ -L "$WORK/sw/new/a/settings.json" ]
record "…and the link stays a link (absent target)" $?
ln -s "$WORK/sw/new/c/sub/new.json" "$WORK/sw/new/a/dangling.json"
run enable --settings "$WORK/sw/new/a/dangling.json" --key "$SW_KEY"
expect_exit "enable on a link into an absent directory is refused with exit 1" 1
as_one_line "…on one stderr line (absent target directory, enable)"
[ ! -e "$WORK/sw/new/c" ]
record "…and creates no directory (enable)" $?
run prune-hooks --settings "$WORK/sw/new/a/dangling.json"
expect_exit "prune-hooks on a link to an absent file exits 0" 0
expect_out "…reporting it absent" "unchanged (absent)"

# A file that cannot be written: exit 1, the file and its mode as they were.
if [ -n "$AS_NOT_ROOT" ]; then
	for sub in enable prune-hooks; do
		as_put "sw/$sub/ro.json" "$SW_OWNED"
		chmod 444 "$WORK/sw/$sub/ro.json"
		sw_run "$sub" "$WORK/sw/$sub/ro.json"
		expect_exit "$sub on an unwritable file is refused with exit 1" 1
		check_contains "not writable" "$SS_ERR" "…naming the cause ($sub)"
		as_one_line "…on one stderr line (unwritable, $sub)"
		assert_untouched "…writing nothing (unwritable, $sub)" "sw/$sub/ro.json"
		check "-r--r--r--" "$(as_mode "$WORK/sw/$sub/ro.json")" "…leaving mode 444 ($sub)"
		chmod 644 "$WORK/sw/$sub/ro.json"
	done
fi

# A read-only folder is refused naming the settings file, since the temp file is no path the owner knows.
if [ -n "$AS_NOT_ROOT" ]; then
	for sub in enable prune-hooks; do
		mkdir -p "$WORK/sw/$sub/rodir" "$WORK/sw/$sub/roempty"
		as_put "sw/$sub/rodir/settings.json" "$SW_OWNED"
		chmod 555 "$WORK/sw/$sub/rodir" "$WORK/sw/$sub/roempty"
		ro_paths="$WORK/sw/$sub/rodir/settings.json"
		[ "$sub" = enable ] && ro_paths="$ro_paths $WORK/sw/$sub/roempty/settings.json"
		for p in $ro_paths; do
			sw_run "$sub" "$p"
			expect_exit "$sub in a read-only folder is refused with exit 1 [$p]" 1
			check_contains "$p" "$SS_ERR" "…naming the settings file ($sub) [$p]"
			check_absent ".settings-surgery." "$SS_ERR" "…and not the temp file ($sub) [$p]"
			as_one_line "…on one stderr line (read-only folder, $sub) [$p]"
		done
		chmod 755 "$WORK/sw/$sub/rodir" "$WORK/sw/$sub/roempty"
		assert_untouched "…writing nothing (read-only folder, $sub)" "sw/$sub/rodir/settings.json"
		check "settings.json settings.json.pristine " "$(as_entries "$WORK/sw/$sub/rodir")" \
			"…and creating nothing (read-only folder, $sub)"
		check "" "$(as_entries "$WORK/sw/$sub/roempty")" "…nor in the empty folder ($sub)"
	done
fi

# One write helper: the script moves a replacement onto a settings file in one place.
check 1 "$(grep -c 'mv "' "$SCRIPT")" "the script holds one write-then-move"
check 1 "$(grep -c '\.settings-surgery\.\$\$' "$SCRIPT")" "the script names its temp file in one place"

# A link planted at the temp file's name is never written through; exec keeps the pid it names.
mkdir -p "$WORK/sw/plant/proj/.claude" "$WORK/sw/plant/outside"
printf 'ORIGINAL\n' >"$WORK/sw/plant/outside/victim.txt"
as_put sw/plant/proj/.claude/settings.json '{ "model": "opus" }'
(cd "$WORK/sw/plant/proj" &&
	sh -c 'ln -s ../../outside/victim.txt ".claude/.settings-surgery.$$.json"; exec sh "$0" enable --settings .claude/settings.json --key "$1"' \
		"$SCRIPT" "$SW_KEY" >/dev/null 2>&1)
plant_status=$?
check 1 "$plant_status" "enable with a link planted at its temp name is refused with exit 1"
check "ORIGINAL" "$(cat "$WORK/sw/plant/outside/victim.txt")" "…leaving the link's target unchanged"
[ ! -L "$WORK/sw/plant/proj/.claude/settings.json" ]
record "…and settings.json is not replaced by the link" $?
assert_untouched "…nor written" sw/plant/proj/.claude/settings.json

# noclobber opens a link to a device or a FIFO: anything at the temp name is refused.
# The FIFO is held open read-write so a write into it cannot block.
mkfifo "$WORK/sw/plant/outside/fifo"
exec 3<>"$WORK/sw/plant/outside/fifo"
for spec in 'devnull|/dev/null|present' 'devnull-absent|/dev/null|absent' 'fifo|../../outside/fifo|present'; do
	name=${spec%%|*}
	rest=${spec#*|}
	link=${rest%|*}
	mkdir -p "$WORK/sw/plant/$name/.claude"
	[ "${rest#*|}" = absent ] || as_put "sw/plant/$name/.claude/settings.json" '{ "model": "opus" }'
	(cd "$WORK/sw/plant/$name" &&
		sh -c 'ln -s "$2" ".claude/.settings-surgery.$$.json"; exec sh "$0" enable --settings .claude/settings.json --key "$1"' \
			"$SCRIPT" "$SW_KEY" "$link" >/dev/null 2>&1)
	check 1 "$?" "enable with a link to $link planted at its temp name is refused with exit 1 ($name)"
	[ ! -L "$WORK/sw/plant/$name/.claude/settings.json" ]
	record "…and settings.json is not replaced by the link ($name)" $?
	if [ "${rest#*|}" = absent ]; then
		[ ! -e "$WORK/sw/plant/$name/.claude/settings.json" ]
		record "…nor created ($name)" $?
	elif [ ! -L "$WORK/sw/plant/$name/.claude/settings.json" ]; then
		# Read only when not a link: reading through a link to the FIFO would block.
		assert_untouched "…nor written ($name)" "sw/plant/$name/.claude/settings.json"
	fi
done
exec 3<&-

# A TMP variable in the environment is never the script's to delete.
mkdir -p "$WORK/sw/tmpenv/victim"
: >"$WORK/sw/tmpenv/victim/keep"
as_put sw/tmpenv/e.json '{}'
as_put sw/tmpenv/p.json "$SW_OWNED"
TMP="$WORK/sw/tmpenv/victim" sh "$SCRIPT" enable --settings "$WORK/sw/tmpenv/e.json" --key "$SW_KEY" >/dev/null 2>&1
TMP="$WORK/sw/tmpenv/victim" sh "$SCRIPT" enable --settings "$WORK/sw/tmpenv/absent.json" --key "$SW_KEY" >/dev/null 2>&1
TMP="$WORK/sw/tmpenv/victim" sh "$SCRIPT" prune-hooks --settings "$WORK/sw/tmpenv/p.json" >/dev/null 2>&1
TMP="$WORK/sw/tmpenv/victim" sh "$SCRIPT" allow-store --settings "$WORK/sw/tmpenv/e.json" --store-root "$AS_ROOT" >/dev/null 2>&1
TMP="$WORK/sw/tmpenv/victim" sh "$SCRIPT" allow-store --settings "$WORK/sw/tmpenv/a2.json" --store-root "$AS_ROOT" >/dev/null 2>&1
[ -f "$WORK/sw/tmpenv/victim/keep" ]
record "a folder named by TMP survives enable, prune-hooks and allow-store" $?
check "a2.json absent.json e.json e.json.pristine p.json p.json.pristine victim " \
	"$(as_entries "$WORK/sw/tmpenv")" "…which wrote their files and left no temp file"

# A store root holding a C1 control character is refused like a C0 one; a no-break space is not one.
for spec in 'U+0085:\302\205' 'U+0080:\302\200' 'U+009F:\302\237'; do
	root=$(printf "/home/dev/a${spec#*:}b")
	for flag in "" --check; do
		run allow-store --settings "$WORK/asrefuse.json" --store-root "$root" $flag
		expect_exit "a --store-root holding ${spec%%:*} is refused with exit 1 [$flag]" 1
		check_contains "control character" "$SS_ERR" "…as a control character (${spec%%:*}) [$flag]"
		as_one_line "…on one stderr line (${spec%%:*}) [$flag]"
		assert_untouched "…writing nothing (${spec%%:*}) [$flag]" asrefuse.json
	done
done
rm -f "$WORK/swnbsp.json"
run allow-store --settings "$WORK/swnbsp.json" --store-root "$(printf '/home/dev/a\302\240b')"
expect_exit "a --store-root holding a no-break space is accepted" 0
run --help
expect_out "--help names the C1 range of --store-root's refusal" "U+0080 to U+009F"

# A file of no value, of several, or of one that is not an object: exit 6, the cause in words.
mkdir -p "$WORK/sw/top"
sw_top() {
	t_label=$1
	t_needle=$2
	for sub in enable prune-hooks; do
		cp "$WORK/sw/top/s.json" "$WORK/sw/top/s.json.pristine"
		sw_run "$sub" "$WORK/sw/top/s.json"
		expect_exit "$sub on $t_label exits 6" 6
		check_contains "$t_needle" "$SS_ERR" "…saying so ($t_label, $sub)"
		check_contains "$WORK/sw/top/s.json" "$SS_ERR" "…naming the path ($t_label, $sub)"
		check_contains "nothing was written" "$SS_ERR" "…and that nothing was written ($t_label, $sub)"
		check 2 "$(printf '%s\n' "$SS_ERR" | wc -l | tr -d ' ')" "…on two stderr lines ($t_label, $sub)"
		assert_untouched "…writing nothing ($t_label, $sub)" sw/top/s.json
	done
}
: >"$WORK/sw/top/s.json"
sw_top "an empty file" "holds 0 JSON values, not one object"
printf ' \n\t\n' >"$WORK/sw/top/s.json"
sw_top "a file of white space" "holds 0 JSON values, not one object"
printf '{} {}\n' >"$WORK/sw/top/s.json"
sw_top "two JSON values" "holds 2 JSON values, not one object"
for v in '[]' '"x"' 1 true; do
	printf '%s\n' "$v" >"$WORK/sw/top/s.json"
	sw_top "a file holding $v" "is of type $(jq -r type "$WORK/sw/top/s.json"), not an object"
done
run --help
check_contains "enable and prune-hooks, the file holds no value, two or more" "$(help_exit_lines 6)" \
	"--help names a file of no, several or a non-object value for enable and prune-hooks under exit 6"

report_and_exit
