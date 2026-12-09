#!/bin/sh
# skills/init/scripts/resolve-config.sh — the one lookup of a project's config, its scope, its plans
# folder and the path of each kind of file in each scope, read from scope-files.tsv.
#
# What this file pins, and why each class is here:
#   * THE LOOKUP ORDER. The project file wins over the personal one, and both present prints an
#     `ignored:` line; only the personal file falls back to the main checkout of a linked worktree,
#     because the project file travels with git.
#   * THE OUTPUT CONTRACT. One `name: value` line each, in a fixed order, each only when it applies;
#     whole-stdout comparisons pin the order and the absence of extra lines.
#   * THE HOT PATH. `--config-only` runs with every PATH command a logging stub, so any external
#     command it starts outside a linked worktree with no config fails the case.
#   * ONE KEY. `key:` equals the key in `plan-store.sh inspect`'s `store:` line, and the `tr` that
#     derives it exists in exactly one script.
#   * THE TRACKER LINE. `tracker:` follows `plans:`; its value is printed byte for byte and never
#     run, and each shape the line refuses prints `tracker: invalid` with one stderr line and exit 4.
#     tracker.jq is the one definition: this script holds no rule of its own, and the lookup and
#     validate-config.sh give the same verdict on every config of one JSON value. A file of none or
#     several is invalid to the lookup and a parse failure to validate-config.sh.
#   * THE COMMENTS LINE. `comments:` follows `tracker:` and prints default, agentic or invalid, never
#     the globs; each invalid shape prints `comments: invalid` with its reason on one stderr line and
#     exit 4, and each case that omits `tracker:` omits `comments:` the same way. comments.jq is the
#     one definition, and the lookup and validate-config.sh give the same mode on every config of
#     one JSON value, and both refuse a file of none or several.
#   * EVERY EXIT CODE, one named cause each (0, 2, 3, 4).

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGIN=$(cd "$TESTS_DIR/../../.." && pwd)   # plugins/core-workflow
SCRIPTS="$PLUGIN/skills/init/scripts"
SCRIPT="$SCRIPTS/resolve-config.sh"
PLAN_STORE="$SCRIPTS/plan-store.sh"

T=$(mktemp -d "${TMPDIR:-/tmp}/resolve-config-test.XXXXXX") || exit 1
trap 'rm -rf "$T"' EXIT HUP INT TERM
T=$(cd "$T" && pwd)
CLAUDE_CONFIG_DIR="$T/config" HOME="$T/home"
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export CLAUDE_CONFIG_DIR HOME GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset CORE_WORKFLOW_SCOPE_FILES
mkdir -p "$T/home"

RC_OUT=""
RC_ERR=""
RC_STATUS=0
capture() {
	RC_OUT=$(cat "$T/.stdout")
	RC_ERR=$(cat "$T/.stderr")
}
run() {
	sh "$SCRIPT" "$@" >"$T/.stdout" 2>"$T/.stderr"
	RC_STATUS=$?
	capture
}
# run_bare <PATH> <args…>
run_bare() {
	bare_path=$1
	shift
	PATH=$bare_path /bin/sh "$SCRIPT" "$@" >"$T/.stdout" 2>"$T/.stderr"
	RC_STATUS=$?
	capture
}

record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "$3" ] && echo "  $3"
	fi
}

expect_exit() {
	check "$2" "$RC_STATUS" "$1 (exit code; stdout: $RC_OUT; stderr: $RC_ERR)"
}

expect_out() {
	check "$2" "$RC_OUT" "$1"
}

expect_line() {
	if printf '%s\n' "$RC_OUT" | grep -qxF -- "$2"; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  expected stdout line: $2"
		echo "  stdout: $RC_OUT"
	fi
}

expect_no_key() {
	if printf '%s\n' "$RC_OUT" | grep -q "^$2"; then
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  unexpected key $2 in: $RC_OUT"
	else
		pass=$((pass + 1))
	fi
}

key_of() { printf '%s' "$1" | LC_ALL=C tr -c 'A-Za-z0-9' '-'; }
physical() { (cd "$1" && pwd -P); }

git_project() {
	mkdir -p "$1"
	git -C "$1" init -q
	git -C "$1" -c user.name=t -c user.email=t@localhost commit -q --allow-empty -m init
}

PROJECT_FILE=".claude/workflow.config.json"
PERSONAL_FILE=".claude/workflow.config.local.json"

# put_config <root> <project|personal> <json>
put_config() {
	case "$2" in
		project) pc_file="$1/$PROJECT_FILE" ;;
		personal) pc_file="$1/$PERSONAL_FILE" ;;
	esac
	mkdir -p "$1/.claude"
	printf '%s\n' "$3" >"$pc_file"
}

# ── --help is the contract ─────────────────────────────────────────────────────────────
run --help
expect_exit "--help exits 0" 0
for k in 'ignored:' 'plans:' 'tracker:' 'comments:' 'key:' 'key_source:' \
	'--project-root' '--config-only' '--require' '--path' '--name' '--scope' 'CORE_WORKFLOW_SCOPE_FILES'; do
	check_contains "$k" "$RC_OUT" "--help names $k"
done
check_contains "Exit | Meaning" "$RC_OUT" "--help carries an Exit | Meaning list"
help_report=$(printf '%s\n' "$RC_OUT" | sed -n '/^Report, one per line/,/^$/p')
for c in '  scope: project|personal|none' '  config: <path>' '  main: <dir>' '  tracker: <pattern>|none|invalid' \
	'  comments: default|agentic|invalid'; do
	if printf '%s\n' "$help_report" | grep -q "^$c"; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: --help's Report section holds the line beginning: $c"
	fi
done
for c in 0 2 3 4; do
	if printf '%s\n' "$RC_OUT" | grep -q "^  $c "; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: --help lists exit code $c in its Exit | Meaning list"
	fi
done
check "" "$RC_ERR" "--help writes nothing to stderr"
help_exit4=$(printf '%s\n' "$RC_OUT" | sed -n '/^  4 /,$p')
for c in 'jq is not on PATH' 'cannot be read' 'not one JSON value' 'not a string' 'is empty' \
	'holds a line break or another control character' 'HOME is not set' 'tracker: is invalid' \
	'docs.tracker is not an object or null' 'non-empty string keyPattern' 'neither a string nor null' \
	'holds a key other than' 'a keyPattern of exactly none or invalid' 'tracker.jq' 'grep -E rejects' \
	'comments: is invalid' 'comments.jq' 'a style other than default, agentic or null' \
	'a key other than style and publicEntries'; do
	check_contains "$c" "$help_exit4" "--help's exit-4 entry names the cause: $c"
done
# A file jq cannot parse prints neither invalid line, so the sentence on them names a parsed file.
check_contains "A file jq parses that is not one JSON value" "$help_exit4" \
	"--help's exit-4 entry gives the two invalid lines only to a file jq parses"
help_order=$(printf '%s\n' "$help_report" | sed -n 's/^  \([a-z_]*\): .*/\1/p' | tr '\n' ' ')
check "scope config main ignored plans tracker comments key key_source " "$help_order" "--help's Report section lists tracker after plans and comments after tracker"
help_lookup=$(printf '%s\n' "$RC_OUT" | sed -n '/^Lookup:/,/^$/p')
for c in 'submodule' 'bare repository' 'main checkout has moved' 'no fallback'; do
	check_contains "$c" "$help_lookup" "--help's Lookup paragraph states the fallback's limit: $c"
done

# ── The list: five lines of four tab-separated fields ──────────────────────────────────
TAB=$(printf '\t')
LIST_EXPECTED="config${TAB}.claude/workflow.config.json${TAB}.claude/workflow.config.local.json${TAB}keep
rule${TAB}.claude/rules/<name>.md${TAB}.claude/rules/<name>.local.md${TAB}copy
text${TAB}CLAUDE.md${TAB}CLAUDE.local.md${TAB}copy
extension${TAB}.claude/workflow/<name>.md${TAB}.claude/workflow/<name>.local.md${TAB}copy
kit${TAB}.claude/skills/verifier-<name>/${TAB}.claude/skills/verifier-<name>/${TAB}copy"
check "$LIST_EXPECTED" "$(cat "$SCRIPTS/scope-files.tsv")" "scope-files.tsv holds exactly the five rows"
[ "$(tail -c 1 "$SCRIPTS/scope-files.tsv" | od -An -c | tr -d ' ')" = '\n' ]
record "scope-files.tsv ends with a newline" $?

# ── Usage errors exit 2 ────────────────────────────────────────────────────────────────
PLAIN="$T/plain"
mkdir -p "$PLAIN"
run
expect_exit "no --project-root is a usage error" 2
check_contains "Usage:" "$RC_ERR" "…and the usage goes to stderr"
run --project-root
expect_exit "--project-root without a value is a usage error" 2
run --project-root "$T/missing"
expect_exit "a missing --project-root is a usage error" 2
: >"$T/a-file"
run --project-root "$T/a-file"
expect_exit "a --project-root that is a file is a usage error" 2
run --project-root "$PLAIN" --bogus
expect_exit "an unknown flag is a usage error" 2
run --project-root "$PLAIN" stray
expect_exit "a stray argument is a usage error" 2

