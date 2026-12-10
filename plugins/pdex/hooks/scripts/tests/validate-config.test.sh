#!/bin/sh
# skills/init/scripts/validate-config.sh — the read-only halves of `init` Step 0 and `update`
# Steps 0/2/3.
#
# What this file pins, and why each class is here:
#   * IT NEVER WRITES. The whole point of the split is that the merge stays prose; a script that
#     quietly touched the config would make "report-only" a claim nobody checks. Every run below
#     goes against a staged copy with a pristine twin, and the work directory's file list is
#     compared before and after.
#   * A FINDING IS NOT A FAILURE. Exit 0 for a config full of missing fields, legacy policy shapes
#     and unbacked stack names — a missing field is `update` Step 4's question. Only absent,
#     unparseable, an unreadable plugin.json and an unreadable schema list or filter get their own
#     code, and each is asserted by number.
#   * NULL IS RECORDED, ABSENT IS MISSING. The distinction the whole `null`-vs-absent apparatus
#     rests on: a field written `null` is the answer "this project doesn't have that concept", so
#     the same fixture asserts `null_field:` for it AND the absence of a `missing_field:` line.
#   * THE NESTED GATE RUNS BOTH WAYS. One fixture has `docs.tasks` set with its filenames absent
#     (missing) and `docs.decisions` null with its filenames absent (gated, not missing) — an
#     assertion on one direction alone passes on a script that gates everything, or nothing.
#   * VERSIONS COMPARE NUMERICALLY. `0.9.0` against `0.12.0` is the lexical trap: a string compare
#     calls the stalest config the newest, and `newer` is the one relation that stops `update`.
#   * THE TRACKER LINE IS A FINDING. Each shape `docs.tracker` may not take gives one
#     `tracker: invalid (<reason>)` line and exit 0, the reason naming the first fault in a fixed
#     order; `docs.tracker` is never a missing field, so a config without it raises no question.
#   * THE COMMENTS LINE IS A FINDING. `comments: default`, `agentic` or `invalid (<reason>)`, exit 0,
#     the reason naming the first fault in a fixed order; neither field of `comments` is ever a
#     missing field, and without comments.jq beside it the script fails hard, as without tracker.jq.
#   * PNPX IS DIRECTION-SENSITIVE. A `useInstead` of `pnpx` is legacy; a rule that *forbids* `pnpx`
#     is a project correctly steering away from it. Both fixtures are here because a substring
#     search passes the first and fails the second.
#
# The plugin root is a FIXTURE, not this plugin — every version assertion would otherwise change
# meaning at the next `version` bump, which is a test that stops testing without going red.
#
# Mutation-testing note (CONTRIBUTING's "Mutation-test any assertion you add"): the assertions
# below were checked by breaking the thing on purpose — making the version compare lexical,
# deleting the `docs.decisions*` gate row, counting `null` as missing, reading `forbid` instead of
# `useInstead` for the pnpx shape, inverting the template-existence test, and swapping the absent
# and parse exit codes — and confirming this file goes red for each, and green again on revert.
#
# Harness pitfall, same one skills-invariants.test.sh documents: a command substitution earlier in
# an argument list than the `$?` being recorded resets `$?` to 0. Statuses here are captured into
# VC_STATUS by `run`, or into a variable on the line that produces them, never re-read later.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGIN=$(cd "$TESTS_DIR/../../.." && pwd)   # plugins/pdex
SCRIPT="$PLUGIN/skills/init/scripts/validate-config.sh"
SCHEMA_REF="$PLUGIN/skills/init/references/config-schema.md"
STACKS_DIR="$PLUGIN/skills/init/stacks"
FIX="$TESTS_DIR/fixtures/validate-config"
ROOT_OK="$FIX/plugin-root"                      # version 0.12.0 — every relation below is against it
ROOT_NOVERSION="$FIX/plugin-root-noversion"
ROOT_EMPTY="$FIX/plugin-root-empty"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/validate-config-test.XXXXXX")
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

# run <args…> — VC_OUT is stdout, VC_ERR stderr, VC_ALL both, VC_STATUS the exit code. Kept apart
# because the report is stdout and every "I could not classify this" note is stderr: an assertion
# that can't tell them apart can't catch a report line leaking into the error channel.
VC_OUT=""
VC_ERR=""
VC_ALL=""
VC_STATUS=0
run() {
	sh "$SCRIPT" "$@" >"$WORK/.stdout" 2>"$WORK/.stderr"
	VC_STATUS=$?
	VC_OUT=$(cat "$WORK/.stdout")
	VC_ERR=$(cat "$WORK/.stderr")
	VC_ALL="$VC_OUT
$VC_ERR"
}

# inspect <fixture-basename> [extra args…] — the standard call, against the fixture plugin root.
inspect() {
	fixture=$1
	shift
	run --config "$FIX/$fixture" --plugin-root "$ROOT_OK" "$@"
}

expect_exit() {
	if [ "$VC_STATUS" = "$2" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  expected exit $2, got $VC_STATUS"
		echo "  output: $VC_ALL"
	fi
}

# expect_line — an EXACT stdout line. Report lines are a contract two skills cite by name, so
# `missing_fields: 0` must not be satisfied by `missing_fields: 10`.
expect_line() {
	printf '%s\n' "$VC_OUT" | grep -qxF "$2"
	if [ $? -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  expected an exact stdout line: $2"
		echo "  stdout: $VC_OUT"
	fi
}

expect_no_line() {
	printf '%s\n' "$VC_OUT" | grep -qxF "$2"
	if [ $? -eq 0 ]; then
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  expected stdout NOT to contain the line: $2"
		echo "  stdout: $VC_OUT"
	else
		pass=$((pass + 1))
	fi
}

expect_out() {
	case "$VC_ALL" in
		*"$2"*) pass=$((pass + 1)) ;;
		*)
			fail=$((fail + 1))
			echo "FAIL: $1"
			echo "  expected output to contain: $2"
			echo "  output: $VC_ALL"
			;;
	esac
}

expect_not_out() {
	case "$VC_ALL" in
		*"$2"*)
			fail=$((fail + 1))
			echo "FAIL: $1"
			echo "  expected output NOT to contain: $2"
			echo "  output: $VC_ALL"
			;;
		*) pass=$((pass + 1)) ;;
	esac
}