# ── Neither file: none, exit 0; --require exits 3 ──────────────────────────────────────
PLAINP=$(physical "$PLAIN")
run --project-root "$PLAIN"
expect_exit "no config in either scope exits 0" 0
expect_out "…and prints scope none, plans none and the key, nothing else" "scope: none
plans: none
tracker: none
comments: default
key: $(key_of "$PLAINP")
key_source: project-root"
run --project-root "$PLAIN" --config-only
expect_exit "--config-only with no config exits 0" 0
expect_out "…and prints only the scope" "scope: none"
run --project-root "$PLAIN" --require
expect_exit "--require with no config exits 3" 3
run --project-root "$PLAIN" --config-only --require
expect_exit "--require --config-only with no config exits 3" 3

# ── Project file only ──────────────────────────────────────────────────────────────────
PO="$T/project-only"
put_config "$PO" project '{"docs":{"tasks":"docs/tasks/"}}'
POP=$(physical "$PO")
run --project-root "$PO"
expect_exit "a project file alone exits 0" 0
expect_out "a project file alone resolves to project scope, in the fixed order" "scope: project
config: $POP/$PROJECT_FILE
plans: docs/tasks/
tracker: none
comments: default
key: $(key_of "$POP")
key_source: project-root"
run --project-root "$PO" --config-only
expect_out "--config-only prints scope and config only" "scope: project
config: $POP/$PROJECT_FILE"
run --project-root "$PO" --require
expect_exit "--require with a config exits 0" 0

# ── Personal file only ─────────────────────────────────────────────────────────────────
PE="$T/personal-only"
put_config "$PE" personal '{"docs":{"tasks":"docs/tasks/"}}'
PEP=$(physical "$PE")
run --project-root "$PE"
expect_out "a personal file alone resolves to personal scope" "scope: personal
config: $PEP/$PERSONAL_FILE
plans: docs/tasks/
tracker: none
comments: default
key: $(key_of "$PEP")
key_source: project-root"

# ── Both: the project file wins, the personal one is named as ignored ──────────────────
BO="$T/both"
put_config "$BO" project '{"docs":{"tasks":"docs/project/"}}'
put_config "$BO" personal '{"docs":{"tasks":"docs/personal/"}}'
BOP=$(physical "$BO")
run --project-root "$BO"
expect_out "both files: project wins, the personal file is ignored, plans come from the project file" "scope: project
config: $BOP/$PROJECT_FILE
ignored: $BOP/$PERSONAL_FILE
plans: docs/project/
tracker: none
comments: default
key: $(key_of "$BOP")
key_source: project-root"
run --project-root "$BO" --config-only
expect_out "--config-only on both files prints no ignored line" "scope: project
config: $BOP/$PROJECT_FILE"

# ── The hot path starts no external command ────────────────────────────────────────────
run_bare "" --config-only --project-root "$PO"
expect_exit "--config-only with an empty PATH on a project-only root exits 0" 0
expect_out "…and prints the project lines" "scope: project
config: $POP/$PROJECT_FILE"
check "" "$RC_ERR" "…with nothing on stderr"
run_bare "" --config-only --project-root "$PE"
expect_exit "--config-only with an empty PATH on a personal-only root exits 0" 0
expect_out "…and prints the personal lines" "scope: personal
config: $PEP/$PERSONAL_FILE"
check "" "$RC_ERR" "…with nothing on stderr"

# ── A root with a space ────────────────────────────────────────────────────────────────
SP="$T/with space"
put_config "$SP" personal '{"docs":{"tasks":null}}'
SPP=$(physical "$SP")
run --project-root "$SP"
expect_exit "a root with a space exits 0" 0
expect_out "a root with a space is printed whole" "scope: personal
config: $SPP/$PERSONAL_FILE
plans: none
tracker: none
comments: default
key: $(key_of "$SPP")
key_source: project-root"
SP2="$T/with space project"
put_config "$SP2" project '{}'
run --project-root "$SP2" --config-only
expect_out "a root with a space finds its project file" "scope: project
config: $(physical "$SP2")/$PROJECT_FILE"

# ── docs.tasks ─────────────────────────────────────────────────────────────────────────
DT="$T/tasks"
mkdir -p "$DT"
DTP=$(physical "$DT")
DTK=$(key_of "$DTP")
put_config "$DT" project '{"docs":{"tasks":null}}'
run --project-root "$DT"
expect_line "docs.tasks null is plans none" "plans: none"
put_config "$DT" project '{"docs":{}}'
run --project-root "$DT"
expect_line "an absent docs.tasks is plans none" "plans: none"
put_config "$DT" project '{}'
run --project-root "$DT"
expect_line "an absent docs is plans none" "plans: none"
put_config "$DT" project '{"docs":{"tasks":"docs/tasks/"}}'
run --project-root "$DT"
expect_line "a relative docs.tasks is printed as written" "plans: docs/tasks/"
put_config "$DT" project '{"docs":{"tasks":"uncommitted/"}}'
run --project-root "$DT"
expect_line "uncommitted/ is a relative directory, printed as written" "plans: uncommitted/"
put_config "$DT" project '{"docs":{"tasks":"uncommitted"}}'
run --project-root "$DT"
expect_exit "uncommitted exits 0" 0
expect_line "uncommitted is the store's tasks folder under HOME" "plans: $T/home/.claude-core-workflow/$DTK/tasks/"
uncommitted_out=$RC_OUT
CLAUDE_CONFIG_DIR="$T/elsewhere"
run --project-root "$DT"
check "$uncommitted_out" "$RC_OUT" "CLAUDE_CONFIG_DIR set elsewhere changes nothing"
unset CLAUDE_CONFIG_DIR
run --project-root "$DT"
check "$uncommitted_out" "$RC_OUT" "CLAUDE_CONFIG_DIR unset changes nothing"
CLAUDE_CONFIG_DIR="$T/config"
export CLAUDE_CONFIG_DIR
HOME="$T/home/"
run --project-root "$DT"
expect_line "a trailing slash on HOME is single-slashed" "plans: $T/home/.claude-core-workflow/$DTK/tasks/"
HOME="$T/home"

put_config "$DT" project '{"docs":{"tasks":"uncommitted "}}'
run --project-root "$DT"
expect_exit "uncommitted with a trailing space exits 0" 0
expect_line "…and is a relative path printed as written" "plans: uncommitted "
put_config "$DT" project '{"docs":{"tasks":"Uncommitted"}}'
run --project-root "$DT"
expect_exit "Uncommitted exits 0" 0
expect_line "…and is a relative path printed as written" "plans: Uncommitted"

put_config "$DT" project '{"docs":{"tasks":"none"}}'
run --project-root "$DT"
expect_exit "a folder named none exits 0" 0
expect_line "a folder named none is plans ./none, not the no-tasks word" "plans: ./none"
put_config "$DT" project '{"docs":{"tasks":"none/"}}'
run --project-root "$DT"
expect_line "none/ is printed as written" "plans: none/"
put_config "$DT" project '{"docs":{"tasks":null}}'
run --project-root "$DT"
expect_line "a null docs.tasks is still plans none" "plans: none"
put_config "$DT" project '{"docs":{"tasks":"./none"}}'
run --project-root "$DT"
expect_line "./none is printed as written" "plans: ./none"

# run_home <unset|empty> <args…> — runs the script with HOME unset or empty.
run_home() {
	rh_mode=$1
	shift
	(
		if [ "$rh_mode" = unset ]; then unset HOME; else HOME=""; export HOME; fi
		sh "$SCRIPT" "$@" >"$T/.stdout" 2>"$T/.stderr"
		printf '%s' "$?" >"$T/.status"
	)
	RC_STATUS=$(cat "$T/.status")
	capture
}
put_config "$DT" project '{"docs":{"tasks":"docs/tasks/"}}'
run_home unset --project-root "$DT"
expect_exit "HOME unset with a relative docs.tasks exits 0" 0
expect_line "…and prints plans as written" "plans: docs/tasks/"

# ── plans cannot be read: exit 4, every other line printed ─────────────────────────────
# expect_plans_error <label> <cause> [<tracker and comments lines>] — exit 4, every line but plans,
# one stderr line naming the cause. Without those lines the file itself was not read, so tracker and
# comments are omitted too.
TRACKER_COMMENTS_NONE="tracker: none
comments: default"
TRACKER_COMMENTS_INVALID="tracker: invalid
comments: invalid"
expect_plans_error() {
	expect_exit "$1 exits 4" 4
	if [ -n "$3" ]; then
		epe_want="scope: project
config: $DTP/$PROJECT_FILE
$3
key: $DTK
key_source: project-root"
	else
		epe_want="scope: project
config: $DTP/$PROJECT_FILE
key: $DTK
key_source: project-root"
	fi
	expect_out "$1 prints every line but plans" "$epe_want"
	[ -n "$RC_ERR" ] && [ "$(printf '%s\n' "$RC_ERR" | wc -l | tr -d ' ')" = 1 ]
	record "$1 writes one line on stderr" $? "stderr: $RC_ERR"
	check_contains "$2" "$RC_ERR" "$1 says on stderr: $2"
}
printf '%s\n' '{"docs": {' >"$DT/$PROJECT_FILE"
run --project-root "$DT"
expect_plans_error "a config that is not valid JSON" "jq cannot parse $DTP/$PROJECT_FILE"
check_absent "not one JSON value" "$RC_ERR" "a config jq cannot parse is not called a file of not one value"
# A parsed first value does not make the file parse: jq still fails on the second.
printf '%s' '{} {bad' >"$DT/$PROJECT_FILE"
run --project-root "$DT"
expect_plans_error "a config whose second value does not parse" "jq cannot parse $DTP/$PROJECT_FILE"
check_absent "not one JSON value" "$RC_ERR" "…and is not called a file of not one value"
printf '%s\n' '{"docs":{"tasks":"a"}} {"docs":{"tasks":"b"}}' >"$DT/$PROJECT_FILE"
run --project-root "$DT"
expect_plans_error "a config of two JSON values" "is not one JSON value" "$TRACKER_COMMENTS_INVALID"
: >"$DT/$PROJECT_FILE"
run --project-root "$DT"
expect_plans_error "an empty config" "is not one JSON value" "$TRACKER_COMMENTS_INVALID"
printf ' \n\t\n' >"$DT/$PROJECT_FILE"
run --project-root "$DT"
expect_plans_error "a whitespace-only config" "is not one JSON value" "$TRACKER_COMMENTS_INVALID"
if [ "$(id -u)" -ne 0 ]; then
	put_config "$DT" project '{"docs":{"tasks":"docs/tasks/"}}'
	chmod 000 "$DT/$PROJECT_FILE"
	run --project-root "$DT"
	chmod 644 "$DT/$PROJECT_FILE"
	expect_plans_error "an unreadable config" "cannot be read"
fi
put_config "$DT" project '{"docs":{"tasks":5}}'
run --project-root "$DT"
expect_plans_error "a docs.tasks that is not a string" "docs.tasks in $DTP/$PROJECT_FILE is not a string" "$TRACKER_COMMENTS_NONE"
put_config "$DT" project '{"docs":{"tasks":""}}'
run --project-root "$DT"
expect_plans_error "an empty docs.tasks" "docs.tasks in $DTP/$PROJECT_FILE is empty" "$TRACKER_COMMENTS_NONE"
for v in 'uncommitted\n' 'docs/\n' 'a\nb' 'a\rb'; do
	put_config "$DT" project "{\"docs\":{\"tasks\":\"$v\"}}"
	run --project-root "$DT"
	v_label=$(printf '%s' "$v" | sed -e 's/\\n/<LF>/g' -e 's/\\r/<CR>/g')
	expect_plans_error "a docs.tasks of $v_label" "docs.tasks in $DTP/$PROJECT_FILE holds a line break or another control character" "$TRACKER_COMMENTS_NONE"
done
for v in 'a\u0000b' '\u0000' 'a\tb' 'a\u007fb'; do
	put_config "$DT" project "{\"docs\":{\"tasks\":\"$v\"}}"
	run --project-root "$DT"
	expect_plans_error "a docs.tasks of $v" "docs.tasks in $DTP/$PROJECT_FILE holds a line break or another control character" "$TRACKER_COMMENTS_NONE"
done
printf '%s\n' '{"docs":{"tasks":"docs/my plans/"}}' >"$DT/$PROJECT_FILE"
run --project-root "$DT"
expect_exit "a docs.tasks with a space exits 0" 0
expect_line "…and is printed as written" "plans: docs/my plans/"
put_config "$DT" project '{"docs":{"tasks":"uncommitted"}}'
run_home unset --project-root "$DT"
expect_plans_error "HOME unset with docs.tasks uncommitted" "HOME is not set" "$TRACKER_COMMENTS_NONE"
run_home empty --project-root "$DT"
expect_plans_error "HOME empty with docs.tasks uncommitted" "HOME is not set" "$TRACKER_COMMENTS_NONE"
printf '%s\n' '{"docs": {' >"$DT/$PROJECT_FILE"
run --project-root "$DT" --config-only
expect_exit "--config-only does not read the JSON" 0

NOJQ="$T/nojq-bin"
mkdir -p "$NOJQ"
for tool in git tr sed; do
	ln -s "$(command -v "$tool")" "$NOJQ/$tool"
done
put_config "$DT" project '{"docs":{"tasks":"docs/tasks/"}}'
run_bare "$NOJQ" --project-root "$DT"
expect_plans_error "a config without jq on PATH" "jq is not on PATH"
run_bare "$NOJQ" --project-root "$PLAIN"
expect_exit "no config needs no jq" 0
expect_line "…and plans is none" "plans: none"

# ── docs.tracker: the tracker line follows plans ───────────────────────────────────────
TR="$T/tracker"
mkdir -p "$TR"
TRP=$(physical "$TR")
TRK=$(key_of "$TRP")
# tracker_cfg <json value> — a project config with docs.tasks set and docs.tracker the value.
tracker_cfg() { put_config "$TR" project "{\"docs\":{\"tasks\":\"docs/tasks/\",\"tracker\":$1}}"; }
# expect_tracker_set <label> <pattern> — exit 0, the pattern on the tracker line, in the fixed order.
expect_tracker_set() {
	expect_exit "$1 exits 0" 0
	expect_out "$1 prints the pattern after plans" "scope: project
config: $TRP/$PROJECT_FILE
plans: docs/tasks/
tracker: $2
comments: default
key: $TRK
key_source: project-root"
	check "" "$RC_ERR" "$1 writes nothing on stderr"
}
tracker_cfg '{"keyPattern":"[A-Z]+-[0-9]+","read":"Read it.","create":null}'
run --project-root "$TR"
expect_tracker_set "a set docs.tracker" "[A-Z]+-[0-9]+"
tracker_cfg '{"keyPattern":"[A-Z]+-[0-9]+","read":"Read it."}'
run --project-root "$TR"
expect_tracker_set "a docs.tracker without create" "[A-Z]+-[0-9]+"
tracker_cfg '{"create":"Make one.","read":"Read it.","keyPattern":"T-[0-9]+"}'
run --project-root "$TR"
expect_tracker_set "a docs.tracker with a create string, keys in any order" "T-[0-9]+"
tracker_cfg '{"keyPattern":"T-[0-9]+","read":"Read it.","create":""}'
run --project-root "$TR"
expect_tracker_set "a docs.tracker with an empty create" "T-[0-9]+"
tracker_cfg '{"keyPattern":"-v","read":"Read it."}'
run --project-root "$TR"
expect_tracker_set "a pattern that begins with a dash is grep's pattern, not an option" "-v"
tracker_cfg '{"keyPattern":"(invalid)","read":"Read it."}'
run --project-root "$TR"
expect_tracker_set "a pattern of invalid in parentheses" "(invalid)"
tracker_cfg '{"keyPattern":" T-1 ","read":"Read it."}'
run --project-root "$TR"
expect_tracker_set "a pattern with a leading and a trailing space" " T-1 "
tracker_cfg '{"keyPattern":"(none)","read":"Read it."}'
run --project-root "$TR"
expect_tracker_set "a pattern of none in parentheses" "(none)"
tracker_cfg '{"keyPattern":"none ","read":"Read it."}'
run --project-root "$TR"
expect_tracker_set "a pattern of none and a space" "none "
tracker_cfg 'null'
run --project-root "$TR"
expect_tracker_set "a docs.tracker of null" "none"
put_config "$TR" project '{"docs":{"tasks":"docs/tasks/"}}'
run --project-root "$TR"
expect_tracker_set "an absent docs.tracker" "none"
put_config "$TR" project '{}'
run --project-root "$TR"
expect_line "an absent docs is tracker none" "tracker: none"
put_config "$TR" project '{"docs":null}'
run --project-root "$TR"
expect_line "a docs of null is tracker none" "tracker: none"
put_config "$TR" project '{"docs":{"tasks":null,"tracker":{"keyPattern":"T-[0-9]+","read":"Read it."}}}'
run --project-root "$TR"
expect_exit "a tracker without a tasks folder exits 0" 0
expect_out "…and prints plans none, then the pattern" "scope: project
config: $TRP/$PROJECT_FILE
plans: none
tracker: T-[0-9]+
comments: default
key: $TRK
key_source: project-root"

# A pattern of shell syntax is printed byte for byte, and nothing in it runs.
printf '{"docs":{"tasks":"docs/tasks/","tracker":{"keyPattern":"a b \\"q\\" '"'"'$(touch %s/pwned)'"'"' \\\\d `touch %s/pwned2` ${HOME}","read":"r"}}}\n' \
	"$T" "$T" >"$TR/$PROJECT_FILE"
want_pattern=$(jq -r '.docs.tracker.keyPattern' "$TR/$PROJECT_FILE")
check_contains '$(touch' "$want_pattern" "the hostile fixture holds a command substitution"
check_contains '\d' "$want_pattern" "…and a backslash"
check_contains '"q"' "$want_pattern" "…and double quotes"
run --project-root "$TR"
expect_tracker_set "a pattern of spaces, quotes, \$(…), backticks and a backslash" "$want_pattern"
[ ! -e "$T/pwned" ] && [ ! -e "$T/pwned2" ]
record "…and nothing in it was executed" $?