# --- The script itself: shipped in a runnable state ---

[ -f "$SCRIPT" ]
record "validate-config.sh exists at skills/init/scripts/" $?

[ -x "$SCRIPT" ]
record "validate-config.sh is executable (chmod 755)" $?

head -1 "$SCRIPT" | grep -q '^#!/bin/sh$'
record "validate-config.sh has a POSIX sh shebang" $?

sh -n "$SCRIPT" 2>/dev/null
record "validate-config.sh parses as POSIX sh" $?

for f in "$FIX"/*.json; do
	jq empty "$f" 2>/dev/null
	status=$?
	record "fixture $(basename "$f") is valid JSON" "$status"
done

jq -e '.version == "0.12.0"' "$ROOT_OK/.claude-plugin/plugin.json" >/dev/null
record "the fixture plugin root pins version 0.12.0, so version assertions don't move" $?

# The executable bit may not survive a marketplace install, so `sh <path>` has to work too.
"$SCRIPT" --config "$FIX/healthy.json" --plugin-root "$ROOT_OK" >"$WORK/direct.txt" 2>/dev/null
record "invocable directly (executable bit)" $?
inspect healthy.json
expect_exit "invocable via 'sh validate-config.sh …'" 0
printf '%s\n' "$VC_OUT" | cmp -s - "$WORK/direct.txt"
record "both invocations produce the same report" $?

# --- --help: the black-box convention (agents run it first) ---

run --help
expect_exit "--help exits 0" 0
expect_out "--help prints a usage line" "Usage:"
expect_out "--help documents the exit codes" "Exit codes:"
expect_out "--help documents the report lines" "Report ("
for code in 0 1 2 3 4 5; do
	expect_out "--help documents exit code $code" "
  $code  "
done
expect_out "--help states that it never writes" "writes NOTHING"
expect_out "--help states that a finding is not a failure" "not a failure of this script"
expect_out "--help states the numeric-compare rule" "Compared numerically, never lexically"
expect_out "--help states that forbidding pnpx is not legacy" "is not legacy"
for line in config_present config_parses config_version installed_version version_relation \
	missing_fields null_fields field_gated tracker comments classifier legacy_policy stacks_no_template; do
	expect_out "--help names the $line report line" "  $line"
done
help_flat=$(printf '%s\n' "$VC_OUT" | tr '\n' ' ' | tr -s ' ')
check_contains "first fault found in that order: the config is not an object, docs is not an object, the value's type," \
	"$help_flat" "--help names the tracker faults of the root and docs first, in the order they are checked"
check_contains " 2 --config exists but is not valid JSON (jq's own error is quoted), or holds not one JSON value (an empty file included; the count is quoted)." \
	"$help_flat" "--help gives exit 2 for a file of not one JSON value"
check_contains "keyPattern other than exactly none or invalid" "$help_flat" "--help names a keyPattern of exactly none or invalid as a fault"
check_contains "tracker.jq" "$help_flat" "--help names the filter that holds the tracker rules"
check_contains " 5 the field list in the init skill's references/config-schema.md is missing or cannot be parsed, or tracker.jq, _tracker-pattern.sh or comments.jq is missing beside this script" \
	"$help_flat" "--help gives exit 5 for a missing tracker.jq, _tracker-pattern.sh or comments.jq"
check_contains "from tracker.jq and _tracker-pattern.sh beside this script." "$help_flat" \
	"--help names the shared test that judges a pattern"
check_contains "comments.jq" "$help_flat" "--help names the filter that holds the comments rules"
check_contains "first fault found in that order: the config is not an object, the value's type, style, publicEntries, its first faulty item, an unknown key." \
	"$help_flat" "--help names the comments faults in the order they are checked"

# The header names every exit code past usage, so a code added below cannot leave its list short.
vc_header=$(awk 'NR > 1 && !/^#/ { exit } { print }' "$SCRIPT")
for vc_code in $(sed -n 's/^\(EX_[A-Z]*\)=.*/\1/p' "$SCRIPT"); do
	case "$vc_code" in EX_OK|EX_USAGE) continue ;; esac
	check_contains "(\$$vc_code)" "$vc_header" "the header names $vc_code among the states with their own code"
done

# --- Usage errors ---

run
expect_exit "no arguments is a usage error" 1
expect_out "…and names what is missing" "missing --config"

run --config "$FIX/healthy.json"
expect_exit "no --plugin-root is a usage error" 1
expect_out "…and names it" "missing --plugin-root"

run --config "$FIX/healthy.json" --plugin-root "$WORK/no-such-dir"
expect_exit "a --plugin-root that isn't a directory is a usage error" 1
expect_out "…and names it" "not a directory"

inspect healthy.json --stacks-dir "$WORK/no-such-dir"
expect_exit "a --stacks-dir that isn't a directory is a usage error" 1
expect_out "…and names it" "--stacks-dir is not a directory"

run --config "$FIX/healthy.json" --plugin-root "$ROOT_OK" --nope
expect_exit "an unknown option is a usage error" 1
expect_out "…and names the option" "unexpected argument: --nope"

run --config
expect_exit "an option with no value is a usage error" 1
expect_out "…and says which one" "--config needs a value"

# --- Parse: the two states with their own exit codes ---

run --config "$WORK/does-not-exist.json" --plugin-root "$ROOT_OK"
expect_exit "an absent config exits 3" 3
expect_line "…reporting config_present: no" "config_present: no"
expect_not_out "…and claiming nothing else about it" "config_parses:"
expect_not_out "…not even a version relation" "version_relation:"

BROKEN='{
	"docs": { "tasks": "docs/tasks/" },
}
'
printf '%s' "$BROKEN" >"$WORK/broken.json"
run --config "$WORK/broken.json" --plugin-root "$ROOT_OK"
expect_exit "an unparseable config exits 2" 2
expect_line "…reporting config_present: yes" "config_present: yes"
expect_line "…and config_parses: no" "config_parses: no"
expect_out "…quoting jq's own error" "jq: "
expect_not_out "…and classifying nothing past it" "missing_field"
expect_not_out "…including the fields it could have guessed at" "version_relation:"
expect_out "…saying the parse failure is itself the finding" "that is itself the finding"