# expect_tracker_error <label> <reason> — exit 4, tracker: invalid, one stderr line with the reason.
expect_tracker_error() {
	expect_exit "$1 exits 4" 4
	expect_out "$1 prints tracker: invalid and every other line" "scope: project
config: $TRP/$PROJECT_FILE
plans: docs/tasks/
tracker: invalid
comments: default
key: $TRK
key_source: project-root"
	[ -n "$RC_ERR" ] && [ "$(printf '%s\n' "$RC_ERR" | wc -l | tr -d ' ')" = 1 ]
	record "$1 writes one line on stderr" $? "stderr: $RC_ERR"
	check_contains "tracker: invalid, docs.tracker in $TRP/$PROJECT_FILE: $2" "$RC_ERR" "$1 says on stderr: $2"
}
while IFS='|' read -r tv_value tv_reason; do
	[ -n "$tv_value" ] || continue
	tracker_cfg "$tv_value"
	run --project-root "$TR"
	expect_tracker_error "a docs.tracker of $tv_value" "$tv_reason"
done <<'CASES'
"ABC-1"|the value is a string, not an object or null
5|the value is a number, not an object or null
[]|the value is an array, not an object or null
false|the value is a boolean, not an object or null
{}|keyPattern is missing
{"read":"r"}|keyPattern is missing
{"keyPattern":5,"read":"r"}|keyPattern is not a string
{"keyPattern":null,"read":"r"}|keyPattern is not a string
{"keyPattern":"","read":"r"}|keyPattern is empty
{"keyPattern":"none","read":"r"}|keyPattern is none, which reads as no tracker
{"keyPattern":"none"}|keyPattern is none, which reads as no tracker
{"keyPattern":"invalid","read":"r"}|keyPattern is invalid, which reads as an invalid tracker
{"keyPattern":"a(","read":"r"}|keyPattern is not a pattern grep -E accepts
{"keyPattern":"*a","read":"r"}|keyPattern is not a pattern grep -E accepts
{"keyPattern":"-x(","read":"r"}|keyPattern is not a pattern grep -E accepts
{"keyPattern":"T"}|read is missing
{"keyPattern":"T","read":["r"]}|read is not a string
{"keyPattern":"T","read":""}|read is empty
{"keyPattern":"T","read":"r","create":5}|create is neither a string nor null
{"keyPattern":"T","read":"r","create":{}}|create is neither a string nor null
{"keyPattern":"T","read":"r","create":false}|create is neither a string nor null
{"keyPattern":"T","read":"r","url":"x"}|unknown key "url"
{"keyPattern":"T","read":"r","a\nb":1}|unknown key "a\nb"
{"keyPattern":"T\nU","read":"r"}|keyPattern holds a line break or another control character
{"keyPattern":"T\r","read":"r"}|keyPattern holds a line break or another control character
{"keyPattern":"T\u007f","read":"r"}|keyPattern holds a line break or another control character
{"keyPattern":"T","read":"r\u0000"}|read holds a line break or another control character
{"keyPattern":"T","read":"r\n"}|read holds a line break or another control character
{"keyPattern":"T","read":"r","create":"c\td"}|create holds a line break or another control character
{"read":"r","x":1}|keyPattern is missing
{"keyPattern":"T","read":"","create":5}|read is empty
{"keyPattern":"T","read":"r","create":5,"x":1}|create is neither a string nor null
{"keyPattern":"T\n","read":"r","x":1}|unknown key "x"
CASES

# A docs or a config that is not an object holds no readable tracker: plans is omitted, tracker is
# invalid. A config that is not an object holds no readable comments either.
for tv_cfg in '{"docs":"x"}|docs is not an object|default|2' '[1]|the config is not a JSON object|invalid|3'; do
	tv_json=${tv_cfg%%|*}
	tv_rest=${tv_cfg#*|}
	tv_reason=${tv_rest%%|*}
	tv_rest=${tv_rest#*|}
	tv_comments=${tv_rest%%|*}
	put_config "$TR" project "$tv_json"
	run --project-root "$TR"
	expect_exit "a config of $tv_json exits 4" 4
	expect_out "…and prints no plans line, tracker: invalid and comments: $tv_comments" "scope: project
config: $TRP/$PROJECT_FILE
tracker: invalid
comments: $tv_comments
key: $TRK
key_source: project-root"
	check "${tv_rest#*|}" "$(printf '%s\n' "$RC_ERR" | wc -l | tr -d ' ')" "…with one stderr line for each"
	check_contains "tracker: invalid, docs.tracker in $TRP/$PROJECT_FILE: $tv_reason" "$RC_ERR" "…the tracker's naming why"
done
check_contains "comments: invalid, comments in $TRP/$PROJECT_FILE: the config is not a JSON object" "$RC_ERR" \
	"…and a config that is not an object names it for comments too"
put_config "$TR" project '{"docs":{"tasks":5,"tracker":5}}'
run --project-root "$TR"
expect_exit "both lines unreadable exits 4" 4
check 2 "$(printf '%s\n' "$RC_ERR" | wc -l | tr -d ' ')" "…with one stderr line for each"
expect_no_key "…and no plans line" "plans:"
expect_line "…and tracker: invalid" "tracker: invalid"
printf '%s\n' '{"docs": {' >"$TR/$PROJECT_FILE"
run --project-root "$TR"
expect_exit "a config that is not JSON exits 4" 4
expect_no_key "…and prints no tracker line" "tracker:"
expect_no_key "…and no comments line" "comments:"
check 1 "$(printf '%s\n' "$RC_ERR" | wc -l | tr -d ' ')" "…with one stderr line"
check_contains "tracker: and comments: not read" "$RC_ERR" "…that names the tracker and comments lines too"
tracker_cfg '{"keyPattern":"T-[0-9]+","read":"Read it."}'
run --project-root "$TR" --config-only
expect_out "--config-only prints no tracker line" "scope: project
config: $TRP/$PROJECT_FILE"
tracker_cfg '5'
run --project-root "$TR" --config-only
expect_exit "--config-only with an invalid docs.tracker exits 0" 0
check "" "$RC_ERR" "…with nothing on stderr"

# ── tracker.jq: the one definition, and the lookup and the validator agree ──────────────
NOFILTER="$T/nofilter"
mkdir -p "$NOFILTER"
cp "$SCRIPTS/resolve-config.sh" "$SCRIPTS/_repo-key.sh" "$SCRIPTS/_tracker-pattern.sh" "$SCRIPTS/scope-files.tsv" "$NOFILTER/"
tracker_cfg '{"keyPattern":"T","read":"r"}'
sh "$NOFILTER/resolve-config.sh" --project-root "$TR" >"$T/.stdout" 2>"$T/.stderr"
RC_STATUS=$?
capture
expect_exit "a lookup without tracker.jq beside it" 4
expect_no_key "…prints no tracker line" "tracker:"
expect_no_key "…nor, without comments.jq, a comments line" "comments:"
expect_line "…and still prints plans" "plans: docs/tasks/"
check_contains "tracker.jq" "$RC_ERR" "…and names the filter on stderr"
check_contains "comments.jq" "$RC_ERR" "…and names the comments filter on stderr"
TRACKER_JQ="$SCRIPTS/tracker.jq"
for tj_script in resolve-config.sh validate-config.sh; do
	check_contains 'tracker.jq' "$(cat "$SCRIPTS/$tj_script")" "$tj_script runs tracker.jq"
	for tj_rule in 'keyPattern is missing' 'which reads as no tracker' 'unknown key \(' 'read is empty' \
		'keyPattern is empty' 'not an object or null"'; do
		if grep -qF -- "$tj_rule" "$SCRIPTS/$tj_script"; then
			fail=$((fail + 1))
			echo "FAIL: $tj_script holds no copy of a tracker rule, found: $tj_rule"
		else
			pass=$((pass + 1))
		fi
	done
done
# verdicts <config file> — "<lookup verdict> <validator verdict>", each none, set, invalid or omitted,
# the validator's refused when it prints config_parses: no.
verdicts() {
	vd_look=$(sh "$SCRIPT" --project-root "$TR" 2>/dev/null | sed -n 's/^tracker: //p')
	case "$vd_look" in
		none|invalid) ;;
		"") vd_look=omitted ;;
		*) vd_look=set ;;
	esac
	vd_val=$(sh "$SCRIPTS/validate-config.sh" --config "$1" --plugin-root "$PLUGIN" 2>/dev/null \
		| sed -n -e 's/^config_parses: no$/refused/p' -e 's/^tracker: \([a-z]*\).*/\1/p')
	printf '%s %s' "$vd_look" "${vd_val:-omitted}"
}
while IFS= read -r av_raw; do
	[ -n "$av_raw" ] || continue
	printf '%b' "$av_raw" >"$TR/$PROJECT_FILE"
	av_got=$(verdicts "$TR/$PROJECT_FILE")
	check "${av_got#* } ${av_got#* }" "$av_got" "the lookup and the validator agree on: $av_raw"
	av_lines=$(jq -r -s -f "$TRACKER_JQ" "$TR/$PROJECT_FILE" 2>/dev/null)
	check 1 "$(printf '%s\n' "$av_lines" | wc -l | tr -d ' ')" "tracker.jq prints one line for: $av_raw"
	case "$av_lines" in
		none|"set$TAB"?*|"invalid$TAB"?*) pass=$((pass + 1)) ;;
		*) fail=$((fail + 1)); echo "FAIL: tracker.jq prints none, set<TAB>… or invalid<TAB>… for: $av_raw (got: $av_lines)" ;;
	esac
done <<'CASES'
{"docs":{"tracker":{"keyPattern":"T-[0-9]+","read":"r"}}}
{"docs":{"tracker":{"keyPattern":"-v","read":"r"}}}
{"docs":{"tracker":null}}
{"docs":null}
{}
{"docs":{"tracker":{"keyPattern":"a(","read":"r"}}}
{"docs":{"tracker":{"keyPattern":"*a","read":"r"}}}
{"docs":{"tracker":{"keyPattern":"a(\\n","read":"r"}}}
{"docs":{"tracker":{"keyPattern":"none","read":"r"}}}
{"docs":{"tracker":{"keyPattern":"invalid","read":"r"}}}
{"docs":{"tracker":{"keyPattern":"T","read":"r","x":1}}}
{"docs":{"tracker":{"keyPattern":"T","read":"r","a\\nb":1}}}
{"docs":{"tracker":{"keyPattern":"T","read":"r\\u0000"}}}
{"docs":{"tracker":{"keyPattern":"T","read":"r","create":"c\\td"}}}
{"docs":{"tracker":"T-1"}}
{"docs":"x"}
[1]
CASES
for nv_raw in '{} {}' '\n' ''; do
	printf '%b' "$nv_raw" >"$TR/$PROJECT_FILE"
	check "invalid refused" "$(verdicts "$TR/$PROJECT_FILE")" \
		"a file of not one JSON value is invalid to the lookup and does not parse to the validator: '$nv_raw'"
	check "invalid${TAB}the config is not one JSON value" "$(jq -r -s -f "$TRACKER_JQ" "$TR/$PROJECT_FILE" 2>/dev/null)" \
		"tracker.jq prints one invalid line for: '$nv_raw'"
done

# ── comments: the comments line follows tracker ────────────────────────────────────────
CM="$T/comments"
mkdir -p "$CM"
CMP=$(physical "$CM")
CMK=$(key_of "$CMP")
# expect_comments <label> <default|agentic> — exit 0, the mode on the comments line, in the fixed order.
expect_comments() {
	expect_exit "$1 exits 0" 0
	expect_out "$1 prints comments: $2 after tracker" "scope: project
config: $CMP/$PROJECT_FILE
plans: docs/tasks/
tracker: none
comments: $2
key: $CMK
key_source: project-root"
	check "" "$RC_ERR" "$1 writes nothing on stderr"
}
while IFS='|' read -r cv_value cv_mode; do
	[ -n "$cv_value" ] || continue
	if [ "$cv_value" = absent ]; then
		put_config "$CM" project '{"docs":{"tasks":"docs/tasks/"}}'
	else
		put_config "$CM" project "{\"docs\":{\"tasks\":\"docs/tasks/\"},\"comments\":$cv_value}"
	fi
	run --project-root "$CM"
	expect_comments "a comments of $cv_value" "$cv_mode"
done <<'CASES'
absent|default
null|default
{}|default
{"style":null}|default
{"style":"default"}|default
{"publicEntries":null}|default
{"style":"default","publicEntries":["src/*.ts"]}|default
{"style":"agentic"}|agentic
{"style":"agentic","publicEntries":null}|agentic
{"style":"agentic","publicEntries":[]}|agentic
{"publicEntries":["src/index.ts","packages/*/src/**/index.ts"],"style":"agentic"}|agentic
CASES
check_contains "src/index.ts" "$(jq -r -s -f "$SCRIPTS/comments.jq" "$CM/$PROJECT_FILE")" \
	"comments.jq gives the globs of an agentic comments that the lookup does not print"

# expect_comments_error <label> <reason> — exit 4, comments: invalid, one stderr line with the reason.
expect_comments_error() {
	expect_exit "$1 exits 4" 4
	expect_out "$1 prints comments: invalid and every other line" "scope: project
config: $CMP/$PROJECT_FILE
plans: docs/tasks/
tracker: none
comments: invalid
key: $CMK
key_source: project-root"
	[ -n "$RC_ERR" ] && [ "$(printf '%s\n' "$RC_ERR" | wc -l | tr -d ' ')" = 1 ]
	record "$1 writes one line on stderr" $? "stderr: $RC_ERR"
	check "resolve-config.sh: comments: invalid, comments in $CMP/$PROJECT_FILE: $2" "$RC_ERR" "$1 says on stderr: $2"
}
while IFS='|' read -r cv_value cv_reason; do
	[ -n "$cv_value" ] || continue
	put_config "$CM" project "{\"docs\":{\"tasks\":\"docs/tasks/\"},\"comments\":$cv_value}"
	run --project-root "$CM"
	expect_comments_error "a comments of $cv_value" "$cv_reason"
done <<'CASES'
"agentic"|comments is a string, not an object or null
5|comments is a number, not an object or null
[]|comments is an array, not an object or null
false|comments is a boolean, not an object or null
{"style":"Agentic"}|style is not default, agentic or null
{"style":5}|style is not default, agentic or null
{"style":false}|style is not default, agentic or null
{"publicEntries":"src/*.ts"}|publicEntries is not a list or null
{"publicEntries":{}}|publicEntries is not a list or null
{"publicEntries":false}|publicEntries is not a list or null
{"publicEntries":[5]}|item 1 of publicEntries is not a string
{"publicEntries":[null]}|item 1 of publicEntries is not a string
{"publicEntries":["a",""]}|item 2 of publicEntries is empty
{"publicEntries":["a\nb"]}|item 1 of publicEntries holds a line break or another control character
{"publicEntries":["a\r"]}|item 1 of publicEntries holds a line break or another control character
{"publicEntries":["a\tb"]}|item 1 of publicEntries holds a line break or another control character
{"publicEntries":["a\u0000"]}|item 1 of publicEntries holds a line break or another control character
{"publicEntries":["a\u007f"]}|item 1 of publicEntries holds a line break or another control character
{"publicEntries":["ok",5,""]}|item 2 of publicEntries is not a string
{"publicEntries":["",5]}|item 1 of publicEntries is empty
{"style":"agentic","x":1}|unknown key "x"
{"a\nb":1}|unknown key "a\nb"
{"style":5,"publicEntries":5,"x":1}|style is not default, agentic or null
{"publicEntries":5,"x":1}|publicEntries is not a list or null
{"publicEntries":[""],"x":1}|item 1 of publicEntries is empty
CASES
put_config "$CM" project '{"docs":{"tasks":"docs/tasks/","tracker":5},"comments":5}'
run --project-root "$CM"
expect_exit "an invalid tracker and an invalid comments exit 4" 4
expect_line "…with tracker: invalid" "tracker: invalid"
expect_line "…and comments: invalid" "comments: invalid"
check 2 "$(printf '%s\n' "$RC_ERR" | wc -l | tr -d ' ')" "…with one stderr line for each"
printf '%s\n' '{} {}' >"$CM/$PROJECT_FILE"
check "invalid${TAB}the config is not one JSON value" "$(jq -r -s -f "$SCRIPTS/comments.jq" "$CM/$PROJECT_FILE")" \
	"comments.jq names a file of two values"
NOCOMMENTSJQ="$T/nofilter-comments"
mkdir -p "$NOCOMMENTSJQ"
cp "$SCRIPTS/resolve-config.sh" "$SCRIPTS/_repo-key.sh" "$SCRIPTS/_tracker-pattern.sh" "$SCRIPTS/scope-files.tsv" "$SCRIPTS/tracker.jq" "$NOCOMMENTSJQ/"
put_config "$CM" project '{"docs":{"tasks":"docs/tasks/"},"comments":{"style":"agentic"}}'
sh "$NOCOMMENTSJQ/resolve-config.sh" --project-root "$CM" >"$T/.stdout" 2>"$T/.stderr"
RC_STATUS=$?
capture
expect_exit "a lookup with tracker.jq and without comments.jq beside it" 4
expect_out "…omits the comments line only" "scope: project
config: $CMP/$PROJECT_FILE
plans: docs/tasks/
tracker: none
key: $CMK
key_source: project-root"
check_contains "comments: not read, " "$RC_ERR" "…and says on stderr why the line is omitted"
check_contains "/nofilter-comments/comments.jq could not be run" "$RC_ERR" "…and names the filter on stderr"
run_bare "$NOJQ" --project-root "$CM"
expect_no_key "a config without jq on PATH prints no comments line" "comments:"
check_contains "tracker: and comments: not read" "$RC_ERR" "…and its stderr line names the comments line"

# ── comments.jq: the one definition, and the lookup and the validator agree ─────────────
for cj_script in resolve-config.sh validate-config.sh; do
	check_contains 'comments.jq' "$(cat "$SCRIPTS/$cj_script")" "$cj_script runs comments.jq"
	for cj_rule in 'style is not default' 'publicEntries is not a list' 'of publicEntries' \
		'item_fault' 'comments_keys' '"agentic"'; do
		if grep -qF -- "$cj_rule" "$SCRIPTS/$cj_script"; then
			fail=$((fail + 1))
			echo "FAIL: $cj_script holds no copy of a comments rule, found: $cj_rule"
		else
			pass=$((pass + 1))
		fi
	done