# A file of no JSON value or of several is a parse failure too: `jq empty` accepts it, and every jq
# read past the parse would answer once per value, splitting a report line over two.
for nv_case in \
	'2|{"comments":null,"packageManagerPolicy":{"forbid":"a|b"}} {"x":1}' \
	'2|{} {"docs":{"tracker":{"keyPattern":"T","read":"r"}}}' \
	'0|' \
	'0| \n\t\n'; do
	nv_count=${nv_case%%|*}
	printf '%b' "${nv_case#*|}" >"$WORK/not-one-value.json"
	run --config "$WORK/not-one-value.json" --plugin-root "$ROOT_OK"
	expect_exit "a config of $nv_count JSON values exits 2: ${nv_case#*|}" 2
	check "config: $WORK/not-one-value.json
config_present: yes
config_parses: no
jq: the config is not one JSON value, it holds $nv_count" "$VC_OUT" \
		"…printing no parse pass, no field count and no line past the jq: line ($nv_count values)"
	expect_out "…saying the parse failure is itself the finding ($nv_count values)" "that is itself the finding"
done

# --- It never writes: the report-only contract, checked as bytes ---

mkdir -p "$WORK/nowrite"
cp "$FIX/healthy.json" "$WORK/nowrite/workflow.config.json"
cp "$FIX/healthy.json" "$WORK/nowrite/pristine"
ls -a "$WORK/nowrite" | sort >"$WORK/before.txt"
run --config "$WORK/nowrite/workflow.config.json" --plugin-root "$ROOT_OK" --stacks-dir "$STACKS_DIR"
expect_exit "a run against a real config path exits 0" 0
cmp -s "$WORK/nowrite/workflow.config.json" "$WORK/nowrite/pristine"
record "…leaving the config byte-identical" $?
ls -a "$WORK/nowrite" | sort >"$WORK/after.txt"
cmp -s "$WORK/before.txt" "$WORK/after.txt"
record "…and creating no file beside it (no temp, no backup)" $?

# --- The healthy config: current schema, zero findings ---

inspect healthy.json --stacks-dir "$STACKS_DIR"
expect_exit "a current, complete config exits 0" 0
expect_line "…with no missing fields" "missing_fields: 0"
expect_line "…no recorded nulls" "null_fields: 0"
expect_line "…no legacy policy shape" "legacy_policy: no"
expect_line "…no unbacked stack name" "stacks_no_template: 0"
expect_line "…and configVersion equal to the installed version" "version_relation: equal"
expect_not_out "…and nothing gated, since every parent is configured" "field_gated:"
expect_line "…naming the keys it never counts" "fields_not_counted: configVersion stacks stackConfig docs.tracker comments.style comments.publicEntries"

# --- null vs absent: a recorded decline is not a missing field ---

inspect null-vs-absent.json
expect_exit "a config with declines still exits 0" 0
expect_line "commands.check written as null is recorded" "null_field: commands.check"
expect_no_line "…and is NOT counted as missing" "missing_field: commands.check"
expect_line "packageManagerPolicy written as null is recorded" "null_field: packageManagerPolicy"
expect_no_line "…and is NOT counted as missing" "missing_field: packageManagerPolicy"
expect_line "docs.tasksSequenceFile written as null is recorded" "null_field: docs.tasksSequenceFile"
expect_no_line "…and is NOT counted as missing" "missing_field: docs.tasksSequenceFile"
expect_line "a field simply omitted IS missing (runner)" "missing_field: runner"
expect_line "…and so is commitGate" "missing_field: commitGate"
expect_line "…and so is classifier" "missing_field: classifier"
expect_line "the missing count is exactly the omitted fields" "missing_fields: 3"
expect_line "the null count is exactly the declined fields" "null_fields: 10"
expect_no_line "configVersion is never counted as missing" "missing_field: configVersion"
expect_no_line "stacks is never counted as missing" "missing_field: stacks"
expect_no_line "stackConfig is never counted as missing" "missing_field: stackConfig"

# `extensions`/`packDeclines`/`checkMutationAck` are not schema fields at all, so a config without
# them must not raise anything: update Step 2's third carve-out, enforced by their absence from the
# table rather than by a filter that could be edited out.
for key in extensions packDeclines checkMutationAck; do
	expect_no_line "$key is not a schema field and is never counted" "missing_field: $key"
done

# `classifier` is asked, so update Step 2 meets it as a missing field with no carve-out: absent is
# missing, and `none` or `null` is a recorded answer.
jq 'del(.classifier)' "$FIX/healthy.json" >"$WORK/classifier-absent.json"
run --config "$WORK/classifier-absent.json" --plugin-root "$ROOT_OK" --stacks-dir "$STACKS_DIR"
expect_line "a config without classifier reports it missing" "missing_field: classifier"
expect_line "…as the one missing field" "missing_fields: 1"
jq '.classifier = "none"' "$FIX/healthy.json" >"$WORK/classifier-none.json"
run --config "$WORK/classifier-none.json" --plugin-root "$ROOT_OK" --stacks-dir "$STACKS_DIR"
expect_no_line "a classifier of none is not missing" "missing_field: classifier"
expect_line "…and the config has no missing field" "missing_fields: 0"
jq '.classifier = null' "$FIX/healthy.json" >"$WORK/classifier-null.json"
run --config "$WORK/classifier-null.json" --plugin-root "$ROOT_OK" --stacks-dir "$STACKS_DIR"
expect_no_line "a classifier of null is not missing" "missing_field: classifier"
expect_line "…it is a recorded answer" "null_field: classifier"