done
# comment_modes <config file> — "<lookup mode> <validator mode>", each default, agentic, invalid or
# omitted, the validator's refused when it prints config_parses: no.
comment_modes() {
	cm_look=$(sh "$SCRIPT" --project-root "$CM" 2>/dev/null | sed -n 's/^comments: //p')
	cm_val=$(sh "$SCRIPTS/validate-config.sh" --config "$1" --plugin-root "$PLUGIN" 2>/dev/null \
		| sed -n -e 's/^config_parses: no$/refused/p' -e 's/^comments: \([a-z]*\).*/\1/p')
	printf '%s %s' "${cm_look:-omitted}" "${cm_val:-omitted}"
}
while IFS= read -r cm_raw; do
	[ -n "$cm_raw" ] || continue
	printf '%b' "$cm_raw" >"$CM/$PROJECT_FILE"
	cm_got=$(comment_modes "$CM/$PROJECT_FILE")
	check "${cm_got#* } ${cm_got#* }" "$cm_got" "the lookup and the validator agree on: $cm_raw"
	cm_lines=$(jq -r -s -f "$SCRIPTS/comments.jq" "$CM/$PROJECT_FILE" 2>/dev/null)
	check 1 "$(printf '%s\n' "$cm_lines" | wc -l | tr -d ' ')" "comments.jq prints one line for: $cm_raw"
	case "$cm_lines" in
		default|"agentic$TAB["*|"invalid$TAB"?*) pass=$((pass + 1)) ;;
		*) fail=$((fail + 1)); echo "FAIL: comments.jq prints default, agentic<TAB>[… or invalid<TAB>… for: $cm_raw (got: $cm_lines)" ;;
	esac
done <<'CASES'
{}
{"comments":null}
{"comments":{"style":"default","publicEntries":["a/**"]}}
{"comments":{"style":"agentic"}}
{"comments":{"style":"agentic","publicEntries":["src/*.ts"]}}
{"comments":"agentic"}
{"comments":{"style":"x"}}
{"comments":{"publicEntries":"x"}}
{"comments":{"publicEntries":["a\\nb"]}}
{"comments":{"style":"agentic","a\\nb":1}}
[1]
CASES
for nv_raw in '{} {}' '\n' ''; do
	printf '%b' "$nv_raw" >"$CM/$PROJECT_FILE"
	check "invalid refused" "$(comment_modes "$CM/$PROJECT_FILE")" \
		"a file of not one JSON value is invalid to the lookup and does not parse to the validator: '$nv_raw'"
	check "invalid${TAB}the config is not one JSON value" "$(jq -r -s -f "$SCRIPTS/comments.jq" "$CM/$PROJECT_FILE" 2>/dev/null)" \
		"comments.jq prints one invalid line for: '$nv_raw'"
done

# ── A git repository, a linked worktree, and subdirectory roots ────────────────────────
M="$T/main"
git_project "$M"
MP=$(physical "$M")
git -C "$M" worktree add -q -b wt "$T/wt" 2>/dev/null
WT="$T/wt"
WTP=$(physical "$WT")
MK=$(key_of "$MP")

run --project-root "$WT"
expect_out "a linked worktree with no config anywhere is none" "scope: none
plans: none
tracker: none
comments: default
key: $MK
key_source: git-common-dir"

put_config "$M" personal '{"docs":{"tasks":"uncommitted"}}'
run --project-root "$M"
expect_line "the main checkout's personal file resolves in the main checkout" "scope: personal"
expect_no_key "…with no main line there" "main:"
run --project-root "$WT"
expect_exit "a linked worktree reading the main checkout's personal file exits 0" 0
expect_out "…resolves to personal scope with config and main naming the main checkout" "scope: personal
config: $MP/$PERSONAL_FILE
main: $MP
plans: $T/home/.claude-core-workflow/$MK/tasks/
tracker: none
comments: default
key: $MK
key_source: git-common-dir"
run --project-root "$WT" --config-only
expect_out "--config-only in the worktree prints the main line" "scope: personal
config: $MP/$PERSONAL_FILE
main: $MP"

# --path without --scope on a main: result: a file absent from the worktree and present in the
# main checkout is named there, absolute; a copy in the worktree wins.
mkdir -p "$M/.claude/rules" "$M/.claude/skills/verifier-app"
printf 'rule\n' >"$M/.claude/rules/web.local.md"
run --project-root "$WT" --path rule --name web
expect_exit "--path rule in a worktree whose rule file is only the main checkout's exits 0" 0
expect_out "…and prints the main checkout's rule file, absolute" "$MP/.claude/rules/web.local.md"
run --project-root "$WT" --path kit --name app
expect_out "--path kit in that worktree prints the main checkout's kit folder, absolute" "$MP/.claude/skills/verifier-app/"
run --project-root "$WT" --path config
expect_out "--path config in that worktree prints the main checkout's config, absolute" "$MP/$PERSONAL_FILE"
run --project-root "$WT" --path rule --name other
expect_out "--path rule for a file in neither checkout prints the relative path" ".claude/rules/other.local.md"
run --project-root "$WT" --path rule --name web --scope personal
expect_out "--path rule with --scope personal prints the relative path" ".claude/rules/web.local.md"
run --project-root "$WT" --path rule --name web --scope personal --require
expect_out "…with --require too" ".claude/rules/web.local.md"
mkdir -p "$WT/.claude/rules"
printf 'rule\n' >"$WT/.claude/rules/web.local.md"
run --project-root "$WT" --path rule --name web
expect_out "--path rule in a worktree holding its own copy prints the relative path" ".claude/rules/web.local.md"
rm -f "$WT/.claude/rules/web.local.md" "$M/.claude/rules/web.local.md"
rmdir "$WT/.claude/rules" "$WT/.claude" "$M/.claude/rules" "$M/.claude/skills/verifier-app" "$M/.claude/skills"

sh "$PLAN_STORE" inspect --project-root "$M" >"$T/.ps" 2>/dev/null
ps_key=$(sed -n 's#^store: .*/\([^/]*\)/tasks$#\1#p' "$T/.ps")
run --project-root "$M"
expect_line "key equals plan-store's key in the main checkout" "key: $ps_key"
sh "$PLAN_STORE" inspect --project-root "$WT" >"$T/.ps" 2>/dev/null
ps_key_wt=$(sed -n 's#^store: .*/\([^/]*\)/tasks$#\1#p' "$T/.ps")
run --project-root "$WT"
expect_line "key equals plan-store's key in a linked worktree" "key: $ps_key_wt"
[ -n "$ps_key" ] && [ "$ps_key" = "$ps_key_wt" ]
record "…and plan-store's two keys are one non-empty key" $? "main=$ps_key wt=$ps_key_wt"

# A project file inside the worktree is its own; the personal file of the main checkout is not read.
put_config "$WT" project '{"docs":{"tasks":"docs/tasks/"}}'
run --project-root "$WT"
expect_out "a linked worktree holding its own project file resolves there, with no main line" "scope: project
config: $WTP/$PROJECT_FILE
plans: docs/tasks/
tracker: none
comments: default
key: $MK
key_source: git-common-dir"
rm -f "$WT/$PROJECT_FILE"

# Subdirectory roots: the config sits under the subdirectory, and a worktree's twin of it falls back
# to the main checkout's twin.
mkdir -p "$M/app" "$WT/app"
run --project-root "$M/app"
expect_line "a subdirectory root does not read the repository top's config" "scope: none"
put_config "$M/app" project '{"docs":{"tasks":"docs/tasks/"}}'
run --project-root "$M/app"
expect_out "a subdirectory root in the main checkout reads its own project file" "scope: project
config: $MP/app/$PROJECT_FILE
plans: docs/tasks/
tracker: none
comments: default
key: $(key_of "$MP/app")
key_source: git-common-dir"
rm -f "$M/app/$PROJECT_FILE"
put_config "$M/app" personal '{"docs":{"tasks":"docs/tasks/"}}'
run --project-root "$WT/app"
expect_out "a subdirectory root in a linked worktree falls back to the main checkout's twin" "scope: personal
config: $MP/app/$PERSONAL_FILE
main: $MP/app
plans: docs/tasks/
tracker: none
comments: default
key: $(key_of "$MP/app")
key_source: git-common-dir"
sh "$PLAN_STORE" inspect --project-root "$WT/app" >"$T/.ps" 2>/dev/null
expect_line "…and its key equals plan-store's for that root" \
	"key: $(sed -n 's#^store: .*/\([^/]*\)/tasks$#\1#p' "$T/.ps")"

# A main checkout whose git directory sits elsewhere is not a linked worktree: the git directory's
# parent is not a checkout, so its personal file is not read.
SEPW="$T/sep-work"
mkdir -p "$T/sep"
git init -q --separate-git-dir "$T/sep/.git" "$SEPW"
put_config "$T/sep" personal '{"docs":{"tasks":"docs/tasks/"}}'
run --project-root "$SEPW"
expect_out "a --separate-git-dir main checkout does not read its git directory's parent" "scope: none
plans: none
tracker: none
comments: default
key: $(key_of "$(physical "$T/sep")")
key_source: git-common-dir"

# GIT_DIR in the environment does not make a plain directory a linked worktree.
(GIT_DIR="$M/.git"; export GIT_DIR; sh "$SCRIPT" --config-only --project-root "$PLAIN" >"$T/.stdout" 2>"$T/.stderr")
capture
expect_out "GIT_DIR naming a repository with a personal file leaves a plain root at none" "scope: none"

M2="$T/main2"
git_project "$M2"
git -C "$M2" worktree add -q -b wt2 "$T/wt2" 2>/dev/null
WT2="$T/wt2"
mkdir -p "$M2/sub"