# --- classifier: one report line naming the value, or the valid values when it names no adapter ---
# The valid values are the validator's adapter files, read here as the validator reads them.
cl_names=$(for f in "$PLUGIN/tools/validate/adapters"/*.ts; do basename "$f" .ts; done | paste -sd, - | sed 's/,/, /g')
[ -n "$cl_names" ]
record "the plugin ships classifier adapters to compare against" $?
run --config "$WORK/classifier-none.json" --plugin-root "$ROOT_OK"
expect_line "a classifier of none reports none" "classifier: none"
run --config "$WORK/classifier-null.json" --plugin-root "$ROOT_OK"
expect_line "a classifier of null reports null" "classifier: null"
run --config "$WORK/classifier-absent.json" --plugin-root "$ROOT_OK"
expect_line "a config without classifier reports absent" "classifier: absent"
for cl_case in '"bogus"|"bogus"' '"Decider"|"Decider"' '3|3' '["decider"]|["decider"]' '""|""'; do
	cl_value=${cl_case%%|*}
	cl_shown=${cl_case#*|}
	jq --argjson v "$cl_value" '.classifier = $v' "$FIX/healthy.json" >"$WORK/classifier-bad.json"
	run --config "$WORK/classifier-bad.json" --plugin-root "$ROOT_OK"
	expect_exit "a classifier of $cl_value is a finding, not a failure" 0
	expect_line "a classifier of $cl_value is invalid and names the valid values" \
		"classifier: invalid ($cl_shown — valid: $cl_names or null)"
done
inspect healthy.json
cl_healthy=$(jq -r '.classifier' "$FIX/healthy.json")
expect_line "a valid classifier reports its value" "classifier: $cl_healthy"

# Without the adapters folder a named classifier cannot be judged: it is reported unchecked, never
# invalid, and no empty list of valid names is printed. absent and null need no adapter list.
NOADAPT="$WORK/noadapt/skills/init"
mkdir -p "$NOADAPT/scripts" "$NOADAPT/references"
cp "$PLUGIN/skills/init/scripts/"* "$NOADAPT/scripts/"
cp "$SCHEMA_REF" "$NOADAPT/references/"
SCRIPT_REAL=$SCRIPT
SCRIPT="$NOADAPT/scripts/validate-config.sh"
run --config "$WORK/classifier-none.json" --plugin-root "$ROOT_OK"
expect_exit "a missing adapters folder is not a failure" 0
expect_line "a valid classifier is unchecked, not invalid, without the adapters folder" \
	"classifier: unchecked (adapters folder not found)"
case "$VC_OUT" in *"classifier: invalid"*) cl_bad=1 ;; *) cl_bad=0 ;; esac
[ "$cl_bad" = 0 ]
record "a missing adapters folder never reports a classifier invalid" $?
run --config "$WORK/classifier-null.json" --plugin-root "$ROOT_OK"
expect_line "null is still reported without the adapters folder" "classifier: null"
run --config "$WORK/classifier-absent.json" --plugin-root "$ROOT_OK"
expect_line "absent is still reported without the adapters folder" "classifier: absent"
SCRIPT=$SCRIPT_REAL
printf '[1]\n' >"$WORK/classifier-array-root.json"
run --config "$WORK/classifier-array-root.json" --plugin-root "$ROOT_OK"
expect_line "a config that is not an object holds no classifier" "classifier: absent"

# A hand-written `hooks` key changes no report line: the report with it equals the report without.
jq '. + {"hooks": {"turn-cap": false, "capExemptAgentTypes": ["Explore"], "leadCommands": [1]}}' "$FIX/healthy.json" \
	>"$WORK/with-hooks.json"
inspect healthy.json --stacks-dir "$STACKS_DIR"
printf '%s\n' "$VC_ALL" | grep -v '^config: ' >"$WORK/without-hooks.report"
run --config "$WORK/with-hooks.json" --plugin-root "$ROOT_OK" --stacks-dir "$STACKS_DIR"
expect_exit "a complete config that also holds hooks exits 0" 0
printf '%s\n' "$VC_ALL" | grep -v '^config: ' >"$WORK/with-hooks.report"
cmp -s "$WORK/with-hooks.report" "$WORK/without-hooks.report"
record "…with the same report as the config without hooks" $? "$(diff "$WORK/without-hooks.report" "$WORK/with-hooks.report")"
grep -qF 'hooks' "$WORK/with-hooks.report"
[ $? -eq 1 ]
record "…naming hooks on no line" $? "$(cat "$WORK/with-hooks.report")"

# --- The nested gate, both directions in one fixture ---

inspect gates.json
expect_exit "the gating fixture exits 0" 0
expect_line "docs.tasks is set, so its index filename is missing" "missing_field: docs.tasksIndexFile"
expect_line "…and so is its sequence filename" "missing_field: docs.tasksSequenceFile"
expect_no_line "docs.decisions is null, so its index filename is NOT missing" \
	"missing_field: docs.decisionsIndexFile"
expect_no_line "…nor is its ADR template filename" "missing_field: docs.decisionsAdrTemplateFile"
expect_line "…they are reported as gated, naming the parent" \
	"field_gated: docs.decisionsIndexFile (docs.decisions is null)"
expect_line "…and gated is not the same as recorded" \
	"field_gated: docs.decisionsAdrTemplateFile (docs.decisions is null)"
expect_no_line "a gated field is not counted as a recorded null either" \
	"null_field: docs.decisionsIndexFile"

# An absent parent gates exactly as a null one does — the filename is unreachable either way.
inspect version-absent.json
expect_line "an absent docs.tasks gates its filenames too" \
	"field_gated: docs.tasksIndexFile (docs.tasks is absent)"
expect_line "…and docs.tasks itself is the missing field" "missing_field: docs.tasks"

# `uncommitted` is a recorded docs.tasks like any path: its filenames are askable, never gated.
printf '%s\n' '{ "configVersion": "0.12.0", "docs": { "tasks": "uncommitted", "tasksIndexFile": null } }' \
	>"$WORK/uncommitted.json"
run --config "$WORK/uncommitted.json" --plugin-root "$ROOT_OK"
expect_exit "a docs.tasks of uncommitted exits 0" 0
expect_no_line "…docs.tasks is not a recorded null" "null_field: docs.tasks"
expect_no_line "…nor missing" "missing_field: docs.tasks"
expect_line "…a null index filename under it is recorded" "null_field: docs.tasksIndexFile"
expect_line "…an absent sequence filename under it is missing" "missing_field: docs.tasksSequenceFile"
expect_not_out "…and neither is gated" "field_gated: docs.tasks"

# --- Version relations: all four, including the lexical trap ---

inspect version-older.json
expect_exit "an older config exits 0" 0
expect_line "0.9.0 against 0.12.0 is OLDER, not newer (the lexical trap)" "version_relation: older"
expect_line "…and the recorded stamp is reported verbatim" "config_version: 0.9.0"
expect_line "…alongside the installed one" "installed_version: 0.12.0"

inspect version-equal.json
expect_line "an identical stamp is equal" "version_relation: equal"

inspect version-newer.json
expect_line "0.13.0 against 0.12.0 is newer — update Step 0's stale-cache stop" \
	"version_relation: newer"
expect_exit "…and is still exit 0: the skill decides, not the script" 0

inspect version-absent.json
expect_line "no configVersion at all is 'absent'" "version_relation: absent"
expect_out "…which the report spells out as pre-0.6" "the config predates 0.6"

inspect version-null.json
expect_line "a null configVersion reports as null" "config_version: (null)"
expect_line "…and relates as absent, since nothing was stamped" "version_relation: absent"

# --- An unreadable plugin.json: its own exit code, and the rest of the report survives ---

run --config "$FIX/healthy.json" --plugin-root "$ROOT_EMPTY"
expect_exit "a plugin root with no plugin.json exits 4" 4
expect_line "…reporting the version as unresolvable" "version_relation: unknown"
expect_out "…naming the file it looked for" ".claude-plugin/plugin.json"
expect_line "…while every other finding still stands" "missing_fields: 0"
expect_out "…and saying so" "every other finding above still stands"

run --config "$FIX/healthy.json" --plugin-root "$ROOT_NOVERSION"
expect_exit "a plugin.json with no version key exits 4" 4
expect_out "…naming that as the cause" "no \`version\` key"

printf '{ "name": "x",\n}\n' >"$WORK/bad-plugin.json"
mkdir -p "$WORK/bad-root/.claude-plugin"
cp "$WORK/bad-plugin.json" "$WORK/bad-root/.claude-plugin/plugin.json"
run --config "$FIX/healthy.json" --plugin-root "$WORK/bad-root"
expect_exit "an unparseable plugin.json exits 4" 4
expect_out "…naming that as the cause" "not valid JSON"

# --- Legacy packageManagerPolicy shapes, and the one that only looks legacy ---

inspect legacy-single-object.json
expect_exit "a legacy shape is a finding, not a failure" 0
expect_line "the single-object form is legacy" "legacy_policy: yes"
expect_out "…named as such" "legacy_policy_shape: single-object"

inspect legacy-alternation.json
expect_line "a forbid packing a regex alternation is legacy" "legacy_policy: yes"
expect_out "…named as such, quoting the value" "forbid-alternation (rule 1: forbid \"(npm|yarn|npx)\")"

inspect legacy-pnpx.json
expect_line "a useInstead of pnpx is legacy" "legacy_policy: yes"
expect_out "…named as such" "pnpx-useInstead"

inspect policy-forbids-pnpx.json
expect_line "a rule that FORBIDS pnpx is correct, not legacy" "legacy_policy: no"
expect_not_out "…and no shape is reported for it" "legacy_policy_shape:"

# `pnpx` is a whole word ANYWHERE in the value, not a prefix. A recorded `useInstead` is a command
# line, so every wrapper form — `mise exec -- pnpx`, a shim, a runner prefix — names the same
# deprecated runner while starting with something else, and an anchored test reported those configs
# clean. The second rule in the fixture is the boundary in the other direction.
inspect legacy-pnpx-wrapped.json
expect_exit "a wrapped pnpx is a finding, not a failure" 0
expect_line "a useInstead reaching pnpx through a wrapper is legacy" "legacy_policy: yes"
expect_out "…named with the whole recorded value" \
	"legacy_policy_shape: pnpx-useInstead (rule 1: useInstead \"mise exec -- pnpx\")"
expect_not_out "…while a different command merely starting with the letters is not" \
	"useInstead \"pnpx-compat run\""

inspect healthy.json
expect_line "the modern array form is not legacy" "legacy_policy: no"

inspect version-absent.json
expect_line "no packageManagerPolicy at all is not legacy" "legacy_policy: no (not set)"

# --- Stack bookkeeping: pure set arithmetic, and only when asked for ---

inspect stacks.json --stacks-dir "$STACKS_DIR"
expect_exit "an unbacked stack name is a finding, not a failure" 0
expect_line "a name in stacks with no template is reported" "stack_no_template: renamed-away"
expect_line "…and counted" "stacks_no_template: 1"
expect_no_line "a stack that HAS a template is not reported" "stack_no_template: zero"
expect_no_line "…nor is a second one" "stack_no_template: svelte5"
expect_not_out "…and no rendered rule file is classified here" ".claude/rules"

inspect stacks.json
expect_line "without --stacks-dir the bookkeeping is declined, never guessed" \
	"stacks_no_template: (not requested — no --stacks-dir)"
expect_no_line "…so no name is reported either way" "stack_no_template: renamed-away"

# --- Shapes that parse but are unusable: reported, never crashed on ---

printf '{ "stacks": "zero" }\n' >"$WORK/stacks-string.json"
run --config "$WORK/stacks-string.json" --plugin-root "$ROOT_OK" --stacks-dir "$STACKS_DIR"
expect_exit "a stacks value of the wrong type is still exit 0" 0
expect_line "…and is reported as unknown, not counted as zero" \
	"stacks_no_template: unknown (stacks is a string, not an array)"

printf '{ "packageManagerPolicy": "npm" }\n' >"$WORK/policy-string.json"
run --config "$WORK/policy-string.json" --plugin-root "$ROOT_OK"
expect_exit "a packageManagerPolicy of the wrong type is still exit 0" 0
expect_line "…and is reported as unknown, never as clean" \
	"legacy_policy: unknown (packageManagerPolicy is a string, not an array)"

# A config that isn't an object at all — the top-level shape nothing else covers.
printf '[]\n' >"$WORK/array.json"
run --config "$WORK/array.json" --plugin-root "$ROOT_OK"
expect_exit "a config that parses but isn't an object still exits 0" 0
expect_line "…with every field reported missing rather than crashing" "missing_fields: 16"

# --- Values that would break a less careful pass through the shell ---

printf '%s\n' '{ "commands": { "check": "echo \"; rm -rf /\" && $(whoami)`id`" }, "stacks": ["a b; touch pwned"] }' \
	>"$WORK/hostile.json"
run --config "$WORK/hostile.json" --plugin-root "$ROOT_OK" --stacks-dir "$STACKS_DIR"
expect_exit "a config full of shell metacharacters is inspected normally" 0
expect_line "…with the hostile stack name reported as a single unbacked name" \
	"stack_no_template: a b; touch pwned"
[ ! -e "$WORK/pwned" ] && [ ! -e "$TESTS_DIR/pwned" ]
record "…and nothing was executed out of it" $?
expect_no_line "…and the hostile command value is not a missing field" "missing_field: commands.check"

# --- docs.tracker: one report line, none | set | invalid (<reason>), never a failure ---
# A finding, not an error: every refusal still exits 0. The reason is the first fault in the order
# --help lists, so a value with two faults pins which one is named.

# tracker_run <json value> — healthy.json with docs.tracker set to the value.
tracker_run() {
	jq --argjson v "$1" '.docs.tracker = $v' "$FIX/healthy.json" >"$WORK/tracker.json"
	run --config "$WORK/tracker.json" --plugin-root "$ROOT_OK" --stacks-dir "$STACKS_DIR"
}

inspect healthy.json --stacks-dir "$STACKS_DIR"
expect_line "a config without docs.tracker reports tracker none" "tracker: none"
expect_no_line "…and does not count docs.tracker as missing" "missing_field: docs.tracker"
tracker_order=$(printf '%s\n' "$VC_OUT" | grep -E '^(null_fields|tracker|legacy_policy): ' | sed 's/:.*//' | tr '\n' ' ')
check "null_fields tracker legacy_policy " "$tracker_order" "the tracker line sits after the field lines and before legacy_policy"

while IFS='|' read -r tv_value tv_want; do
	[ -n "$tv_value" ] || continue
	tracker_run "$tv_value"
	expect_exit "a docs.tracker of $tv_value exits 0" 0
	expect_line "a docs.tracker of $tv_value reports $tv_want" "tracker: $tv_want"
	check "" "$VC_ERR" "a docs.tracker of $tv_value writes nothing on stderr"
	expect_no_line "…and is never a missing field" "missing_field: docs.tracker"
done <<'CASES'
null|none
{"keyPattern":"[A-Z]+-[0-9]+","read":"Read it.","create":null}|set
{"keyPattern":"[A-Z]+-[0-9]+","read":"Read it."}|set
{"create":"Make one.","read":"Read it.","keyPattern":"T-[0-9]+"}|set
{"keyPattern":"T-[0-9]+","read":"Read it.","create":""}|set
{"keyPattern":"-v","read":"r"}|set
{"keyPattern":" T-1 ","read":"r"}|set
"ABC-1"|invalid (the value is a string, not an object or null)
5|invalid (the value is a number, not an object or null)
[]|invalid (the value is an array, not an object or null)
false|invalid (the value is a boolean, not an object or null)
{}|invalid (keyPattern is missing)
{"read":"r"}|invalid (keyPattern is missing)
{"keyPattern":5,"read":"r"}|invalid (keyPattern is not a string)
{"keyPattern":null,"read":"r"}|invalid (keyPattern is not a string)
{"keyPattern":"","read":"r"}|invalid (keyPattern is empty)
{"keyPattern":"none","read":"r"}|invalid (keyPattern is none, which reads as no tracker)
{"keyPattern":"none"}|invalid (keyPattern is none, which reads as no tracker)
{"keyPattern":"(none)","read":"r"}|set
{"keyPattern":"none ","read":"r"}|set
{"keyPattern":"invalid","read":"r"}|invalid (keyPattern is invalid, which reads as an invalid tracker)
{"keyPattern":"(invalid)","read":"r"}|set
{"keyPattern":"T"}|invalid (read is missing)
{"keyPattern":"T","read":["r"]}|invalid (read is not a string)
{"keyPattern":"T","read":""}|invalid (read is empty)
{"keyPattern":"T","read":"r","create":5}|invalid (create is neither a string nor null)
{"keyPattern":"T","read":"r","create":{}}|invalid (create is neither a string nor null)
{"keyPattern":"T","read":"r","create":false}|invalid (create is neither a string nor null)
{"keyPattern":"T","read":"r","url":"x"}|invalid (unknown key "url")
{"keyPattern":"T","read":"r","a\nb":1}|invalid (unknown key "a\nb")
{"keyPattern":"a(","read":"r"}|invalid (keyPattern is not a pattern grep -E accepts)
{"keyPattern":"[a","read":"r"}|invalid (keyPattern is not a pattern grep -E accepts)
{"keyPattern":"-x(","read":"r"}|invalid (keyPattern is not a pattern grep -E accepts)
{"keyPattern":"T\nU","read":"r"}|invalid (keyPattern holds a line break or another control character)
{"keyPattern":"T\r","read":"r"}|invalid (keyPattern holds a line break or another control character)
{"keyPattern":"T\u007f","read":"r"}|invalid (keyPattern holds a line break or another control character)
{"keyPattern":"T\u0000","read":"r"}|invalid (keyPattern holds a line break or another control character)
{"keyPattern":"T","read":"r\u0000"}|invalid (read holds a line break or another control character)
{"keyPattern":"T","read":"r\n"}|invalid (read holds a line break or another control character)
{"keyPattern":"T","read":"r","create":"c\td"}|invalid (create holds a line break or another control character)
{"read":"r","x":1}|invalid (keyPattern is missing)
{"keyPattern":"T","read":"","create":5}|invalid (read is empty)
{"keyPattern":"T","read":"r","create":5,"x":1}|invalid (create is neither a string nor null)
{"keyPattern":"a(","read":"r","x":1}|invalid (unknown key "x")
{"keyPattern":"a(\n","read":"r"}|invalid (keyPattern is not a pattern grep -E accepts)
{"keyPattern":"a(\u0000","read":"r"}|invalid (keyPattern is not a pattern grep -E accepts)
CASES

jq '.docs = "x"' "$FIX/healthy.json" >"$WORK/tracker-docs-string.json"
run --config "$WORK/tracker-docs-string.json" --plugin-root "$ROOT_OK"
expect_line "a docs that is not an object holds no readable tracker" "tracker: invalid (docs is not an object)"
jq 'del(.docs)' "$FIX/healthy.json" >"$WORK/tracker-no-docs.json"
run --config "$WORK/tracker-no-docs.json" --plugin-root "$ROOT_OK"
expect_line "a config without docs reports tracker none" "tracker: none"
run --config "$WORK/array.json" --plugin-root "$ROOT_OK"
expect_line "a config that is not an object holds no readable tracker" "tracker: invalid (the config is not a JSON object)"

# --- comments: one report line, default | agentic | invalid (<reason>), never a failure ---
# A finding, not an error: every refusal still exits 0. The reason is the first fault in the order
# --help lists, so a value with two faults pins which one is named.

# comments_run <json value> — healthy.json with comments set to the value.
comments_run() {
	jq --argjson v "$1" '.comments = $v' "$FIX/healthy.json" >"$WORK/comments.json"
	run --config "$WORK/comments.json" --plugin-root "$ROOT_OK" --stacks-dir "$STACKS_DIR"
}

inspect healthy.json --stacks-dir "$STACKS_DIR"
expect_line "a config without comments reports comments default" "comments: default"
expect_no_line "…and does not count comments.style as missing" "missing_field: comments.style"
expect_no_line "…nor comments.publicEntries" "missing_field: comments.publicEntries"
comments_order=$(printf '%s\n' "$VC_OUT" | grep -E '^(tracker|comments|legacy_policy): ' | sed 's/:.*//' | tr '\n' ' ')
check "tracker comments legacy_policy " "$comments_order" "the comments line sits after tracker and before legacy_policy"

while IFS='|' read -r cv_value cv_want; do
	[ -n "$cv_value" ] || continue
	comments_run "$cv_value"
	expect_exit "a comments of $cv_value exits 0" 0
	expect_line "a comments of $cv_value reports $cv_want" "comments: $cv_want"
	check "" "$VC_ERR" "a comments of $cv_value writes nothing on stderr"
	expect_not_out "…and neither of its fields is a missing field" "missing_field: comments."
done <<'CASES'
null|default
{}|default
{"style":null}|default
{"style":"default"}|default
{"style":"default","publicEntries":["src/*.ts"]}|default
{"style":"agentic"}|agentic
{"style":"agentic","publicEntries":null}|agentic
{"style":"agentic","publicEntries":[]}|agentic
{"style":"agentic","publicEntries":["src/index.ts","packages/*/src/**/index.ts"]}|agentic
"agentic"|invalid (comments is a string, not an object or null)
5|invalid (comments is a number, not an object or null)
[]|invalid (comments is an array, not an object or null)
true|invalid (comments is a boolean, not an object or null)
{"style":"AGENTIC"}|invalid (style is not default, agentic or null)
{"style":["agentic"]}|invalid (style is not default, agentic or null)
{"publicEntries":"src/*.ts"}|invalid (publicEntries is not a list or null)
{"publicEntries":[1]}|invalid (item 1 of publicEntries is not a string)
{"publicEntries":["a","b",""]}|invalid (item 3 of publicEntries is empty)
{"publicEntries":["a\nb"]}|invalid (item 1 of publicEntries holds a line break or another control character)
{"publicEntries":["a\u001f"]}|invalid (item 1 of publicEntries holds a line break or another control character)
{"publicEntries":["a\u007f"]}|invalid (item 1 of publicEntries holds a line break or another control character)
{"style":"agentic","extra":1}|invalid (unknown key "extra")
{"style":"x","publicEntries":"x","extra":1}|invalid (style is not default, agentic or null)
{"publicEntries":[5,""],"extra":1}|invalid (item 1 of publicEntries is not a string)
CASES
comments_run '{"style":"agentic","publicEntries":["src/index.ts"]}'
expect_line "an agentic comments with a glob reports agentic" "comments: agentic"
expect_not_out "…and never reports its globs" "src/index.ts"
run --config "$WORK/array.json" --plugin-root "$ROOT_OK"
expect_line "a config that is not an object holds no readable comments" "comments: invalid (the config is not a JSON object)"

# A pattern of shell syntax is grep's argument and nothing else: it is checked, and nothing in it runs.
tracker_run "$(jq -n --arg p "a b \"q\" '\$(touch $WORK/pwned)' \`touch $WORK/pwned2\`" '{keyPattern: $p, read: "r"}')"
check_contains '$(touch' "$(jq -r '.docs.tracker.keyPattern' "$WORK/tracker.json")" "the hostile fixture holds a command substitution"
expect_line "a pattern of spaces, quotes, \$(…) and backticks is set" "tracker: set"
[ ! -e "$WORK/pwned" ] && [ ! -e "$WORK/pwned2" ]
record "…and nothing in it was executed" $?