# ── The neither-file branch starts no external command outside a linked worktree ──────
STUB="$T/stub-bin"
STUB_LOG="$T/stub.log"
mkdir -p "$STUB"
for tool in git basename dirname sed cat jq tr cmp cp awk grep cut head tail wc readlink mkdir ls \
	env expr pwd printf test [ sh uname id; do
	{
		printf '%s\n' '#!/bin/sh'
		printf '%s\n' "printf '%s\\n' '$tool' >>'$STUB_LOG'"
		printf '%s\n' 'exit 0'
	} >"$STUB/$tool"
	chmod +x "$STUB/$tool"
done
# stub_run <root> <expected stdout> <label> — --config-only with every PATH command a logging stub.
stub_run() {
	: >"$STUB_LOG"
	run_bare "$STUB" --config-only --project-root "$1"
	expect_exit "$3 exits 0 with a stub PATH" 0
	expect_out "$3 prints the right lines with a stub PATH" "$2"
	check "" "$(cat "$STUB_LOG")" "$3 starts no external command"
}
stub_run "$PO" "scope: project
config: $POP/$PROJECT_FILE" "a project-only root"
stub_run "$PE" "scope: personal
config: $PEP/$PERSONAL_FILE" "a personal-only root"
stub_run "$BO" "scope: project
config: $BOP/$PROJECT_FILE" "a both-files root"
stub_run "$PLAIN" "scope: none" "a neither-file root outside any repository"
stub_run "$M2" "scope: none" "a neither-file main checkout"
stub_run "$M2/sub" "scope: none" "a neither-file subdirectory of a main checkout"
stub_run "$SEPW" "scope: none" "a neither-file --separate-git-dir main checkout"
tracker_cfg '{"keyPattern":"T-[0-9]+","read":"Read it."}'
stub_run "$TR" "scope: project
config: $TRP/$PROJECT_FILE" "a root whose config sets docs.tracker"
put_config "$CM" project '{"comments":{"style":"agentic","publicEntries":["src/*.ts"]}}'
stub_run "$CM" "scope: project
config: $CMP/$PROJECT_FILE" "a root whose config sets an agentic comments"
: >"$STUB_LOG"
run_bare "$STUB" --config-only --project-root "$WT2"
check_contains "git" "$(cat "$STUB_LOG")" "a neither-file linked worktree with a stub PATH starts git"

# ── GIT_DIR and GIT_WORK_TREE in the environment do not decide where the fallback goes ─
G1="$T/g1"
G2="$T/g2"
git_project "$G1"
git_project "$G2"
G1P=$(physical "$G1")
G2P=$(physical "$G2")
git -C "$G1" worktree add -q -b gwt "$T/gwt" 2>/dev/null
put_config "$G1" personal '{"docs":{"tasks":"g1/"}}'
put_config "$G2" personal '{"docs":{"tasks":"g2/"}}'
G1_EXPECT="scope: personal
config: $G1P/$PERSONAL_FILE
main: $G1P"
(GIT_DIR="$G2P/.git"; export GIT_DIR; sh "$SCRIPT" --config-only --project-root "$T/gwt" >"$T/.stdout" 2>"$T/.stderr")
capture
expect_out "GIT_DIR naming another repository leaves the worktree's fallback in its own main checkout" "$G1_EXPECT"
(GIT_DIR="$G2P/.git"; GIT_WORK_TREE="$G2P"; export GIT_DIR GIT_WORK_TREE; sh "$SCRIPT" --config-only --project-root "$T/gwt" >"$T/.stdout" 2>"$T/.stderr")
capture
expect_out "GIT_DIR and GIT_WORK_TREE naming another repository leave the same fallback" "$G1_EXPECT"
run --project-root "$G1"
g1_key=$(printf '%s\n' "$RC_OUT" | grep '^key:')
(GIT_DIR="$G2P/.git"; export GIT_DIR; sh "$SCRIPT" --project-root "$G1" >"$T/.stdout" 2>"$T/.stderr")
capture
check "$g1_key" "$(printf '%s\n' "$RC_OUT" | grep '^key:')" "GIT_DIR naming another repository leaves the main checkout's key unchanged"

# ── A .git file is read exactly: only a first line `gitdir: <path>/worktrees/<name>` counts ─
LWDIR="$T/lw"
LWLINE="gitdir: $G1P/.git/worktrees/x"
mkdir -p "$LWDIR/blank" "$LWDIR/slash" "$LWDIR/unreadable" "$LWDIR/dangling"
printf '  %s\n' "$LWLINE" >"$LWDIR/blank/.git"
printf '%s\n' "gitdir: $G1P/.git/worktrees/" >"$LWDIR/slash/.git"
printf '%s\n' "$LWLINE" >"$LWDIR/unreadable/.git"
printf '%s\n' "$LWLINE" >"$LWDIR/.git"
ln -s "$T/no-such-target" "$LWDIR/dangling/.git"
stub_run "$LWDIR/blank" "scope: none" "a .git file whose line starts with blanks"
stub_run "$LWDIR/slash" "scope: none" "a .git file whose gitdir ends in a slash"
if [ "$(id -u)" -ne 0 ]; then
	chmod 000 "$LWDIR/unreadable/.git"
	stub_run "$LWDIR/unreadable" "scope: none" "an unreadable .git file"
	chmod 644 "$LWDIR/unreadable/.git"
	check "" "$RC_ERR" "an unreadable .git file prints nothing on stderr"
fi
stub_run "$LWDIR/dangling" "scope: none" "a dangling .git symlink below a linked worktree's .git file"

# Only the personal file falls back: the project file travels with git, and this one is untracked.
put_config "$M2" project '{"docs":{"tasks":"docs/tasks/"}}'
run --project-root "$WT2" --config-only
expect_out "a linked worktree does not fall back to the main checkout's untracked project file" "scope: none"

# ── --path: each kind in each scope ────────────────────────────────────────────────────
for row in \
	"config||.claude/workflow.config.json|.claude/workflow.config.local.json" \
	"rule|web|.claude/rules/web.md|.claude/rules/web.local.md" \
	"text||CLAUDE.md|CLAUDE.local.md" \
	"extension|review|.claude/workflow/review.md|.claude/workflow/review.local.md" \
	"kit|app|.claude/skills/verifier-app/|.claude/skills/verifier-app/"; do
	kind=${row%%|*}
	rest=${row#*|}
	name=${rest%%|*}
	rest=${rest#*|}
	want_project=${rest%%|*}
	want_personal=${rest#*|}
	if [ -n "$name" ]; then
		run --project-root "$PLAIN" --path "$kind" --name "$name" --scope project
	else
		run --project-root "$PLAIN" --path "$kind" --scope project
	fi
	expect_exit "--path $kind --scope project exits 0" 0
	expect_out "--path $kind --scope project prints the one path" "$want_project"
	if [ -n "$name" ]; then
		run --project-root "$PLAIN" --path "$kind" --name "$name" --scope personal
	else
		run --project-root "$PLAIN" --path "$kind" --scope personal
	fi
	expect_exit "--path $kind --scope personal exits 0" 0
	expect_out "--path $kind --scope personal prints the one path" "$want_personal"
done
run --project-root "$PE" --path rule --name web
expect_out "--path without --scope uses the resolved scope (personal)" ".claude/rules/web.local.md"
run --project-root "$PO" --path rule --name web
expect_out "--path without --scope uses the resolved scope (project)" ".claude/rules/web.md"
run --project-root "$PLAIN" --path rule --name web
expect_exit "--path on a none result without --scope exits 2" 2
run --project-root "$PLAIN" --path widget --scope project
expect_exit "an unknown kind exits 2" 2
run --project-root "$PLAIN" --path rule --name ../x --scope project
expect_exit "a name of ../x exits 2" 2
run --project-root "$PLAIN" --path rule --name a/b --scope project
expect_exit "a name that holds a slash exits 2" 2
run --project-root "$PLAIN" --path rule --name .x --scope project
expect_exit "a name that starts with a dot exits 2" 2
run --project-root "$PLAIN" --path rule --scope project
expect_exit "a missing --name on a path that holds <name> exits 2" 2
run --project-root "$PLAIN" --path rule --name web --scope team
expect_exit "an unknown --scope exits 2" 2

# A name holds only letters, digits, dot, underscore and dash, and starts with neither dot nor dash.
NL=$(printf 'a\nb')
for bad in 'a b' 'a*' '<name>' 'a\b' "$NL" '-x'; do
	run --project-root "$PLAIN" --path rule --name "$bad" --scope project
	expect_exit "a name of '$bad' exits 2" 2
done
check_contains "letters, digits, dot, underscore and dash" "$RC_ERR" "…and the message names the allowed characters"
for good in svelte5 sveltekit-api review.additional-criteria my_app; do
	run --project-root "$PLAIN" --path rule --name "$good" --scope project
	expect_exit "a name of $good exits 0" 0
	expect_out "…and appears in the printed path" ".claude/rules/$good.md"
done

# The allow-list does not follow the locale.
if locale -a 2>/dev/null | grep -qx 'en_US.UTF-8'; then
	lc_was_set=${LC_ALL+1}
	lc_saved=${LC_ALL-}
	LC_ALL=en_US.UTF-8
	export LC_ALL
	for bad in 'é' 'aé' 'ß'; do
		run --project-root "$PLAIN" --path rule --name "$bad" --scope project
		expect_exit "a name of $bad exits 2 under en_US.UTF-8" 2
	done
	run --project-root "$PLAIN" --path rule --name svelte5 --scope project
	expect_exit "a name of svelte5 exits 0 under en_US.UTF-8" 0
	if [ -n "$lc_was_set" ]; then
		LC_ALL=$lc_saved
		export LC_ALL
	else
		unset LC_ALL
	fi
else
	echo "SKIP: en_US.UTF-8 is not in locale -a; the locale assertions did not run"
fi

# A relative --project-root is entered as given, a directory named - included.
REL="$T/rel"
mkdir -p "$REL/sub" "$REL/-"
put_config "$REL/-" project '{}'
put_config "$REL/sub" project '{}'
RELP=$(physical "$REL")
(cd "$REL" && sh "$SCRIPT" --project-root - --config-only >"$T/.stdout" 2>"$T/.stderr")
RC_STATUS=$?
capture
expect_exit "--project-root - names a directory called -" 0
expect_out "…and resolves its project config" "scope: project
config: $RELP/-/$PROJECT_FILE"
(cd "$REL" && sh "$SCRIPT" --project-root sub --config-only >"$T/.stdout" 2>"$T/.stderr")
RC_STATUS=$?
capture
expect_exit "a plain relative root exits 0" 0
expect_out "…and resolves" "scope: project
config: $RELP/sub/$PROJECT_FILE"

# A directory at the project config path is not a config.
DIRCFG="$T/dir-config"
mkdir -p "$DIRCFG/$PROJECT_FILE"
run --project-root "$DIRCFG" --config-only
expect_out "a directory at the project config path and no personal file is none" "scope: none"
put_config "$DIRCFG" personal '{}'
run --project-root "$DIRCFG" --config-only
expect_out "a directory at the project config path with a personal file is personal" "scope: personal
config: $(physical "$DIRCFG")/$PERSONAL_FILE"

# ── CORE_WORKFLOW_SCOPE_FILES names another list ───────────────────────────────────────
ALT="$T/alt-scope-files.tsv"
cp "$SCRIPTS/scope-files.tsv" "$ALT"
printf 'widget\t.claude/widgets/<name>.md\t.claude/widgets/<name>.local.md\tcopy\n' >>"$ALT"
CORE_WORKFLOW_SCOPE_FILES="$ALT"
export CORE_WORKFLOW_SCOPE_FILES
run --project-root "$PLAIN" --path widget --name w --scope personal
expect_exit "a sixth line in the named list is answered" 0
expect_out "…with its personal path" ".claude/widgets/w.local.md"
run --project-root "$PLAIN" --path widget --name w --scope project
expect_out "…and its project path" ".claude/widgets/w.md"
unset CORE_WORKFLOW_SCOPE_FILES

# A list file whose last row has no trailing newline keeps that row.
NONL="$T/no-trailing-newline.tsv"
printf '%s' "$(cat "$SCRIPTS/scope-files.tsv")" >"$NONL"
CORE_WORKFLOW_SCOPE_FILES="$NONL"
export CORE_WORKFLOW_SCOPE_FILES
run --project-root "$PLAIN" --path kit --name app --scope project
expect_out "the last row of a list with no final newline is answered" ".claude/skills/verifier-app/"
unset CORE_WORKFLOW_SCOPE_FILES

# ── A path that holds a line break is never printed: one stderr line, empty stdout, exit 2 ──
NLD="$T/nl
dir"
mkdir -p "$NLD"
put_config "$NLD" project '{"docs":{"tasks":"plans"}}'
ln -s "$NLD" "$T/nl-link"
NLM="$T/nl
main"
git_project "$NLM"
put_config "$NLM" personal '{"docs":{"tasks":"plans"}}'
git -C "$NLM" worktree add -q -b nlwt "$T/nl-wt" 2>/dev/null
nl_check() {
	for nc_mode in plain --config-only "--path config"; do
		# shellcheck disable=SC2086
		case "$nc_mode" in plain) run --project-root "$2" ;; *) run --project-root "$2" $nc_mode ;; esac
		expect_exit "$1, $nc_mode: a path with a line break exits 2" 2
		expect_out "$1, $nc_mode: stdout is empty" ""
		check_contains "line break" "$RC_ERR" "$1, $nc_mode: stderr says the path holds a line break"
		check 1 "$(printf '%s\n' "$RC_ERR" | wc -l | tr -d ' ')" "$1, $nc_mode: stderr is one line"
	done
}
nl_check link-root "$T/nl-link"
nl_check direct-root "$NLD"
# A root argument with a line break that resolves to a clean path is an ordinary root.
CLEAN="$T/nl-clean"
mkdir -p "$CLEAN/sub"
put_config "$CLEAN/sub" project '{"docs":{"tasks":"plans"}}'
CLEANP=$(physical "$CLEAN")
run --project-root "$CLEANP/sub"
clean_out=$RC_OUT
clean_status=$RC_STATUS
ln -s "$CLEAN/sub" "$T/nl
clean-link"
run --project-root "$T/nl
clean-link"
check "$clean_status" "$RC_STATUS" "a root argument with a line break that resolves clean exits as the clean spelling"
check "$clean_out" "$RC_OUT" "…and prints the same stdout"
# The main checkout's real path holds a line break; a hand-written .git file names its worktrees/<name> through a link.
ln -s "$NLM" "$T/nl-main-link"
mkdir -p "$T/nl-fallback"
printf 'gitdir: %s\n' "$T/nl-main-link/.git/worktrees/nl-wt" >"$T/nl-fallback/.git"
for nc_mode in plain --config-only; do
	case "$nc_mode" in plain) run --project-root "$T/nl-fallback" ;; *) run --project-root "$T/nl-fallback" "$nc_mode" ;; esac
	expect_exit "a fallback to a main checkout whose path holds a line break, $nc_mode, exits 2" 2
	expect_out "…with empty stdout" ""
	check 1 "$(printf '%s\n' "$RC_ERR" | wc -l | tr -d ' ')" "…and one stderr line"