# --- The field list is read from ../references/config-schema.md, not carried ---
# The failure this pins is the worst one available from a validator: an empty field list makes every
# field "present", so a config missing half the schema reports as complete and `update` Step 3 exits
# without asking for any of it. It must be a hard, distinct failure instead — and --help must still
# work without the reference, since the skills are told to run it first.

orphan="$WORK/orphan/scripts"
mkdir -p "$orphan"
cp "$SCRIPT" "$orphan/validate-config.sh"

sh "$orphan/validate-config.sh" --help >/dev/null 2>&1
record "--help works from a copy with no ../references/ beside it" $?

printf '%s\n' '{}' > "$WORK/.schema-cfg.json"
mkdir -p "$WORK/.schema-plugin/.claude-plugin"
printf '%s\n' '{"version":"0.0.0"}' > "$WORK/.schema-plugin/.claude-plugin/plugin.json"

sh "$orphan/validate-config.sh" --config "$WORK/.schema-cfg.json" \
	--plugin-root "$WORK/.schema-plugin" >/dev/null 2>"$WORK/.schema-err"
status=$?
[ "$status" = 5 ]
record "a missing schema reference exits 5, never an empty field list" $? "got exit $status"

grep -qF 'config-schema.md' "$WORK/.schema-err"
record "…and the message names the file it could not read" $?

# The dangerous case is not a missing reference but the WRONG BLOCK: any fenced JSON added earlier in
# the doc used to become the schema, non-empty and therefore accepted, and a half-written config then
# reported as complete with every real gap erased. The parse is anchored to the `## Config schema`
# heading and sentinel-checked; both halves are pinned here.
forked="$WORK/forked"
mkdir -p "$forked"
cp -R "$PLUGIN/skills/init/scripts" "$PLUGIN/skills/init/references" "$forked/"

{
	printf '# an earlier example\n\n```json\n{ "zero": { "zeroLibDir": "src/lib/zero" } }\n```\n\n'
	cat "$PLUGIN/skills/init/references/config-schema.md"
} > "$forked/references/config-schema.md"

printf '%s\n' '{"configVersion":"0.6.0","packageManager":"pnpm"}' > "$WORK/.fence-cfg.json"
fence_out=$(sh "$forked/scripts/validate-config.sh" --config "$WORK/.fence-cfg.json" \
	--plugin-root "$WORK/.schema-plugin" 2>/dev/null)
fence_missing=$(printf '%s\n' "$fence_out" | sed -n 's/^missing_fields: //p')
[ "$fence_missing" -ge 10 ] 2>/dev/null
record "an earlier json fence in the doc does not become the schema" $? \
	"missing_fields=$fence_missing (a config with two of 22 fields must report ~14 missing, not ~1)"