done
# A store root with a line break is refused whole.
put_config "$T/nl-store" project '{"docs":{"tasks":"uncommitted"}}'
(HOME="$T/nl
home"; export HOME; sh "$SCRIPT" --project-root "$T/nl-store" >"$T/.stdout" 2>"$T/.stderr")
RC_STATUS=$?
capture
expect_exit "a store root that holds a line break exits 2" 2
expect_out "…with empty stdout" ""
check 1 "$(printf '%s\n' "$RC_ERR" | wc -l | tr -d ' ')" "…and one stderr line"
check_contains "line break" "$(sh "$SCRIPT" --help)" "--help lists the line-break refusal"

# ── A sourced file missing or unreadable: one stderr line naming it, empty stdout, exit 2 ──
for lib in _repo-key.sh _tracker-pattern.sh; do
	INST="$T/install-without$lib"
	mkdir -p "$INST"
	for f in resolve-config.sh _repo-key.sh _tracker-pattern.sh scope-files.tsv tracker.jq comments.jq; do
		[ "$f" = "$lib" ] || cp "$SCRIPTS/$f" "$INST/"
	done
	put_config "$T/install-root" project '{}'
	for im_mode in plain --config-only "--path config"; do
		# shellcheck disable=SC2086
		case "$im_mode" in
			plain) sh "$INST/resolve-config.sh" --project-root "$T/install-root" >"$T/.stdout" 2>"$T/.stderr" ;;
			*) sh "$INST/resolve-config.sh" --project-root "$T/install-root" $im_mode >"$T/.stdout" 2>"$T/.stderr" ;;
		esac
		RC_STATUS=$?
		capture
		expect_exit "$lib missing, $im_mode: exits 2" 2
		expect_out "$lib missing, $im_mode: stdout is empty" ""
		check 1 "$(printf '%s\n' "$RC_ERR" | wc -l | tr -d ' ')" "$lib missing, $im_mode: stderr is one line"
		check "resolve-config.sh: cannot read $INST/$lib, a file of this script" "$RC_ERR" \
			"$lib missing, $im_mode: stderr names the file"
	done
	sh "$INST/resolve-config.sh" --help >/dev/null 2>&1
	check 0 "$?" "$lib missing: --help still exits 0"
	if [ "$(id -u)" -ne 0 ]; then
		cp "$SCRIPTS/$lib" "$INST/"
		chmod 000 "$INST/$lib"
		sh "$INST/resolve-config.sh" --project-root "$T/install-root" >"$T/.stdout" 2>"$T/.stderr"
		RC_STATUS=$?
		capture
		expect_exit "$lib unreadable: exits 2" 2
		check "resolve-config.sh: cannot read $INST/$lib, a file of this script" "$RC_ERR" \
			"$lib unreadable: stderr names the file"
		chmod 644 "$INST/$lib"
	fi
done
help_exit2=$(sh "$SCRIPT" --help | sed -n '/^  2 /,/^  3 /p')
check_contains "_repo-key.sh or _tracker-pattern.sh" "$help_exit2" "--help's exit-2 entry names a missing sourced file"

# ── The key is derived in one script ───────────────────────────────────────────────────
tr_files=$(grep -c "tr -c 'A-Za-z0-9'" "$SCRIPTS"/*.sh | grep -v ':0')
check "$SCRIPTS/_repo-key.sh:1" "$tr_files" "the key's tr is in _repo-key.sh and no other init script"

# The floor leaves room for the skipped locale and root-only cases.
require_min_assertions 683
report_and_exit