# And the wrong block, when it parses to something without the sentinels, is refused outright.
sed 's/"configVersion": "[0-9.]*",//' "$PLUGIN/skills/init/references/config-schema.md" \
	> "$forked/references/config-schema.md"
sh "$forked/scripts/validate-config.sh" --config "$WORK/.fence-cfg.json" \
	--plugin-root "$WORK/.schema-plugin" >/dev/null 2>"$WORK/.sentinel-err"
status=$?
[ "$status" = 5 ]
record "a parsed block missing its sentinel fields exits 5" $? "got exit $status"

grep -qF 'not the config example' "$WORK/.sentinel-err"
record "…and says the wrong block was parsed, not that the file is missing" $?

# CRLF: `/^```json$/` never matched a fence with a carriage return, so an autocrlf clone killed
# init Step 0 and update Steps 0/2/3 outright while reporting the install incomplete.
awk '{ printf "%s\r\n", $0 }' "$PLUGIN/skills/init/references/config-schema.md" \
	> "$forked/references/config-schema.md"
crlf_out=$(sh "$forked/scripts/validate-config.sh" --config "$WORK/.fence-cfg.json" \
	--plugin-root "$WORK/.schema-plugin" 2>/dev/null)
crlf_missing=$(printf '%s\n' "$crlf_out" | sed -n 's/^missing_fields: //p')
[ "$crlf_missing" -ge 10 ] 2>/dev/null
record "a CRLF reference parses the same as an LF one" $? "missing_fields=$crlf_missing"

# Without tracker.jq beside it the script cannot judge docs.tracker: a hard failure, never a guess.
cp "$PLUGIN/skills/init/references/config-schema.md" "$forked/references/config-schema.md"
rm -f "$forked/scripts/tracker.jq"
sh "$forked/scripts/validate-config.sh" --config "$WORK/.fence-cfg.json" \
	--plugin-root "$WORK/.schema-plugin" >/dev/null 2>"$WORK/.filter-err"
status=$?
[ "$status" = 5 ]
record "a missing tracker.jq exits 5" $? "got exit $status"
grep -qF 'tracker.jq' "$WORK/.filter-err"
record "…and the message names the filter" $?

# Without _tracker-pattern.sh beside it the script cannot judge a pattern: the same hard failure.
cp "$PLUGIN/skills/init/scripts/tracker.jq" "$forked/scripts/tracker.jq"
rm -f "$forked/scripts/_tracker-pattern.sh"
sh "$forked/scripts/validate-config.sh" --config "$WORK/.fence-cfg.json" \
	--plugin-root "$WORK/.schema-plugin" >"$WORK/.pattern-lib-out" 2>"$WORK/.pattern-lib-err"
status=$?
[ "$status" = 5 ]
record "a missing _tracker-pattern.sh exits 5" $? "got exit $status"
grep -qF '_tracker-pattern.sh' "$WORK/.pattern-lib-err"
record "…and the message names the file" $?
[ ! -s "$WORK/.pattern-lib-out" ]
record "…and nothing is printed on stdout" $?

# The pattern verdict is the shared file's: a copy of it that refuses every pattern makes a valid
# pattern invalid with its reason, and one that accepts every pattern makes a rejected pattern set.
jq '.docs.tracker = {"keyPattern":"T-[0-9]+","read":"r"}' "$FIX/healthy.json" >"$WORK/.lib-valid.json"
jq '.docs.tracker = {"keyPattern":"a(","read":"r"}' "$FIX/healthy.json" >"$WORK/.lib-rejected.json"
printf '%s\n' 'tracker_pattern_refused() { return 0; }' \
	"tracker_pattern_reason() { printf '%s' 'the shared test refused it'; }" \
	>"$forked/scripts/_tracker-pattern.sh"
lib_out=$(sh "$forked/scripts/validate-config.sh" --config "$WORK/.lib-valid.json" \
	--plugin-root "$ROOT_OK" 2>/dev/null)
check "tracker: invalid (the shared test refused it)" "$(printf '%s\n' "$lib_out" | grep '^tracker: ')" \
	"a pattern _tracker-pattern.sh refuses is invalid, with its reason"
printf '%s\n' 'tracker_pattern_refused() { return 1; }' 'tracker_pattern_reason() { :; }' \
	>"$forked/scripts/_tracker-pattern.sh"
lib_out=$(sh "$forked/scripts/validate-config.sh" --config "$WORK/.lib-rejected.json" \
	--plugin-root "$ROOT_OK" 2>/dev/null)
check "tracker: set" "$(printf '%s\n' "$lib_out" | grep '^tracker: ')" \
	"a pattern _tracker-pattern.sh accepts is set: the script runs no grep of its own"
cp "$PLUGIN/skills/init/scripts/_tracker-pattern.sh" "$forked/scripts/_tracker-pattern.sh"

# Without comments.jq beside it the script cannot judge comments: the same hard failure.
rm -f "$forked/scripts/comments.jq"
sh "$forked/scripts/validate-config.sh" --config "$WORK/.fence-cfg.json" \
	--plugin-root "$WORK/.schema-plugin" >"$WORK/.comments-filter-out" 2>"$WORK/.comments-filter-err"
status=$?
[ "$status" = 5 ]
record "a missing comments.jq exits 5" $? "got exit $status"
grep -qF 'comments.jq' "$WORK/.comments-filter-err"
record "…and the message names the filter" $?
[ ! -s "$WORK/.comments-filter-out" ]
record "…and nothing is printed on stdout" $?

report_and_exit
