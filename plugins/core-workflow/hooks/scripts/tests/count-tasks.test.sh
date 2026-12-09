#!/bin/sh
# skills/lead/scripts/count-tasks.sh — the deterministic half of task-ledger reading:
# shape dispatch, checkbox counting, and locating the first open item.
#
# What this file pins, and why each class is here:
#   * IT NEVER WRITES, AND IT NEVER FLIPS A BOX. The whole split rests on the `- [ ]` → `- [x]`
#     write staying with the calling skill, gated on that skill's definition of done. A run against
#     a staged copy is checked byte for byte, file list and all — otherwise "read-only" is a claim
#     nobody enforces.
#   * BOTH FILENAME FIELDS DECIDE THE SHAPE. `docs.tasksSequenceFile` and `docs.tasksIndexFile` are
#     independently nullable, so all three shapes are exercised, and the both-`null` fixture is what
#     a sequence-field-only branch would misread as single-index (building a path out of a `null`).
#   * A MISSING LEDGER IS A REPORT LINE. A configured sequence or index file that isn't on disk
#     falls back the way the prose does and says so; a sequence-named section with no file is named
#     on its own line. Neither is an exit code, and neither may become a silent `0/0`.
#   * FENCES ARE THE COUNTING TRAP. A `- [ ]` inside ``` or ~~~ is documentation, not a task. Both
#     fence characters, an info string, a longer fence, and one left unclosed to EOF are all in the
#     traps fixture — counted from the SAME file as the real tasks, so an assertion on the total
#     can't pass by ignoring the file entirely.
#   * `- [X]` IS DONE AND IS NOTED. Counting it open and rewriting it are both wrong; the same
#     fixture asserts the count AND the note, so a script that merely lowercased it would fail.
#   * ORDER IS BYTEWISE WHERE IT IS BY FILENAME. The `plain` fixture's filenames (`B-two.md`,
#     `C-three.md`, `a-one.md`) collate differently under LC_ALL=C than under a UTF-8 locale, and
#     the first file is incomplete in one order and not the other — so `first_open:` is what goes
#     red when the sort stops being bytewise.
#   * THE MULTI-SECTION SHAPE ORDERS BY THE SEQUENCE FILE. `seqorder`'s sections are named in an
#     order that differs from their filename order, and the first-mentioned one is incomplete, so
#     `first_open:` names a different file under each reading.
#   * A MENTION UNDER ANOTHER DIRECTORY IS NOT A SECTION. `seqorder`'s sequence file names two
#     documents outside `docs.tasks` in prose; a basename-only reading reports both as sections the
#     project never wrote, and counts them as names.
#   * FIRST OPEN IS NOT "FIRST FILE". `multi`'s first section is complete and its second is not, so
#     an implementation reading the first file's first box lands on the wrong answer.
#
# Mutation-testing note (CONTRIBUTING's "Mutation-test any assertion you add"): the assertions below
# were checked by breaking the thing on purpose — dropping fence tracking, treating `- [X]` as open,
# branching on the sequence field alone, dropping LC_ALL=C from the enumeration sort, taking
# first_open from the last open item rather than the first, reversing the enumeration order,
# interpolating a `null` filename, dropping the `section_missing:` line, ignoring `--section`, and
# having the script write a scratch file — and confirming this file goes red for each, and green
# again on revert. Two of those are worth recording because they were void on the first attempt: a
# stringified `null` filename is caught by a second type guard, so it only bites with BOTH broken;
# and the scratch-file write was absorbed by the staged-copy check, which is why the committed
# fixtures are snapshotted instead. Every fixture was restored to its committed bytes afterwards.
#
# Harness pitfall, the one _lib.sh's callers keep re-learning: a command substitution earlier in an
# argument list than the `$?` being recorded resets `$?` to 0. Statuses here are captured into
# CT_STATUS by `run`, or into a variable on the line that produces them, never re-read later.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGIN=$(cd "$TESTS_DIR/../../.." && pwd)   # plugins/core-workflow
SCRIPT="$PLUGIN/skills/lead/scripts/count-tasks.sh"
FIX="$TESTS_DIR/fixtures/count-tasks"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/count-tasks-test.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

# The committed fixtures, snapshotted BEFORE the first invocation. The staged-copy check further
# down cannot stand alone: `cp -R` of a fixture a previous run already polluted copies the pollution
# into both the working tree and its "pristine" twin, and the two then compare equal. A script-side
# mutation that wrote one scratch file per run defeated exactly that assertion here, so the
# committed tree is the thing checked — paths and bytes, first line of the file to last.
fixture_manifest() {
	( cd "$FIX" && find . | LC_ALL=C sort && find . -type f -exec cksum {} \; | LC_ALL=C sort )
}
FIXTURES_BEFORE=$(fixture_manifest)

record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "$3" ] && echo "  $3"
	fi
}

# run <args…> — CT_OUT is stdout, CT_ERR stderr, CT_ALL both, CT_STATUS the exit code. Kept apart
# because the report is stdout and every "I could not count this" note is stderr: an assertion that
# can't tell them apart can't catch a report line leaking into the error channel.
CT_OUT=""
CT_ERR=""
CT_ALL=""
CT_STATUS=0
run() {
	sh "$SCRIPT" "$@" >"$WORK/.stdout" 2>"$WORK/.stderr"
	CT_STATUS=$?
	CT_OUT=$(cat "$WORK/.stdout")
	CT_ERR=$(cat "$WORK/.stderr")
	CT_ALL="$CT_OUT
$CT_ERR"
}

# lk_stub <name> <body> — a copy of the script under $WORK/<name>, beside a lookup whose whole text
# is <body>, with the real tracker.jq and _tracker-pattern.sh: the script finds all three by its own
# path, so the copy runs the stub.
lk_stub() {
	mkdir -p "$WORK/$1/skills/lead/scripts" "$WORK/$1/skills/init/scripts"
	cp "$SCRIPT" "$WORK/$1/skills/lead/scripts/count-tasks.sh"
	cp "$PLUGIN/skills/init/scripts/tracker.jq" "$PLUGIN/skills/init/scripts/_tracker-pattern.sh" \
		"$WORK/$1/skills/init/scripts/"
	printf '%s\n' "$2" >"$WORK/$1/skills/init/scripts/resolve-config.sh"
}

# A --config run starts no lookup unless docs.tasks is uncommitted, so beside a lookup that always
# fails it prints and exits exactly as the real script does: `count` compares the two on every call.
lk_stub nolookup "echo 'resolve-config.sh: the lookup ran' >&2; exit 1"
NOLK_SCRIPT="$WORK/nolookup/skills/lead/scripts/count-tasks.sh"

# count <fixture> [config-basename] [extra args…] — the standard call. Paths in the report are then
# exactly the configured ones (`--project-root .` inside the fixture), which is what makes the
# expected lines below readable and stable.
count() {
	fixture=$1
	cfg=${2:-config.json}
	# NOT `shift 2 2>/dev/null || shift $#`: `shift` is a POSIX special builtin, so an over-shift is
	# a fatal error in dash — the whole test file aborted before the `||` was ever reached, and the
	# suite reported nothing rather than a failure. Branch explicitly instead; no shift can over-shift.
	if [ $# -ge 2 ]; then shift 2; else shift $#; fi
	( cd "$FIX/$fixture" && sh "$SCRIPT" --config "$cfg" --project-root . "$@" ) \
		>"$WORK/.stdout" 2>"$WORK/.stderr"
	CT_STATUS=$?
	CT_OUT=$(cat "$WORK/.stdout")
	CT_ERR=$(cat "$WORK/.stderr")
	CT_ALL="$CT_OUT
$CT_ERR"
	( cd "$FIX/$fixture" && sh "$NOLK_SCRIPT" --config "$cfg" --project-root . "$@" ) \
		>"$WORK/.nl-stdout" 2>"$WORK/.nl-stderr"
	nl_status=$?
	[ "$nl_status" = "$CT_STATUS" ] && cmp -s "$WORK/.stdout" "$WORK/.nl-stdout" \
		&& cmp -s "$WORK/.stderr" "$WORK/.nl-stderr"
	record "--config starts no lookup: the same exit and output with a failing lookup ($fixture $cfg $*)" $? \
		"exit $nl_status, not $CT_STATUS; stderr: $(cat "$WORK/.nl-stderr")"
}

expect_exit() {
	if [ "$CT_STATUS" = "$2" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  expected exit $2, got $CT_STATUS"
		echo "  output: $CT_ALL"
	fi
}

# expect_line — an EXACT stdout line. The report lines are a contract five skills cite by name, so
# `total_counts: 1/3` must not be satisfied by `total_counts: 11/33`.
expect_line() {
	printf '%s\n' "$CT_OUT" | grep -qxF "$2"
	if [ $? -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  expected an exact stdout line: $2"
		echo "  stdout: $CT_OUT"
	fi
}

expect_no_line() {
	printf '%s\n' "$CT_OUT" | grep -qxF "$2"
	if [ $? -eq 0 ]; then
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  expected stdout NOT to contain the line: $2"
		echo "  stdout: $CT_OUT"
	else
		pass=$((pass + 1))
	fi
}

expect_out() {
	case "$CT_ALL" in
		*"$2"*) pass=$((pass + 1)) ;;
		*)
			fail=$((fail + 1))
			echo "FAIL: $1"
			echo "  expected output to contain: $2"
			echo "  output: $CT_ALL"
			;;
	esac
}

expect_not_out() {
	case "$CT_ALL" in
		*"$2"*)
			fail=$((fail + 1))
			echo "FAIL: $1"
			echo "  expected output NOT to contain: $2"
			echo "  output: $CT_ALL"
			;;
		*) pass=$((pass + 1)) ;;
	esac
}

# --- The script itself: shipped in a runnable state ---

[ -f "$SCRIPT" ]
record "count-tasks.sh exists at skills/lead/scripts/" $?

[ -x "$SCRIPT" ]
record "count-tasks.sh is executable (chmod 755)" $?

head -1 "$SCRIPT" | grep -q '^#!/bin/sh$'
record "count-tasks.sh has a POSIX sh shebang" $?

sh -n "$SCRIPT" 2>/dev/null
record "count-tasks.sh parses as POSIX sh" $?

for f in "$FIX"/*/*.json; do
	jq empty "$f" 2>/dev/null
	status=$?
	record "fixture $(basename "$(dirname "$f")")/$(basename "$f") is valid JSON" "$status"
done

# The executable bit may not survive a marketplace install, so `sh <path>` has to work too.
( cd "$FIX/multi" && "$SCRIPT" --config config.json --project-root . ) >"$WORK/direct.txt" 2>/dev/null
record "invocable directly (executable bit)" $?
count multi
expect_exit "invocable via 'sh count-tasks.sh …'" 0
printf '%s\n' "$CT_OUT" | cmp -s - "$WORK/direct.txt"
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
expect_out "--help states that it never flips a box" "NEVER flips a box"
expect_out "--help names all three shapes" "The three shapes"
expect_out "--help says the shape is not read off the sequence field alone" \
	"never from the sequence field alone"
expect_out "--help states the fence rule" "Lines inside a fenced code block never count"
expect_out "--help states the uppercase rule" "It is never rewritten"
expect_out "--help states that Retrospective is not special-cased" "gets no special case"
expect_out "--help states the bytewise-order rule" "bytewise (LC_ALL=C)"
expect_out "--help leaves readiness to the calling skill" "is the calling skill's judgment"
expect_out "--help states the list-marker rule" "structural syntax, not"
expect_out "--help states the unrepresentable-filename rule" "unrepresentable byte in filename"
for line in shape tasks_dir order unit sequence_missing index_missing fallback section_missing \
	section_bound file_unreadable file_skipped totals_complete \
	file_counts heading_counts uppercase_done units_counted total_counts first_open first_open_text \
	plan_doc; do
	expect_out "--help names the $line report line" "$line:"
done
expect_out "--help documents --open-list" "--open-list"
# The usage text is an unquoted heredoc, so a bare backtick in it runs as a command substitution.
sh "$SCRIPT" --help 2>"$WORK/.help-err" >/dev/null
[ ! -s "$WORK/.help-err" ]; record "--help writes nothing to stderr" $? "$(cat "$WORK/.help-err")"
for line in task task_mirror task_unboxed task_missing; do
	expect_out "--help names the $line lookup line" "$line:"
done
expect_out "--help documents --section" "--section <name>"

# --- Usage errors ---

run
expect_exit "no arguments is a usage error" 1
expect_out "…and names what is missing" "missing --config"

run --config "$FIX/multi/config.json"
expect_exit "no --project-root is a usage error" 1
expect_out "…and names it" "missing --project-root"

run --config "$FIX/multi/config.json" --project-root "$WORK/no-such-dir"
expect_exit "a --project-root that isn't a directory is a usage error" 1
expect_out "…and names it" "not a directory"

run --config "$FIX/multi/config.json" --project-root "$FIX/multi" --nope
expect_exit "an unknown option is a usage error" 1
expect_out "…and names the option" "unexpected argument: --nope"

run --config
expect_exit "an option with no value is a usage error" 1
expect_out "…and says which one" "--config needs a value"

run --config "$FIX/multi/config.json" --project-root "$FIX/multi" --section ""
expect_exit "an empty --section name is a usage error, not a filter matching everything" 1
expect_out "…and says so" "--section was given an empty name"

# --- The config states with their own exit codes ---

run --config "$WORK/does-not-exist.json" --project-root "$FIX/multi"
expect_exit "an absent config exits 3" 3
expect_out "…naming the path it looked for" "does-not-exist.json"
expect_not_out "…and counting nothing" "total_counts:"

printf '{\n\t"docs": { "tasks": "docs/tasks/" },\n}\n' >"$WORK/broken.json"
run --config "$WORK/broken.json" --project-root "$FIX/multi"
expect_exit "an unparseable config exits 2" 2
expect_line "…reporting config_parses: no" "config_parses: no"
expect_out "…quoting jq's own error" "jq: "
expect_not_out "…and counting nothing past it" "total_counts:"
expect_out "…saying the parse failure is itself the finding" "that is itself the finding"

# jq parses a file of no value or of two without an error, yet neither is valid JSON: handoff reads exit 6 as nothing to read.
: >"$WORK/empty.json"
printf ' \n\t\n' >"$WORK/blank.json"
printf '{}\n{}\n' >"$WORK/two-values.json"
for case_ in empty:0 blank:0 two-values:2; do
	cfg=${case_%:*}
	run --config "$WORK/$cfg.json" --project-root "$FIX/multi"
	expect_exit "a config that is not one JSON value ($cfg) exits 2, not 6" 2
	expect_line "…reporting config_parses: no ($cfg)" "config_parses: no"
	expect_line "…saying why on its jq: line ($cfg)" "jq: the config is not one JSON value, it holds ${case_#*:}"
	expect_no_line "…and no tracker: line ($cfg)" "tracker: invalid"
	expect_out "…saying the parse failure is itself the finding ($cfg)" "that is itself the finding"
done

count plain config-tasks-null.json
expect_exit "docs.tasks written null exits 4 — task tracking not configured" 4
expect_line "…and says so on stdout" "tasks_configured: no"
expect_out "…as a recorded answer, not a fault" "does not track tasks in files"
expect_not_out "…with nothing counted" "total_counts:"

count plain config-no-docs.json
expect_exit "a config with no docs object at all is the same state, exit 4" 4
expect_line "…reported identically" "tasks_configured: no"

count plain config-tasks-wrong-type.json
expect_exit "a docs.tasks of the wrong type exits 4 rather than being coerced" 4
expect_out "…naming the type found" "is of type array, not a string"

count plain config-tasks-absent-dir.json
expect_exit "docs.tasks naming a directory that isn't there exits 5" 5
expect_line "…reporting the path it resolved" "tasks_dir: docs/no-such-dir"
expect_out "…and saying nothing was counted" "nothing was counted"

# --- It never writes, and it never flips a box: checked as bytes ---

mkdir -p "$WORK/nowrite"
cp -R "$FIX/multi" "$WORK/nowrite/project"
cp -R "$FIX/multi" "$WORK/nowrite/pristine"
( cd "$WORK/nowrite/project" && find . | LC_ALL=C sort ) >"$WORK/before.txt"
( cd "$WORK/nowrite/project" && sh "$SCRIPT" --config config.json --project-root . --open-list ) \
	>"$WORK/.stdout" 2>"$WORK/.stderr"
CT_STATUS=$?
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_exit "a run against a real project tree exits 0" 0
( cd "$WORK/nowrite/project" && find . | LC_ALL=C sort ) >"$WORK/after.txt"
cmp -s "$WORK/before.txt" "$WORK/after.txt"
record "…creating no file anywhere in the tree (no temp, no backup)" $?
diff -r "$WORK/nowrite/project" "$WORK/nowrite/pristine" >/dev/null 2>&1
record "…and leaving every file byte-identical — no box was flipped" $?
grep -q '^- \[ \] wire the endpoint$' "$WORK/nowrite/project/docs/tasks/02-second.md"
record "…the open box it REPORTED as first_open is still open on disk" $?
grep -q '^- \[X\] logout button$' "$WORK/nowrite/project/docs/tasks/01-auth.md"
record "…and the uppercase box it noted was not rewritten to lowercase" $?

# --- Shape (a): multi-section — the sequence file names the sections ---

count multi
expect_exit "the multi-section fixture exits 0" 0
expect_line "the shape is read off the sequence file" "shape: multi-section"
expect_line "…and the enumeration order is the sequence file's" "order: sequence"
expect_line "…where a unit is a section file" "unit: file"
expect_line "…naming the ledger it read" "sequence_file: docs/tasks/sequence.md"
expect_line "…and the directory the sections came from" "tasks_dir: docs/tasks"
expect_line "the sequence file yielded three section names" "sections_named: 3"
expect_line "the first section counts 4 of 4" "file_counts: 4/4"
expect_line "…as its own file line" "file: docs/tasks/01-auth.md"
expect_line "…broken down by heading" "heading: Phase 1 — Login"
expect_line "…with that heading's own counts" "heading_counts: 3/3"
expect_line "…and the second heading's" "heading_counts: 1/1"
expect_line "the second section counts 2 of 5" "file_counts: 2/5"
expect_line "…including a nested box under its second heading" "heading_counts: 1/3"
expect_line "the total is the sum of the counted sections" "total_counts: 6/9"
expect_line "two sections were counted" "units_counted: 2"

# The sequence file is a ledger, not a section: its own `- [ ]` frontier markers are not tasks.
expect_no_line "the sequence file's own boxes are not counted" "file: docs/tasks/sequence.md"

# A file present under docs.tasks but not named by the sequence is not an active section.
expect_no_line "a file the sequence doesn't name is not counted" "file: docs/tasks/03-unnamed.md"
expect_not_out "…and its open box never reaches the report" "must not be counted"

# --- first_open is the first box of the first INCOMPLETE unit, not of the first unit ---

expect_line "first_open skips the complete first section" "first_open: docs/tasks/02-second.md:6"
expect_line "…and carries the item's text with the box marker stripped" \
	"first_open_text: wire the endpoint"
expect_no_line "…never naming a box in the complete section" "first_open: docs/tasks/01-auth.md:4"

# --- A sequence-named section with no file: named, never a silent 0/0 ---

expect_line "a section the sequence names but docs.tasks doesn't hold is named" \
	"section_missing: 04-gone.md"
expect_no_line "…and is never reported as a counted file" "file: docs/tasks/04-gone.md"
expect_no_line "…nor counted as an empty section" "file_counts: 0/0"

# --- `- [X]`: counted done AND noted, on the same fixture ---

expect_line "an uppercase done box is noted with its location" "uppercase_done: docs/tasks/01-auth.md:5"
expect_line "…while still counting as done (3/3, not 2/3)" "heading_counts: 3/3"

# --- Shape (b): single-index — the index file IS the ledger, grouped by heading ---

count index
expect_exit "the single-index fixture exits 0" 0
expect_line "the shape is single-index" "shape: single-index"
expect_line "…with heading order, not filename order" "order: heading"
expect_line "…where a unit is a heading" "unit: heading"
expect_line "…naming the ledger it read" "index_file: docs/tasks/index.md"
expect_line "the index file's own totals" "file_counts: 3/6"
expect_line "boxes before the first heading get their own unit" "heading: (no heading)"
expect_line "…counted there" "heading_counts: 1/1"
expect_line "a heading with no boxes is still a unit" "heading: Tasks"
expect_line "…reported as 0/0 rather than dropped" "heading_counts: 0/0"
expect_line "the complete phase" "heading_counts: 2/2"
expect_line "the incomplete phase" "heading_counts: 0/2"
expect_line "five headings were counted" "units_counted: 5"
expect_line "…and the total matches the file" "total_counts: 3/6"
expect_line "first_open is the first box under the lowest-ordered incomplete heading" \
	"first_open: docs/tasks/index.md:10"

# `## Retrospective` gets no special case — a real checkbox there is a real task.
expect_line "a checkbox under ## Retrospective is a real task" "heading: Retrospective"
expect_line "…and is counted" "heading_counts: 0/1"

# The single-index shape reads the ledger, never the section files beside it.
expect_no_line "a section file beside the index is not enumerated in this shape" \
	"file: docs/tasks/01-old.md"

# --- Shape (c): section files only — both filename fields null ---

count plain
expect_exit "the both-null fixture exits 0" 0
expect_line "the shape is section-files" "shape: section-files"
expect_line "…in filename order" "order: filename"
expect_line "three section files were counted" "units_counted: 3"
expect_line "…totalling" "total_counts: 3/5"
expect_line "a file whose boxes precede any heading gets the (no heading) unit" "heading: (no heading)"

# A `null` filename field is never joined onto the directory — that path would end in the word
# "null" or in a bare slash, and both were shipped bugs in this exact branch.
expect_not_out "no path is built out of a null filename field" "docs/tasks/null"
expect_not_out "…and no ledger file is claimed" "index_file:"
expect_not_out "…in either direction" "sequence_file:"

# The both-null shape is a shape in its own right, NOT a single-index run that failed to find its
# ledger. That is the exact difference between branching on both filename fields and branching on
# the sequence field alone: the latter reaches this fixture with an empty index filename, joins it
# onto the directory, finds no file there, and arrives at the same counts by the wrong route —
# leaving a `configured_shape:`/`index_missing:` pair behind as the only visible trace.
expect_not_out "the both-null shape is configured, never fallen back into" "configured_shape:"
expect_not_out "…so no ledger file is reported missing — none is configured" "index_missing:"
expect_not_out "…in either direction" "sequence_missing:"
expect_not_out "…and no fallback was taken" "fallback:"

# Scope: directly in docs.tasks, `.md` only, no recursion.
expect_not_out "a non-markdown file in the directory is not a task file" "notes.txt"
expect_not_out "…and a subdirectory is not recursed into" "phase-2/deep.md"

# --- Filename order is BYTEWISE, and first_open is what proves it ---
# LC_ALL=C puts B-two.md and C-three.md ahead of a-one.md; a UTF-8 locale puts a-one.md first.
# B-two.md is incomplete, so the two orders disagree about which file holds the first open item.
expect_line "the first file in bytewise order is the first counted" "file: docs/tasks/B-two.md"
expect_line "…and first_open comes from it, not from the locale-first file" \
	"first_open: docs/tasks/B-two.md:2"
expect_line "…with its text" "first_open_text: wire it up"
expect_no_line "a locale-collated sort would have answered a-one.md" "first_open: docs/tasks/a-one.md:2"

# The same run under a UTF-8 locale must produce the identical report — that is what LC_ALL=C on the
# sort is FOR, and an assertion that only ever runs in one locale can't see it.
( cd "$FIX/plain" && LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8 sh "$SCRIPT" --config config.json \
	--project-root . ) >"$WORK/utf8.txt" 2>/dev/null
printf '%s\n' "$CT_OUT" | cmp -s - "$WORK/utf8.txt"
record "the report is byte-identical under a UTF-8 locale" $?

# --- The counting traps, all in one file so a total can't pass by skipping it ---

count traps
expect_exit "the traps fixture exits 0" 0
expect_line "only the three unfenced boxes are counted" "total_counts: 1/3"
expect_line "…and the file agrees" "file_counts: 1/3"
expect_line "the real section counts its two boxes" "heading: Real"
expect_line "…one of them done via - [X]" "heading_counts: 1/2"
expect_line "…which is noted with its line" "uppercase_done: docs/tasks/traps.md:6"
expect_line "the fenced section counts nothing" "heading: Fenced"
expect_line "…exactly 0/0, not 0/4" "heading_counts: 0/0"
expect_line "the ## Retrospective section's real checkbox counts" "heading: Retrospective"
expect_line "…as its only task" "heading_counts: 0/1"
expect_line "an unclosed fence swallows everything after it, to EOF" "heading: Unclosed"
expect_line "first_open is the first real box, not the first fenced one" \
	"first_open: docs/tasks/traps.md:5"
expect_line "…with its text" "first_open_text: a real open task"

count traps config.json --open-list
expect_line "the open list names the real open task" "open: docs/tasks/traps.md:5 a real open task"
expect_line "…and the one under Retrospective" \
	"open: docs/tasks/traps.md:25 a real checkbox under Retrospective counts"
expect_not_out "…never a box inside a backtick fence" "not a task, it is an example"
expect_not_out "…nor one inside a tilde fence" "also not a task"
expect_not_out "…nor one inside a longer fence carrying an info string" "four-tilde fence"
expect_not_out "…nor one after the unclosed fence" "after an unclosed fence"
expect_not_out "a plain dash is not a checkbox" "plain dash, not a checkbox"
expect_not_out "…and neither is a star bullet" "star bullet"

IL="$WORK/inline-backticks"
mkdir -p "$IL/docs/tasks"
cp "$FIX/traps/config.json" "$IL/config.json"
printf '# P\n\n```npm test``` runs tests.\n\n- [ ] after the inline line\n\n```\n- [ ] fenced example\n```\n\n- [x] done one\n' >"$IL/docs/tasks/a.md"
( cd "$IL" && sh "$SCRIPT" --config config.json --project-root . --open-list ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_line "a line with a backtick after its opening backticks opens no fence" "total_counts: 1/2"
expect_line "…so the box after it is the first open one" "first_open: docs/tasks/a.md:5"
expect_not_out "…and a real fence after it still hides its box" "fenced example"

# --- Configured ledger files that aren't on disk: the fallbacks, reported not raised ---

count index config-seq-missing.json
expect_exit "a configured sequence file that is absent is not a failure" 0
expect_line "…it is named" "sequence_missing: docs/tasks/sequence.md"
expect_line "…the configured shape is still reported" "configured_shape: multi-section"
expect_line "…and the run falls back to the configured index" "shape: single-index"
expect_out "…saying so in words" "read the configured index file instead"
expect_line "…counting the index exactly as the single-index shape does" "total_counts: 3/6"

count index config-idx-absent.json
expect_exit "a configured index file that is absent is not a failure either" 0
expect_line "…it is named" "index_missing: docs/tasks/nope.md"
expect_line "…the configured shape is reported" "configured_shape: single-index"
expect_line "…and the run falls back to enumerating section files" "shape: section-files"
expect_out "…saying so in words" "enumerated docs.tasks in filename order"

count plain config-both-missing.json
expect_exit "both ledger files absent is still not a failure" 0
expect_line "…the sequence is named" "sequence_missing: docs/tasks/nope-sequence.md"
expect_line "…the index is named too" "index_missing: docs/tasks/nope-index.md"
expect_line "…and the fallback is the both-null shape" "shape: section-files"
expect_out "…saying which fallback it took, naming BOTH ledger files' states" \
	"fallback: the sequence file is absent and the configured index file is absent"
expect_line "…counting the section files" "total_counts: 3/5"

count seqless
expect_exit "a sequence file naming no section is not a failure" 0
expect_line "…the count of names it yielded is reported" "sections_named: 0"
expect_line "…and the run falls back rather than reporting an empty ledger" "shape: section-files"
expect_out "…saying so" "names no .md section"
expect_line "…so the section file is still counted" "total_counts: 1/2"
expect_no_line "…and the sequence file itself is never counted as a section" \
	"file: docs/tasks/sequence.md"

# --- --open-list: handoff's consumer ---

count multi config.json --open-list
expect_exit "--open-list exits 0" 0
expect_line "every open item is listed, with file, line and text" \
	"open: docs/tasks/02-second.md:6 wire the endpoint"
expect_line "…including one under a later heading" "open: docs/tasks/02-second.md:9 render the page"
expect_line "…and a nested one" "open: docs/tasks/02-second.md:10 nested line item"
expect_not_out "…never a done item" "open: docs/tasks/02-second.md:11"
expect_not_out "…and never one from the complete section" "open: docs/tasks/01-auth.md"

count multi
expect_no_line "without --open-list there are no open: lines" \
	"open: docs/tasks/02-second.md:6 wire the endpoint"
expect_line "…but first_open is reported either way" "first_open: docs/tasks/02-second.md:6"

# --- --section: the filter, on the unit each shape actually has ---

count multi config.json --section 02-second
expect_exit "--section exits 0" 0
expect_line "…echoing the filter" "section_filter: 02-second"
expect_line "the named section file is counted" "file: docs/tasks/02-second.md"
expect_no_line "…and the others are not" "file: docs/tasks/01-auth.md"
expect_line "the totals cover only the filtered unit" "total_counts: 2/5"
expect_line "…which is one unit" "units_counted: 1"

count multi config.json --section 01-auth.md
expect_line "a filename with its .md suffix matches too" "file: docs/tasks/01-auth.md"
expect_line "…and a complete unit reports no first open item" "first_open: (none)"
expect_not_out "…with no text line beside it" "first_open_text:"

count index config.json --section "Phase 2"
expect_exit "--section filters headings in the single-index shape" 0
expect_line "…keeping the named heading" "heading: Phase 2"
expect_no_line "…and dropping the others" "heading: Phase 1"
expect_line "the file's counts are recomputed from the kept headings" "file_counts: 0/2"
expect_line "…and so is the total" "total_counts: 0/2"
expect_line "first_open comes from the kept heading" "first_open: docs/tasks/index.md:10"

count index config.json --section nope
expect_exit "a --section matching nothing is still exit 0" 0
expect_line "…reporting zero units rather than the whole file" "units_counted: 0"
expect_line "…and zero counts" "total_counts: 0/0"
expect_line "…with no first open item" "first_open: (none)"

# --- Values that would break a less careful pass through the shell ---

mkdir -p "$WORK/hostile/docs/tasks"
printf '%s\n' '{ "docs": { "tasks": "docs/tasks/", "tasksIndexFile": null, "tasksSequenceFile": null } }' \
	>"$WORK/hostile/config.json"
cat >"$WORK/hostile/docs/tasks/a b; touch pwned.md" <<'MD'
## A heading with `backticks` and $(whoami)
- [ ] an item with ; touch pwned2 and $(id) in it
MD
( cd "$WORK/hostile" && sh "$SCRIPT" --config config.json --project-root . --open-list ) \
	>"$WORK/.stdout" 2>"$WORK/.stderr"
CT_STATUS=$?
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_exit "a filename and task text full of shell metacharacters count normally" 0
expect_line "…the file is reported as one path" "file: docs/tasks/a b; touch pwned.md"
expect_line "…and its box is counted" "file_counts: 0/1"
expect_line "…with the text carried verbatim" \
	"open: docs/tasks/a b; touch pwned.md:2 an item with ; touch pwned2 and \$(id) in it"
[ ! -e "$WORK/hostile/pwned" ] && [ ! -e "$WORK/hostile/pwned2" ] && [ ! -e "$TESTS_DIR/pwned" ]
record "…and nothing was executed out of any of it" $?

# A --section value that is a shell metacharacter soup is a filter, never a command.
( cd "$WORK/hostile" && sh "$SCRIPT" --config config.json --project-root . \
	--section '$(touch pwned3)' ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_STATUS=$?
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_exit "a hostile --section value is treated as a name" 0
expect_line "…matching nothing" "units_counted: 0"
[ ! -e "$WORK/hostile/pwned3" ]
record "…and executing nothing" $?

# --- CRLF line endings: the closing fence, the heading text, and --section ---
# A `\r` left on the line makes a closing fence read as `\r` rather than empty, so the fence never
# closes and EVERY box after the first fenced block goes uncounted — and every heading and item text
# carries a trailing `\r` no --section value can match. The fixture is one CRLF ledger with a fenced
# example ahead of the real boxes, so a total can't pass by skipping the file.

count crlf
expect_exit "a CRLF task file counts" 0
expect_line "the closing CRLF fence closes the fence" "total_counts: 1/3"
expect_line "…so the boxes after it are counted, not swallowed" "file_counts: 1/3"
expect_line "the heading text carries no carriage return" "heading: Phase 1"
expect_line "…with its own counts" "heading_counts: 1/2"
expect_line "…and the heading after the fenced block exists at all" "heading: Phase 2"
expect_line "first_open is the first real box, not one inside the fence" \
	"first_open: docs/tasks/index.md:7"
expect_line "…and its text is clean" "first_open_text: open one"
expect_not_out "…never the fenced example" "it is inside a fence"
CR=$(printf '\r')
printf '%s\n' "$CT_OUT" | LC_ALL=C grep -q "$CR"
cr_found=$?
[ "$cr_found" -ne 0 ]
record "no carriage return survives into any report line" $?

count crlf config.json --section "Phase 2"
expect_exit "--section matches a heading read out of a CRLF file" 0
expect_line "…keeping it" "heading: Phase 2"
expect_line "…as one unit" "units_counted: 1"
expect_line "…with its counts" "total_counts: 0/1"

# --- docs.tasks "." — the tasks live at the project root, not in the caller's cwd ---
# `.` and `./` were returned verbatim instead of joining under --project-root, so the enumeration
# happened wherever the calling skill was standing. Run from a directory that is NOT the project.

mkdir -p "$WORK/elsewhere"
( cd "$WORK/elsewhere" && sh "$SCRIPT" --config "$FIX/dotroot/config.json" \
	--project-root "$FIX/dotroot" ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_STATUS=$?
CT_OUT=$(cat "$WORK/.stdout")
CT_ERR=$(cat "$WORK/.stderr")
CT_ALL="$CT_OUT
$CT_ERR"
expect_exit "docs.tasks \".\" counts, invoked from another cwd" 0
expect_line "…resolving to the project root itself" "tasks_dir: $FIX/dotroot"
expect_line "…enumerating the file that is there" "file: $FIX/dotroot/01-root.md"
expect_line "…and counting it" "total_counts: 1/2"
expect_no_line "…never the caller's cwd" "tasks_dir: ."

( cd "$WORK/elsewhere" && sh "$SCRIPT" --config "$FIX/dotroot/config-dot-slash.json" \
	--project-root "$FIX/dotroot" ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_STATUS=$?
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_exit "docs.tasks \"./\" is the same answer" 0
expect_line "…resolved the same way" "tasks_dir: $FIX/dotroot"
expect_line "…counting the same boxes" "total_counts: 1/2"

# A `.` project root still reports paths exactly as configured — the documented --project-root
# contract, which the join must not break.
count dotroot
expect_exit "docs.tasks \".\" under --project-root . still exits 0" 0
expect_line "…reporting the configured path, not an absolute one" "tasks_dir: ."
expect_line "…and counting the same boxes" "total_counts: 1/2"

# --- A sequence file that names non-ASCII and space-bearing sections ---
# The old `[A-Za-z0-9._/-]+\.md` scan could not spell either, so it truncated at the first byte it
# didn't know: `01-fejlécek.md` came back as `cek.md`. That is a phantom section_missing: line AND a
# real section that is never counted — the two halves of the same defect, asserted together.

count unicode
expect_exit "a sequence naming non-ASCII sections exits 0" 0
expect_line "all three names the sequence mentions are counted as names" "sections_named: 3"
expect_line "an accented section file is enumerated with its bytes intact" \
	"file: docs/tasks/01-fejlécek.md"
expect_line "…and counted" "file_counts: 1/1"
expect_line "a space-bearing section file is enumerated whole" "file: docs/tasks/02 nagy fejezet.md"
expect_line "…and counted" "file_counts: 0/1"
expect_line "the total covers both, not neither" "total_counts: 1/2"
expect_line "…as two units" "units_counted: 2"
expect_line "first_open comes from the space-bearing section" \
	"first_open: docs/tasks/02 nagy fejezet.md:1"
expect_line "an accented name with no file is reported whole" "section_missing: 03-hiányzik.md"
expect_no_line "…never as a truncated phantom" "section_missing: cek.md"
expect_no_line "…in either direction" "section_missing: fejezet.md"
expect_no_line "…nor for the missing one" "section_missing: nyzik.md"

expect_no_line "a name that binds its own file binds silently — no note" \
	"section_bound: 01-fejlécek.md -> 01-fejlécek.md"
expect_not_out "…for any of the three, whatever the bytes" "section_bound:"

# --- A sequence entry whose full name is not the filename: bound, but never silently ---
# `Phase two overview.md` names no file, while an unrelated `overview.md` does. Counting that file
# under that name is a defensible reading; doing it silently is not — the run then reports a section
# that does not exist as counted, with no line saying which file it actually read.

count rebind
expect_exit "a sequence entry rebound to a shorter suffix exits 0" 0
expect_line "…and the file it bound to is counted" "file: docs/tasks/overview.md"
expect_line "…with its own counts" "file_counts: 1/2"
expect_line "…named on a line carrying BOTH the entry and the file" \
	"section_bound: Phase two overview.md -> overview.md"
expect_no_line "…never reported as a section that is simply missing" \
	"section_missing: Phase two overview.md"

# The other half of the same rule: an entry that binds nothing keeps its own bytes. Reporting the
# last word of it (`summary.md`) names a section nobody wrote and hides the one they did.
expect_line "an entry binding nothing is reported with its faithful original text" \
	"section_missing: Phase three summary.md"
expect_no_line "…never truncated to its last space-separated word" "section_missing: summary.md"
expect_line "…and both entries counted as names" "sections_named: 2"

# --- Glue punctuation between prose and a filename ---
# `Next:01-auth.md` and `see→02-second.md` are the two spellings a hand-written sequence file uses
# when a name follows a word or an arrow with no space. Neither is bounded by the structural
# characters the candidate scan stops at, so the whole run reaches the binder as one candidate.

count glued
expect_exit "a sequence file gluing names onto prose exits 0" 0
expect_line "the colon-glued name binds its file" "file: docs/tasks/01-auth.md"
expect_line "…and the arrow-glued one binds its file" "file: docs/tasks/02-second.md"
expect_line "…the colon-glued bind is reported, not silent" \
	"section_bound: Next:01-auth.md -> 01-auth.md"
expect_line "…and so is the arrow-glued one" "section_bound: see→02-second.md -> 02-second.md"
expect_line "…both sections are counted" "total_counts: 3/4"
expect_line "…as two units" "units_counted: 2"
expect_line "first_open comes from the second section" "first_open: docs/tasks/02-second.md:3"

# A glued run matching no file is not a licence to truncate: the original text is what is missing.
expect_line "a glued name matching nothing keeps its whole text" \
	"section_missing: Nope:99-missing.md"
expect_no_line "…never the tail alone" "section_missing: 99-missing.md"

# --- A file in the list that cannot be read ---
# The scan redirects the file onto awk's stdin, so an unreadable one produced no records at all: an
# empty `file:` unit appeared in the report and the file's boxes left total_counts with nothing
# saying they had. A ledger that silently shrinks is worse than one that says it is incomplete.

mkdir -p "$WORK/unreadable/docs/tasks"
printf '%s\n' '{ "docs": { "tasks": "docs/tasks/", "tasksIndexFile": null, "tasksSequenceFile": null } }' \
	>"$WORK/unreadable/config.json"
printf '# A\n\n- [x] readable one\n- [ ] readable two\n' >"$WORK/unreadable/docs/tasks/a-open.md"
printf '# B\n\n- [ ] locked away\n- [ ] locked too\n' >"$WORK/unreadable/docs/tasks/b-locked.md"
printf '# C\n\n- [x] readable three\n' >"$WORK/unreadable/docs/tasks/c-done.md"
chmod 000 "$WORK/unreadable/docs/tasks/b-locked.md" 2>/dev/null

if [ -r "$WORK/unreadable/docs/tasks/b-locked.md" ]; then
	# Running as root, or a filesystem that ignores modes — the state under test cannot be built.
	echo "$(basename "$0"): skipping the unreadable-file assertions (mode 000 is still readable here)"
else
	( cd "$WORK/unreadable" && sh "$SCRIPT" --config config.json --project-root . ) \
		>"$WORK/.stdout" 2>"$WORK/.stderr"
	CT_STATUS=$?
	CT_OUT=$(cat "$WORK/.stdout")
	CT_ERR=$(cat "$WORK/.stderr")
	CT_ALL="$CT_OUT
$CT_ERR"
	expect_exit "an unreadable file among readable ones is a report line, not a failure" 0
	expect_line "…the file is named as unreadable" "file_unreadable: docs/tasks/b-locked.md"
	expect_no_line "…never as a counted unit" "file: docs/tasks/b-locked.md"
	expect_no_line "…and never as a phantom empty unit" "file: "
	expect_no_line "…which would have carried empty counts" "file_counts: 0/0"
	expect_line "the readable files are still counted" "total_counts: 2/3"
	expect_line "…as two units" "units_counted: 2"
	expect_out "…and the totals say plainly that they are not the whole ledger" "totals_complete: no"
	expect_line "the readable files are all there: the first" "file: docs/tasks/a-open.md"
	expect_line "…and the third" "file: docs/tasks/c-done.md"
fi
chmod 644 "$WORK/unreadable/docs/tasks/b-locked.md" 2>/dev/null

# --- A docs.tasks path whose first segment contains `=` ---
# Passed as a bare awk file operand, `w=t/01-task.md` is a VARIABLE ASSIGNMENT: awk then has no file
# operand, reads stdin — which is the heredoc holding the rest of the file list — and the run counts
# the file list instead of the files.

count eqdir
expect_exit "a docs.tasks directory containing '=' counts" 0
expect_line "…resolved as a path, not an assignment" "tasks_dir: w=t"
expect_line "the first file is counted" "file_counts: 1/2"
expect_line "…and the second is reached at all" "file: w=t/02-more.md"
expect_line "…so both units are counted" "units_counted: 2"
expect_line "…and the total is the sum" "total_counts: 1/3"
expect_line "first_open names a real box in a real file" "first_open: w=t/01-task.md:3"
expect_line "…with its text" "first_open_text: b"

count eqdir config.json --open-list
expect_line "the open list reaches the second file too" "open: w=t/02-more.md:2 c"

# --- An ordinary markdown list is not a rebind ---
# `- 01-auth.md` and `1. 02-second.md` are how a sequence file spells its list. Neither `-` nor `.`
# bounds a candidate — both are filename bytes — so the marker travelled into the bind test, the
# name never matched a file whole, and the narrowing pass "rebound" it to the same file one byte
# later. Every line of the commonest format then carried a `section_bound:` line saying nothing.
# The `*` form is here as the control: `*` was already a structural character, so it never spammed.

count listmarkers
expect_exit "a sequence file written as a plain markdown list exits 0" 0
expect_line "…all three names are read" "sections_named: 3"
expect_no_line "…the dash-marked entry binds silently" "section_bound: - 01-auth.md -> 01-auth.md"
expect_no_line "…the numbered entry binds silently" "section_bound: 1. 02-second.md -> 02-second.md"
expect_not_out "…and NO rebind line is emitted at all" "section_bound:"
expect_line "the dash-marked section is counted" "file: docs/tasks/01-auth.md"
expect_line "…the numbered one too" "file: docs/tasks/02-second.md"
expect_line "…and the star-marked one" "file: docs/tasks/03-third.md"
expect_line "…as three units" "units_counted: 3"
expect_line "…with the totals summed across them" "total_counts: 2/4"
expect_line "first_open is the frontier box" "first_open: docs/tasks/01-auth.md:4"

# The rebind machinery still fires where it is for: `- Phase two overview.md` is a marked entry
# whose MARKER-STRIPPED text still names no file, so it binds `overview.md` and says so. Stripping
# structural syntax must not turn a real rebind into a silent one — the round-2 `rebind` fixture
# above is that guard, and it stays green.

# --- A file that really IS named with a list marker ---
# Stripping the marker BEFORE the bind test made an exactly-named file unfindable: `1. setup.md` was
# tested as `setup.md`, matched nothing on disk, and was reported `section_missing:` while sitting
# right there. The raw entry is matched first now, and the marker strip is the retry. This fixture
# holds both paths at once — two files named with markers, plus one ordinary marked list entry — so a
# change that fixes either one by breaking the other cannot pass.

count markernames
expect_exit "a sequence naming marker-named files exits 0" 0
expect_line "…all three entries are read as names" "sections_named: 3"
expect_line "the numbered-name file is counted under its real name" "file: docs/tasks/1. setup.md"
expect_line "…with its own counts" "file_counts: 1/2"
expect_line "the dash-named file too" "file: docs/tasks/- notes.md"
expect_line "…and the ordinary marked entry's file" "file: docs/tasks/03-plain.md"
expect_line "…three units in total" "units_counted: 3"
expect_line "…summed across them" "total_counts: 2/4"
expect_not_out "NO entry is reported missing — every one of them is on disk" "section_missing:"
expect_not_out "…and none is reported rebound: an exact name binds exactly and silently" \
	"section_bound:"
expect_line "first_open is the frontier box, in the order the sequence names them" \
	"first_open: docs/tasks/1. setup.md:4"

# --- The multi-section shape enumerates in the sequence file's order ---
# A sequence file states which section is the frontier; a bytewise filename sort answers a
# different question and can name a section the project put last. `seqorder` names `z-frontier.md`
# first and `a-later.md` second, so the two orders disagree about `first_open:` — and both sections
# are incomplete, so neither answer can be reached by accident.

count seqorder
expect_exit "a sequence file whose order differs from filename order exits 0" 0
expect_line "…the order is the sequence file's" "order: sequence"
expect_line "…and first_open is the first-mentioned incomplete section's first open box" \
	"first_open: docs/tasks/z-frontier.md:4"
expect_line "…with its text" "first_open_text: wire the endpoint"
expect_no_line "a bytewise filename sort would have answered a-later.md" \
	"first_open: docs/tasks/a-later.md:3"

# The enumeration itself carries that order, not just the frontier: a consumer reading the `file:`
# lines top-down is reading the sequence.
first_file=$(printf '%s\n' "$CT_OUT" | awk -F': ' '/^file: /{ print $2; exit }')
[ "$first_file" = "docs/tasks/z-frontier.md" ]
record "…and the enumeration leads with the first-mentioned section" $? "got: $first_file"

# --- A `.md` the sequence file mentions under another directory ---
# Reducing such a path to its basename invents a section the project never wrote, counts it as a
# name, and can bind an unrelated file under docs.tasks. Only docs.tasks itself — as configured, or
# `./`-prefixed — makes a directory-carrying mention a section name.

expect_not_out "no mention outside docs.tasks is reported missing" "section_missing:"
expect_no_line "…not the backticked one in prose" "section_missing: history.md"
expect_no_line "…nor the bare one" "section_missing: notes.md"
expect_no_line "…nor one under a deeper directory that merely ENDS in docs.tasks" \
	"section_missing: ghost.md"
expect_line "…and only the real sections are counted as names" "sections_named: 3"
expect_line "a mention spelling out docs.tasks binds its file" "file: docs/tasks/a-later.md"
expect_line "…and the dot-slash-prefixed spelling binds its file too" "file: docs/tasks/m-middle.md"
expect_not_out "…neither of them counted as a rebind — they name the file they bind" "section_bound:"
expect_line "…three sections counted" "units_counted: 3"
expect_line "…and nothing outside docs.tasks in the totals" "total_counts: 2/5"

# --- An unnumbered order list: position is the order ---
# `plan` writes the order as a bullet list so a reorder moves one entry, which holds only if the
# counter reads position alone. `bullets` lists its sections in reverse filename order, each with an
# open box, so filename order and list order disagree about `first_open:`; a list numbered against
# its positions must follow the positions too.

# file_order — the `file:` lines of CT_OUT, in report order, as one space-separated line.
file_order() {
	printf '%s\n' "$CT_OUT" | awk -F': ' '/^file: /{ printf "%s%s", sep, $2; sep = " " }'
}

count bullets
expect_exit "a sequence file written as a bullet list exits 0" 0
expect_line "…the order is the sequence file's" "order: sequence"
got=$(file_order)
[ "$got" = "docs/tasks/reports.md docs/tasks/onboarding.md docs/tasks/archive.md" ]
record "…and the enumeration follows bullet position, not filename order" $? "got: $got"
expect_line "first_open is in the first-listed section" "first_open: docs/tasks/reports.md:4"

# count_copy <dir> — the standard call, against a copy under $WORK.
count_copy() {
	( cd "$1" && sh "$SCRIPT" --config config.json --project-root . ) \
		>"$WORK/.stdout" 2>"$WORK/.stderr"
	CT_STATUS=$?
	CT_OUT=$(cat "$WORK/.stdout")
	CT_ERR=$(cat "$WORK/.stderr")
	CT_ALL="$CT_OUT
$CT_ERR"
}

cp -R "$FIX/bullets" "$WORK/bulletswap"
printf '# Section Sequence\n\n## Order\n\n- **Onboarding** (`onboarding.md`)\n- **Reports** (`reports.md`)\n- **Archive** (`archive.md`)\n' \
	>"$WORK/bulletswap/docs/tasks/sequence.md"
count_copy "$WORK/bulletswap"
expect_exit "the same list with its first two entries swapped exits 0" 0
got=$(file_order)
[ "$got" = "docs/tasks/onboarding.md docs/tasks/reports.md docs/tasks/archive.md" ]
record "…the enumeration follows the swap" $? "got: $got"
expect_line "…and first_open moves to the entry now listed first" \
	"first_open: docs/tasks/onboarding.md:3"
expect_no_line "…not the one that was first before the swap" "first_open: docs/tasks/reports.md:4"

cp -R "$FIX/bullets" "$WORK/numberpos"
printf '# Section Sequence\n\n## Order\n\n2. `reports.md`\n1. `onboarding.md`\n3. `archive.md`\n' \
	>"$WORK/numberpos/docs/tasks/sequence.md"
count_copy "$WORK/numberpos"
expect_exit "a numbered list whose numbers disagree with their positions exits 0" 0
got=$(file_order)
[ "$got" = "docs/tasks/reports.md docs/tasks/onboarding.md docs/tasks/archive.md" ]
record "…the enumeration follows position, never the number" $? "got: $got"
expect_line "…and first_open is in the first-listed entry" "first_open: docs/tasks/reports.md:4"
expect_no_line "…not in the entry numbered 1" "first_open: docs/tasks/onboarding.md:3"

# --- A sequence file that exists and cannot be read ---
# The read failure was discarded, so the run saw zero section names, took the "names no .md
# section" fallback, enumerated the whole directory and reported COMPLETE totals for a ledger it
# never opened — a full enumeration presented as the sequence's own answer. An unreadable ledger is
# the same finding as an unreadable section file, and the fallback line must name the real cause.

mkdir -p "$WORK/lockedseq/docs/tasks"
printf '%s\n' '{ "docs": { "tasks": "docs/tasks/", "tasksIndexFile": null, "tasksSequenceFile": "sequence.md" } }' \
	>"$WORK/lockedseq/config.json"
printf '# Section Sequence\n\n- 01-auth.md\n' >"$WORK/lockedseq/docs/tasks/sequence.md"
printf '# Auth\n\n- [x] login\n- [ ] logout\n' >"$WORK/lockedseq/docs/tasks/01-auth.md"
printf '# Backlog\n\n- [ ] not in the sequence\n' >"$WORK/lockedseq/docs/tasks/99-backlog.md"
chmod 000 "$WORK/lockedseq/docs/tasks/sequence.md" 2>/dev/null

if [ -r "$WORK/lockedseq/docs/tasks/sequence.md" ]; then
	# Running as root, or a filesystem that ignores modes — the state under test cannot be built.
	echo "$(basename "$0"): skipping the unreadable-sequence assertions (mode 000 is still readable here)"
else
	( cd "$WORK/lockedseq" && sh "$SCRIPT" --config config.json --project-root . ) \
		>"$WORK/.stdout" 2>"$WORK/.stderr"
	CT_STATUS=$?
	CT_OUT=$(cat "$WORK/.stdout")
	CT_ERR=$(cat "$WORK/.stderr")
	CT_ALL="$CT_OUT
$CT_ERR"
	expect_exit "an unreadable sequence file is a report line, not a failure" 0
	expect_line "…named on the same channel as any unreadable file" \
		"file_unreadable: docs/tasks/sequence.md"
	expect_out "…and the totals say they are not the whole ledger" "totals_complete: no"
	expect_out "…the fallback names the real cause" "fallback: the sequence file could not be read"
	expect_not_out "…never blaming the file's contents" "names no .md section"
	expect_no_line "…and it is never counted as a unit" "file: docs/tasks/sequence.md"
	[ -z "$CT_ERR" ]
	record "…with no stray shell stderr from the failed read" $? "stderr: $CT_ERR"
fi
chmod 644 "$WORK/lockedseq/docs/tasks/sequence.md" 2>/dev/null

# --- The two "sequence file unusable" causes walk the SAME ladder ---
# Absent and present-but-unreadable are different findings with the same consequence: what the run
# does next — which shape, which index lookup, which enumeration — depends only on the index file's
# state, never on why the sequence file was unusable. Two hand-written copies of that ladder said
# otherwise in one cell each (one named "neither configured ledger file exists", its twin named the
# read failure), and any change to the ladder had to be made twice or diverge. Asserted as a
# COMPARISON rather than by re-listing six messages: the same tree twice, once with the sequence file
# missing and once with it unreadable, checked equal after the cause phrase is folded away — so a
# future divergence fails here even in a cell nobody wrote an expectation for.

# build_ladder_case <dir> <tasksIndexFile-json> <write-index?> <seq-state>
build_ladder_case() {
	blc_dir="$WORK/ladder/$1"
	mkdir -p "$blc_dir/docs/tasks"
	printf '{ "docs": { "tasks": "docs/tasks/", "tasksIndexFile": %s, "tasksSequenceFile": "sequence.md" } }\n' \
		"$2" >"$blc_dir/config.json"
	printf '# A\n\n- [x] one\n- [ ] two\n' >"$blc_dir/docs/tasks/01-a.md"
	printf '# B\n\n- [ ] three\n' >"$blc_dir/docs/tasks/02-b.md"
	if [ "$3" = "index" ]; then
		printf '# Idx\n\n## Phase 1\n\n- [ ] from the index\n' >"$blc_dir/docs/tasks/index.md"
	fi
	if [ "$4" = "locked" ]; then
		printf '# Section Sequence\n\n- 01-a.md\n' >"$blc_dir/docs/tasks/sequence.md"
		chmod 000 "$blc_dir/docs/tasks/sequence.md" 2>/dev/null
	fi
}

# The report with each cause phrase folded to <CAUSE>, and the three lines that are per-cause BY
# DESIGN dropped: the absent cause reports `sequence_missing:`, the unreadable one reports
# `file_unreadable:` and the `totals_complete:` note that follows from it. Everything else — shape,
# configured_shape, the index lookup, the fallback's tail, every count — must match.
ladder_report() {
	( cd "$WORK/ladder/$1" && sh "$SCRIPT" --config config.json --project-root . ) 2>/dev/null \
		| sed -e 's/the sequence file could not be read/<CAUSE>/' \
			-e 's/the sequence file is absent/<CAUSE>/' \
			-e '/^sequence_missing:/d' -e '/^file_unreadable:/d' -e '/^totals_complete:/d'
}

mkdir -p "$WORK/ladder"
build_ladder_case idx-present-locked '"index.md"' index locked
if [ -r "$WORK/ladder/idx-present-locked/docs/tasks/sequence.md" ]; then
	echo "$(basename "$0"): skipping the ladder-parity assertions (mode 000 is still readable here)"
else
	build_ladder_case idx-present-absent '"index.md"' index absent
	build_ladder_case idx-gone-locked '"nope.md"' none locked
	build_ladder_case idx-gone-absent '"nope.md"' none absent
	build_ladder_case idx-null-locked 'null' none locked
	build_ladder_case idx-null-absent 'null' none absent

	for pair in idx-present idx-gone idx-null; do
		ladder_report "$pair-locked" >"$WORK/ladder-locked.txt"
		ladder_report "$pair-absent" >"$WORK/ladder-absent.txt"
		cmp -s "$WORK/ladder-locked.txt" "$WORK/ladder-absent.txt"
		status=$?
		record "both unusable-sequence causes take the same ladder ($pair)" "$status" \
			"$(diff "$WORK/ladder-absent.txt" "$WORK/ladder-locked.txt" | head -6)"
		# And the fold is not vacuous: each report really does state its own cause.
		grep -q '^fallback: <CAUSE>' "$WORK/ladder-locked.txt"
		record "…the unreadable one states its cause on the fallback line ($pair)" $?
		grep -q '^fallback: <CAUSE>' "$WORK/ladder-absent.txt"
		record "…and so does the absent one ($pair)" $?
	done

	# The cause is still distinguishable in the unfolded report — one ladder must not mean one message.
	( cd "$WORK/ladder/idx-null-locked" && sh "$SCRIPT" --config config.json --project-root . ) \
		>"$WORK/.stdout" 2>"$WORK/.stderr"
	CT_STATUS=$?
	CT_OUT=$(cat "$WORK/.stdout")
	CT_ALL="$CT_OUT"
	expect_exit "the unreadable-sequence run still exits 0" 0
	expect_out "…naming the read failure as the cause" \
		"fallback: the sequence file could not be read and no index file is configured"
	( cd "$WORK/ladder/idx-null-absent" && sh "$SCRIPT" --config config.json --project-root . ) \
		>"$WORK/.stdout" 2>"$WORK/.stderr"
	CT_OUT=$(cat "$WORK/.stdout")
	CT_ALL="$CT_OUT"
	expect_out "…while the absent one names absence, in the same sentence shape" \
		"fallback: the sequence file is absent and no index file is configured"
	for c in idx-present-locked idx-gone-locked idx-null-locked; do
		chmod 644 "$WORK/ladder/$c/docs/tasks/sequence.md" 2>/dev/null
	done
fi

# --- The report's line order IS the --help contract ---
# Two documents stating the same order drift, and this pair had: --help promised section_missing
# before section_bound, file_unreadable after uppercase_done, and totals_complete before first_open,
# while the script emitted none of those three that way. A consumer reading top-down met the totals
# and the frontier before being told the counts were partial. The order is extracted from both and
# compared, so neither can move alone. Defined here rather than further down because the runs below
# use it — a line kind that only ever appears in one scenario (file_skipped) is ratcheted only if
# that scenario's own run is order-checked.

# The report keys named in --help, in order. A key line is indented by exactly two spaces and its
# first token is `<key>:`; one line may name two (`file: / file_counts:`); continuation lines are
# indented further, so they can never look like a key.
HELP_ORDER=$(sh "$SCRIPT" --help | awk '
	/^Report \(/ { inr = 1; next }
	inr && /^Exit codes:/ { exit }
	inr && /^  [a-z_]+:/ {
		line = $0
		sub(/^  /, "", line)
		n = split(line, w, /[ \t]+/)
		for (i = 1; i <= n; i++) {
			if (w[i] ~ /^[a-z_]+:$/) print substr(w[i], 1, length(w[i]) - 1)
			else if (w[i] != "/") break
		}
	}')
help_kind_count=$(printf '%s\n' "$HELP_ORDER" | grep -c '^[a-z_]')
[ "$help_kind_count" -ge 18 ]
record "--help's report block yields a usable list of line kinds" $? "got: $help_kind_count"

# assert_report_order <label> — every line kind in CT_OUT, in first-occurrence order, against the
# --help order restricted to the kinds this run actually produced. A kind --help doesn't document at
# all fails here too, since it can never appear in the expected list.
# `criteria_counts:` is placed by its unit, after a `file_counts:` or a `heading_counts:`, so it is
# checked by adjacency instead: a first file without criteria would put it after a `heading:`.
assert_report_order() {
	ro_actual=$(printf '%s\n' "$CT_OUT" | awk -F: '/^[a-z_]+:/ && $1 != "criteria_counts" { if (!ro_seen[$1]++) print $1 }')
	ro_expected=$(printf '%s\n' "$HELP_ORDER" | CT_ACTUAL="$ro_actual" awk '
		BEGIN { n = split(ENVIRON["CT_ACTUAL"], a, "\n"); for (i = 1; i <= n; i++) want[a[i]] = 1 }
		want[$0] && !emitted[$0]++ { print }')
	ro_stray=$(printf '%s\n' "$CT_OUT" | awk '
		/^unit: / { after = ($2 == "file") ? "^file_counts:" : "^(file|heading)_counts:" }
		/^criteria_counts:/ && prev !~ after { print NR ": " $0 }
		{ prev = $0 }')
	[ "$ro_actual" = "$ro_expected" ] && [ -z "$ro_stray" ]
	record "$1" $? "actual: $(printf '%s' "$ro_actual" | tr '\n' ' ')| help: $(printf '%s' "$ro_expected" | tr '\n' ' ')| criteria_counts not after a counts line: $ro_stray"
}

# --- A filename carrying a tab ---
# The scanner's records are tab-separated and the path is a field, so one such name shifted every
# field after it: a heading read as a path, a count read as text, a report that looks ordinary and
# is wrong. clean() already stripped tabs out of headings and item text; the path was the one field
# that entered the stream unguarded. It is refused and named, never silently desynced.

mkdir -p "$WORK/tabname/docs/tasks"
printf '%s\n' '{ "docs": { "tasks": "docs/tasks/", "tasksIndexFile": null, "tasksSequenceFile": null } }' \
	>"$WORK/tabname/config.json"
printf '# A\n\n- [x] first\n- [ ] second\n' >"$WORK/tabname/docs/tasks/a-one.md"
printf '# C\n\n- [ ] third\n' >"$WORK/tabname/docs/tasks/c-three.md"
TAB_NAME=$(printf 'b\ttab.md')
if printf '# B\n\n- [ ] hidden by a tab\n' >"$WORK/tabname/docs/tasks/$TAB_NAME" 2>/dev/null &&
	[ -f "$WORK/tabname/docs/tasks/$TAB_NAME" ]; then
	( cd "$WORK/tabname" && sh "$SCRIPT" --config config.json --project-root . --open-list ) \
		>"$WORK/.stdout" 2>"$WORK/.stderr"
	CT_STATUS=$?
	CT_OUT=$(cat "$WORK/.stdout")
	CT_ERR=$(cat "$WORK/.stderr")
	CT_ALL="$CT_OUT
$CT_ERR"
	expect_exit "a tab-bearing filename is a report line, not a failure" 0
	expect_line "…refused and named, with the tab escaped so the line stays one field" \
		"file_skipped: docs/tasks/b\\ttab.md (unrepresentable byte in filename)"
	expect_out "…and the totals say they are not the whole ledger" "totals_complete: no"
	expect_out "…naming the reason it is short" "unrepresentable filename"
	expect_line "the readable files are still counted" "total_counts: 1/3"
	expect_line "…as two units, not three" "units_counted: 2"
	expect_line "…the first of them intact" "file: docs/tasks/a-one.md"
	expect_line "…and the last one intact, which a desynced record would have mangled" \
		"file: docs/tasks/c-three.md"
	expect_line "…with its counts read as counts" "file_counts: 0/1"
	expect_line "first_open is a real box in a real file" "first_open: docs/tasks/a-one.md:4"
	expect_line "…and the open list carries the file after the skipped one" \
		"open: docs/tasks/c-three.md:3 third"
	# `file_skipped:` appears in no other scenario, so this is the only run that can ratchet its
	# position against --help. Without it the kind is documented in one order and emitted in
	# whatever order the code happens to produce.
	assert_report_order "a run carrying a file_skipped line emits its kinds in the --help order"
	rm -f "$WORK/tabname/docs/tasks/$TAB_NAME"
else
	echo "$(basename "$0"): skipping the tab-filename assertions (this filesystem refuses the name)"
fi

# --- The report's line order, on the ordinary runs ---
# The extractor and assert_report_order are defined further up, with the reasoning; these are the
# baseline scenarios. The maximal ones follow.

count multi config.json --open-list
assert_report_order "a plain multi-section run emits its line kinds in the --help order"

count index config.json --open-list
assert_report_order "a single-index run does too"

# The maximal report: a bound entry, a missing one, an unreadable file, an uppercase done box and
# the open list, all in one run — so every kind that can share a report is ordered against --help
# at once, not one kind per fixture.
mkdir -p "$WORK/maximal/docs/tasks"
printf '%s\n' '{ "docs": { "tasks": "docs/tasks/", "tasksIndexFile": null, "tasksSequenceFile": "sequence.md" } }' \
	>"$WORK/maximal/config.json"
printf '# Section Sequence\n\n- Phase two overview.md\n- 03-missing.md\n- a-open.md\n- b-locked.md\n' \
	>"$WORK/maximal/docs/tasks/sequence.md"
printf '# Overview\n\n- [X] shouted done\n- [ ] still open\n' >"$WORK/maximal/docs/tasks/overview.md"
printf '# A\n\n- [ ] another open one\n' >"$WORK/maximal/docs/tasks/a-open.md"
printf '# B\n\n- [ ] locked away\n' >"$WORK/maximal/docs/tasks/b-locked.md"
chmod 000 "$WORK/maximal/docs/tasks/b-locked.md" 2>/dev/null

if [ -r "$WORK/maximal/docs/tasks/b-locked.md" ]; then
	echo "$(basename "$0"): skipping the maximal-report assertions (mode 000 is still readable here)"
else
	( cd "$WORK/maximal" && sh "$SCRIPT" --config config.json --project-root . --open-list ) \
		>"$WORK/.stdout" 2>"$WORK/.stderr"
	CT_STATUS=$?
	CT_OUT=$(cat "$WORK/.stdout")
	CT_ERR=$(cat "$WORK/.stderr")
	CT_ALL="$CT_OUT
$CT_ERR"
	expect_exit "the maximal report exits 0" 0
	expect_line "…it carries a rebind" "section_bound: Phase two overview.md -> overview.md"
	expect_line "…a missing section" "section_missing: 03-missing.md"
	expect_line "…an unreadable file" "file_unreadable: docs/tasks/b-locked.md"
	expect_line "…an uppercase done box" "uppercase_done: docs/tasks/overview.md:3"
	expect_line "…a partial-totals note" \
		"totals_complete: no (1 file(s) could not be read — their boxes are in no count above)"
	expect_line "…and the frontier, from the first-mentioned incomplete section" \
		"first_open: docs/tasks/overview.md:4"
	assert_report_order "the maximal report emits its line kinds in the --help order"
fi
chmod 644 "$WORK/maximal/docs/tasks/b-locked.md" 2>/dev/null

# The maximal report above cannot carry a `file_skipped:` line: it is a multi-section run, and the
# sequence scan turns a tab into a space, so a tab-named file can never be named by a sequence file.
# The two incompleteness causes therefore meet in the enumerated shape instead — where the note has
# to name BOTH of them, in the order --help documents, beside an uppercase box and the open list.

mkdir -p "$WORK/maximal2/docs/tasks"
printf '%s\n' '{ "docs": { "tasks": "docs/tasks/", "tasksIndexFile": null, "tasksSequenceFile": null } }' \
	>"$WORK/maximal2/config.json"
printf '# A\n\n- [X] shouted done\n- [ ] still open\n' >"$WORK/maximal2/docs/tasks/a-open.md"
printf '# B\n\n- [ ] locked away\n' >"$WORK/maximal2/docs/tasks/b-locked.md"
chmod 000 "$WORK/maximal2/docs/tasks/b-locked.md" 2>/dev/null
TAB_NAME2=$(printf 'c\ttab.md')
if [ -r "$WORK/maximal2/docs/tasks/b-locked.md" ]; then
	echo "$(basename "$0"): skipping the both-causes assertions (mode 000 is still readable here)"
elif printf '# C\n\n- [ ] hidden by a tab\n' >"$WORK/maximal2/docs/tasks/$TAB_NAME2" 2>/dev/null &&
	[ -f "$WORK/maximal2/docs/tasks/$TAB_NAME2" ]; then
	( cd "$WORK/maximal2" && sh "$SCRIPT" --config config.json --project-root . --open-list ) \
		>"$WORK/.stdout" 2>"$WORK/.stderr"
	CT_STATUS=$?
	CT_OUT=$(cat "$WORK/.stdout")
	CT_ERR=$(cat "$WORK/.stderr")
	CT_ALL="$CT_OUT
$CT_ERR"
	expect_exit "a report carrying both incompleteness causes exits 0" 0
	expect_line "…the unreadable file is named" "file_unreadable: docs/tasks/b-locked.md"
	expect_line "…the tab-named one too, with its tab escaped" \
		"file_skipped: docs/tasks/c\\ttab.md (unrepresentable byte in filename)"
	expect_line "…and the note names both causes with their counts" \
		"totals_complete: no (1 file(s) could not be read, 1 file(s) skipped for an unrepresentable filename — their boxes are in no count above)"
	expect_line "the one readable file is still counted" "total_counts: 1/2"
	expect_line "…and its uppercase box noted" "uppercase_done: docs/tasks/a-open.md:3"
	assert_report_order "a report carrying BOTH file_unreadable and file_skipped orders them per --help"
	rm -f "$WORK/maximal2/docs/tasks/$TAB_NAME2"
else
	echo "$(basename "$0"): skipping the both-causes assertions (this filesystem refuses a tab name)"
fi
chmod 644 "$WORK/maximal2/docs/tasks/b-locked.md" 2>/dev/null

# --- Success criteria are a done-gate, not tasks ---
# A project that keeps its success criteria as checkboxes had every one read as an open task, so
# totals ran high and, once a section's tasks were ticked, first_open would point a session at a
# criterion. Nested headings stay inside the criteria; the next heading at its depth ends them.

mkdir -p "$WORK/criteria/docs/tasks"
printf '%s\n' '{ "docs": { "tasks": "docs/tasks/", "tasksIndexFile": null, "tasksSequenceFile": null } }' \
	>"$WORK/criteria/config.json"
printf '# A\n\n### A-1: One\n\n- [x] first task\n\n## Success Criteria\n\n- [x] met already\n\n### Part 2\n\n- [ ] a nested criterion\n\n## After\n\n- [ ] a task after the criteria\n' \
	>"$WORK/criteria/docs/tasks/a-first.md"
printf '# B\n\n- [x] every task done\n\n## success criteria\n\n- [ ] only a criterion is open here\n' \
	>"$WORK/criteria/docs/tasks/b-second.md"
( cd "$WORK/criteria" && sh "$SCRIPT" --config config.json --project-root . --open-list ) \
	>"$WORK/.stdout" 2>"$WORK/.stderr"
CT_STATUS=$?
CT_OUT=$(cat "$WORK/.stdout")
CT_ERR=$(cat "$WORK/.stderr")
CT_ALL="$CT_OUT
$CT_ERR"
expect_exit "a ledger with success criteria exits 0" 0
expect_line "a criterion is in no task count" "total_counts: 2/3"
expect_line "…the file's tasks exclude it" "file_counts: 1/2"
expect_line "…its criteria are counted apart, nested ones included" "criteria_counts: 1/2"
expect_line "…in any case of the heading" "criteria_counts: 0/1"
expect_line "the heading after the criteria holds tasks again" "open: docs/tasks/a-first.md:17 a task after the criteria"
expect_line "an unmet criterion is listed as one" "criteria_open: docs/tasks/a-first.md:13 a nested criterion"
expect_not_out "…and never as an open task" "
open: docs/tasks/b-second.md"
expect_not_out "the criteria heading opens no task unit" "heading: Success Criteria"
expect_line "first_open is a task, never a criterion" "first_open: docs/tasks/a-first.md:17"
assert_report_order "a run carrying criteria emits its kinds in the --help order"
( cd "$WORK/criteria" && sh "$SCRIPT" --config config.json --project-root . --section b-second ) \
	>"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_line "a section whose only open box is a criterion has no open task" "first_open: (none)"
expect_line "…while its criteria still say what is unmet" "criteria_counts: 0/1"
expect_line "…and name the unmet one as the frontier" "criteria_due: docs/tasks/b-second.md:7 only a criterion is open here"

# The last section done but for a criterion: first_open: is (none), and a reader of that line alone
# declared the ledger complete. The first file has no criteria, so criteria_counts: first appears
# after a heading: line — the order check has to take it by its unit.
mkdir -p "$WORK/crit-last/docs/tasks"
cp "$WORK/criteria/config.json" "$WORK/crit-last/config.json"
printf '# A\n\n- [x] a\n' >"$WORK/crit-last/docs/tasks/a.md"
printf '# B\n\n- [x] b\n\n## Success criteria\n\n- [ ] b holds\n- [X] b ships\n' >"$WORK/crit-last/docs/tasks/b.md"
( cd "$WORK/crit-last" && sh "$SCRIPT" --config config.json --project-root . ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_line "a last section with every task done has no first open task" "first_open: (none)"
expect_line "…and its unmet criterion is due, without --open-list" "criteria_due: docs/tasks/b.md:7 b holds"
expect_line "an uppercase criterion is noted like an uppercase task" "uppercase_done: docs/tasks/b.md:8"
assert_report_order "criteria_counts: first seen after a heading: still keeps the --help order"

# The single-index shape: the unit is a heading, so a criterion belongs to the heading its Success
# criteria heading sits under, and to the ledger when it sits under none. Phase 1's task sits under a
# child heading a --section on the phase does not match.
mkdir -p "$WORK/crit-index/docs/tasks"
printf '%s\n' '{ "docs": { "tasks": "docs/tasks/", "tasksIndexFile": "index.md", "tasksSequenceFile": null } }' \
	>"$WORK/crit-index/config.json"
printf '## Success criteria\n\n- [ ] the whole ledger holds\n\n## Phase 1\n\n### Task A\n\n- [ ] a\n\n### Success criteria\n\n- [x] p1 met\n- [ ] p1 unmet\n\n## Phase 2\n\n- [x] b\n\n### Success criteria\n\n- [ ] p2 unmet\n' \
	>"$WORK/crit-index/docs/tasks/index.md"
( cd "$WORK/crit-index" && sh "$SCRIPT" --config config.json --project-root . --open-list ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_out "a phase's criteria are counted under the phase" "heading: Phase 1
heading_counts: 0/0
criteria_counts: 1/2"
expect_out "…each phase its own" "heading: Phase 2
heading_counts: 1/1
criteria_counts: 0/1"
expect_out "criteria under no heading belong to the ledger" "file_counts: 1/2
criteria_counts: 0/1"
expect_not_out "a phase with a task open under a child heading has nothing due" "criteria_due:"
assert_report_order "a single-index run carrying criteria keeps the --help order"
( cd "$WORK/crit-index" && sh "$SCRIPT" --config config.json --project-root . --open-list --section 'Phase 2' ) \
	>"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_line "a heading --section carries its criteria" "criteria_counts: 0/1"
expect_line "…and lists the unmet ones" "criteria_open: docs/tasks/index.md:22 p2 unmet"
expect_no_line "…but not another phase's" "criteria_open: docs/tasks/index.md:14 p1 unmet"
expect_line "…and names them due when its tasks are done" "criteria_due: docs/tasks/index.md:22 p2 unmet"
sed 's/- \[ \] a$/- [x] a/' "$WORK/crit-index/docs/tasks/index.md" >"$WORK/crit-index/docs/tasks/index.tmp"
mv "$WORK/crit-index/docs/tasks/index.tmp" "$WORK/crit-index/docs/tasks/index.md"
( cd "$WORK/crit-index" && sh "$SCRIPT" --config config.json --project-root . ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_line "every task done: the first phase's criteria are the frontier" "criteria_due: docs/tasks/index.md:14 p1 unmet"
expect_no_line "…not the ledger's, whose span encloses it" "criteria_due: docs/tasks/index.md:3 the whole ledger holds"
expect_no_line "…nor the next phase's" "criteria_due: docs/tasks/index.md:22 p2 unmet"
expect_line "the frontier unit is the due criteria's phase" "frontier: heading Phase 1"
expect_line "…with its own task counts, as its heading_counts: line has them" "frontier_counts: 0/0"
expect_line "…and its criteria" "frontier_criteria: 1/2"

# --- frontier: the unit the next item sits in, so no reader picks it by a rule of its own ---
# "The first open section" is not it: a title heading holding the closing criteria is open before
# its phases are done. The lines carry their own counts because a heading name can repeat.
mkdir -p "$WORK/frontier/docs/tasks"
cp "$WORK/crit-index/config.json" "$WORK/frontier/config.json"
printf '# Ledger\n\n## Phase 1\n\n- [x] T-1 one\n- [ ] T-3 three\n\n## Phase 2\n\n- [ ] T-4 four\n\n## Success criteria\n\n- [ ] ships in prod\n' \
	>"$WORK/frontier/docs/tasks/index.md"
( cd "$WORK/frontier" && sh "$SCRIPT" --config config.json --project-root . ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_line "a title heading's criteria do not make it the frontier over first_open:'s phase" \
	"frontier: heading Phase 1"
expect_line "…whose counts are the phase's" "frontier_counts: 1/2"
expect_not_out "…and which has no criteria line of its own" "frontier_criteria:"
assert_report_order "a run carrying frontier: keeps the --help order"

printf '## Success criteria\n\n- [ ] ships in prod\n\n## Phase 1\n\n- [x] T-1 one\n\n## Phase 2\n\n- [x] T-2 two\n' \
	>"$WORK/frontier/docs/tasks/index.md"
( cd "$WORK/frontier" && sh "$SCRIPT" --config config.json --project-root . ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_line "a due criterion under no heading makes the ledger itself the frontier" \
	"frontier: file docs/tasks/index.md"
expect_line "…with the ledger's task counts" "frontier_counts: 2/2"
expect_line "…and the ledger's criteria" "frontier_criteria: 0/1"
assert_report_order "a run whose frontier is the whole ledger keeps the --help order"

printf -- '- [x] T-0 zero\n\n## Success criteria\n\n- [ ] ships in prod\n\n## Phase 1\n\n- [x] T-1 one\n' \
	>"$WORK/frontier/docs/tasks/index.md"
( cd "$WORK/frontier" && sh "$SCRIPT" --config config.json --project-root . ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_line "…even beside boxes before the first heading, which are a unit of their own" \
	"frontier: file docs/tasks/index.md"

printf '## Phase 1\n\n### Tasks\n\n- [x] T-1 one\n\n## Phase 2\n\n### Tasks\n\n- [ ] T-2 two\n' \
	>"$WORK/frontier/docs/tasks/index.md"
( cd "$WORK/frontier" && sh "$SCRIPT" --config config.json --project-root . ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_line "a repeated heading name is the frontier by its own counts" "frontier: heading Tasks"
expect_line "…the second Tasks's, not the first's" "frontier_counts: 0/1"

printf '## Phase 1\n\n- [x] T-1 one\n\n### Success criteria\n\n- [x] holds\n' \
	>"$WORK/frontier/docs/tasks/index.md"
( cd "$WORK/frontier" && sh "$SCRIPT" --config config.json --project-root . ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_line "a complete ledger has no first open task" "first_open: (none)"
expect_not_out "…and no frontier" "frontier"

( cd "$WORK/criteria" && sh "$SCRIPT" --config config.json --project-root . ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_line "where the unit is a file, the frontier is first_open:'s file" "frontier: file docs/tasks/a-first.md"
expect_line "…with its file_counts:" "frontier_counts: 1/2"
expect_line "…and its criteria_counts:" "frontier_criteria: 1/2"
( cd "$WORK/crit-last" && sh "$SCRIPT" --config config.json --project-root . ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT"
expect_line "…and criteria_due:'s file when one is due" "frontier: file docs/tasks/b.md"
expect_line "…its tasks done" "frontier_counts: 1/1"
expect_line "…and its criteria not" "frontier_criteria: 1/2"

# --- The committed fixtures, after every run above ---

# ─── --task: a task's own box, by its ID ─────────────────────────────────────────────────
TK="$WORK/task-lookup"
mkdir -p "$TK/docs"
printf '{"docs":{"tasks":"docs/","tasksIndexFile":"index.md","tasksSequenceFile":"seq.md"}}\n' > "$TK/config.json"
printf -- '- a.md\n- [ ] T-9 is in the sequence file\n' > "$TK/docs/seq.md"
printf -- '- [ ] T-1 mirror line\n' > "$TK/docs/index.md"
cat > "$TK/docs/a.md" <<'EOF'
# A
### T-1: first task
- [ ] **Goal:** one thing, so T-2 can follow.
  - [ ] a sub-box under T-1
### T-2: second
- [x] **Goal:** two.
### T-10: tenth
- [ ] **Goal:** ten.
```
### T-7: fenced
- [ ] fenced box
```
## Success criteria
- [ ] T-3 criterion only
## More
### T-8: eighth
- [ ] **Goal:** eight.
EOF
cat > "$TK/docs/b.md" <<'EOF'
- [ ] T-4 lives in a file the sequence does not name
- [ ] mentions T-5 in passing
### Notes on T-6
- [ ] a box under a heading that only mentions T-6
- [ ] T-8 is also named at the start of this box
### T-11 — written up with no box
Status: not started, and T-12 is only mentioned here.
EOF
task() { ( cd "$TK" && sh "$SCRIPT" --config config.json --project-root . --task "$@" ) >"$WORK/.stdout" 2>"$WORK/.stderr"; CT_STATUS=$?; CT_OUT=$(cat "$WORK/.stdout"); CT_ALL="$CT_OUT
$(cat "$WORK/.stderr")"; }

task T-1
expect_exit "--task exits 0" 0
expect_line "a heading starting with the ID names the first box under it" "task: docs/a.md:3 open **Goal:** one thing, so T-2 can follow."
expect_line "…and the index box is its mirror, ranked on its own" "task_mirror: docs/index.md:1 open T-1 mirror line"
expect_no_line "T-10 is not T-1" "task: docs/a.md:8 open **Goal:** ten."
[ "$(printf '%s\n' "$CT_OUT" | grep -c '^task: ')" -eq 1 ]
record "one task: line — the sub-box and the T-1 mentions are outranked" $? "$CT_OUT"
task T-2
expect_line "a heading outranks a box that mentions the ID" "task: docs/a.md:6 done **Goal:** two."
task T-8
expect_line "a heading starting with the ID outranks a box starting with it" "task: docs/a.md:17 open **Goal:** eight."
expect_no_line "…so the box is not printed" "task: docs/b.md:5 open T-8 is also named at the start of this box"
task T-4
expect_line "a box starting with the ID, in a file the sequence does not name" "task: docs/b.md:1 open T-4 lives in a file the sequence does not name"
task T-5
expect_line "a box that only mentions the ID is the last resort" "task: docs/b.md:2 open mentions T-5 in passing"
task T-6
expect_line "a heading that only mentions the ID names its first box" "task: docs/b.md:4 open a box under a heading that only mentions T-6"
task T-11
expect_line "a heading with no box under it is reported unboxed, with its line" "task_unboxed: docs/b.md:6 T-11 — written up with no box"
task T-12
expect_line "a mention outside any heading or box is still missing" "task_missing: T-12"
for id in T-3 T-7 T-9; do
	task "$id"
	expect_line "$id is no task: a criterion, a fenced box, or the sequence file" "task_missing: $id"
done
# expect_whole <label> <stdout> — exit 0 and exactly this stdout: a line too many fails as one too few.
expect_whole() {
	[ "$CT_STATUS" -eq 0 ] && [ "$CT_OUT" = "$2" ]
	record "$1" $? "exit $CT_STATUS; stdout: $CT_OUT"
}
for case in "T-1|task: docs/a.md:3 open **Goal:** one thing, so T-2 can follow.
task_mirror: docs/index.md:1 open T-1 mirror line" \
	"T-2|task: docs/a.md:6 done **Goal:** two." "T-8|task: docs/a.md:17 open **Goal:** eight." \
	"T-4|task: docs/b.md:1 open T-4 lives in a file the sequence does not name" \
	"T-5|task: docs/b.md:2 open mentions T-5 in passing" \
	"T-6|task: docs/b.md:4 open a box under a heading that only mentions T-6" \
	"T-11|task_unboxed: docs/b.md:6 T-11 — written up with no box" \
	"T-12|task_missing: T-12" "T-3|task_missing: T-3" "T-7|task_missing: T-7" "T-9|task_missing: T-9"; do
	task "${case%%|*}"
	expect_whole "--task ${case%%|*} without --section: the whole report is unchanged" "${case#*|}"
done
printf '{"docs":{"tasks":"docs/","tasksIndexFile":"index.md","tasksSequenceFile":null}}\n' > "$TK/single.json"
( cd "$TK" && sh "$SCRIPT" --config single.json --project-root . --task T-4 ) >"$WORK/.stdout" 2>&1
CT_STATUS=$?
CT_OUT=$(cat "$WORK/.stdout")
expect_line "the single-index ledger's own box is a task, never a mirror" "task: docs/b.md:1 open T-4 lives in a file the sequence does not name"
expect_whole "…the whole report unchanged (single-index)" "task: docs/b.md:1 open T-4 lives in a file the sequence does not name"
printf -- '- [ ] T-4 in the ledger\n' >> "$TK/docs/index.md"
( cd "$TK" && sh "$SCRIPT" --config single.json --project-root . --task T-4 ) >"$WORK/.stdout" 2>&1
CT_STATUS=$?
CT_OUT=$(cat "$WORK/.stdout")
expect_line "…and in that shape the index match is a task: line too" "task: docs/index.md:2 open T-4 in the ledger"
expect_whole "…the whole report unchanged (single-index, two matches)" "task: docs/b.md:1 open T-4 lives in a file the sequence does not name
task: docs/index.md:2 open T-4 in the ledger"
cp "$TK/docs/b.md" "$TK/docs/c-locked.md"
chmod 000 "$TK/docs/c-locked.md" 2>/dev/null
if [ -r "$TK/docs/c-locked.md" ]; then
	echo "$(basename "$0"): skipping the unsearched-file --task assertions (mode 000 is still readable here)"
else
	task T-99
	expect_line "an unsearched file is named" "file_unreadable: docs/c-locked.md"
	expect_line "…and the lookup says it is incomplete, so task_missing: is no answer" \
		"totals_complete: no (1 file(s) not searched — a task in them is in no line below)"
	expect_whole "…the whole report unchanged (an unsearched file)" "file_unreadable: docs/c-locked.md
totals_complete: no (1 file(s) not searched — a task in them is in no line below)
task_missing: T-99"
fi
chmod 644 "$TK/docs/c-locked.md" 2>/dev/null
( cd "$TK" && sh "$SCRIPT" --config config.json --project-root . --task T-1 --open-list ) >/dev/null 2>&1
[ $? -eq 1 ]; record "--task with --open-list is a usage error" $?
( cd "$TK" && sh "$SCRIPT" --config config.json --project-root . --task T-1 --section a --open-list ) >/dev/null 2>&1
[ $? -eq 1 ]; record "--task with --section and --open-list is a usage error" $?
( cd "$TK" && sh "$SCRIPT" --config config.json --project-root . --task "" ) >/dev/null 2>&1
[ $? -eq 1 ]; record "an empty --task is a usage error" $?
( cd "$TK" && sh "$SCRIPT" --config config.json --project-root . ) >"$WORK/.stdout" 2>&1
! grep -qE '^task(_mirror|_missing)?: ' "$WORK/.stdout"; record "a counting run prints no task lines" $?

# ─── plan_doc: the plan document of the next item ────────────────────────────────────────
PD="$WORK/plan-doc"
mkdir -p "$PD/docs"
printf '{"docs":{"tasks":"docs/","tasksIndexFile":"index.md","tasksSequenceFile":null}}\n' > "$PD/single.json"
printf '{"docs":{"tasks":"docs/"}}\n' > "$PD/files.json"
printf '# Words\n\n**Acceptance criteria:** x.\n' > "$PD/docs/words.md"
printf '# Other\n' > "$PD/docs/other.md"
printf '# Later\n' > "$PD/docs/later.md"
cat > "$PD/docs/index.md" <<'EOF'
# Index

## Done (other.md)

- [x] O-1 finished

## Words — see words.md

- [ ] W-1 colors
- [ ] W-2 shapes

## Later — later.md

- [x] T-1 shipped

## Loose

- [ ] L-1 unplanned
EOF
pd() { ( cd "$PD" && sh "$SCRIPT" --config "$1" --project-root . ) >"$WORK/.stdout" 2>&1; CT_OUT=$(cat "$WORK/.stdout"); }
pd files.json
expect_line "where the unit is a file, the plan is that file" "plan_doc: docs/index.md"
pd single.json
expect_line "single-index: the plan is the .md the next item's section names" "plan_doc: docs/words.md"
expect_no_line "…never one an earlier section names" "plan_doc: docs/other.md"
expect_no_line "…nor one a later section names" "plan_doc: docs/later.md"
sed -i.bak 's/- \[ \] W-1 colors/- [x] W-1 colors/; s/- \[ \] W-2 shapes/- [x] W-2 shapes/' "$PD/docs/index.md"
pd single.json
expect_line "…and the index itself when the section names no .md" "plan_doc: docs/index.md"
sed -i.bak 's/- \[ \] L-1 unplanned/- [x] L-1 unplanned/' "$PD/docs/index.md"
pd single.json
expect_not_out "a complete ledger has no next item, so no plan_doc" "plan_doc:"
# A tasks folder whose name holds a colon, digits and a space, and a criterion whose text holds one
# too: the plan document path is never cut at it.
PC="$WORK/plan-doc-colon"
mkdir -p "$PC/a:12 b" "$PC/c:3 d" "$PC/e:4 f"
printf '{"docs":{"tasks":"a:12 b/"}}\n' > "$PC/files.json"
printf '{"docs":{"tasks":"c:3 d/"}}\n' > "$PC/due.json"
printf '{"docs":{"tasks":"e:4 f/","tasksIndexFile":"index.md","tasksSequenceFile":null}}\n' > "$PC/single.json"
printf '# T\n\n- [ ] one\n' > "$PC/a:12 b/t.md"
printf '# U\n\n- [x] done\n\n## Success criteria\n\n- [ ] port:8 x holds\n' > "$PC/c:3 d/u.md"
printf '# Index\n\n## Words, see words.md\n\n- [ ] W-1 colors\n' > "$PC/e:4 f/index.md"
printf '# Words\n' > "$PC/e:4 f/words.md"
pc() { ( cd "$PC" && sh "$SCRIPT" --config "$1" --project-root . ) >"$WORK/.stdout" 2>&1; CT_OUT=$(cat "$WORK/.stdout"); }
pc files.json
expect_line "a folder name with colon-digits-space: the plan is the item's whole file" "plan_doc: a:12 b/t.md"
pc due.json
expect_line "…a due criterion whose text holds colon-digits-space: its whole file" "plan_doc: c:3 d/u.md"
pc single.json
expect_line "…single-index in such a folder: the .md the item's section names" "plan_doc: e:4 f/words.md"

# ─── Without --config: the config is the one resolve-config.sh finds ─────────────────────
# The plan store sits under HOME and its key comes from git, so both are pinned to this run.
HOME=$(cd "$WORK" && pwd -P)/home
GIT_CONFIG_GLOBAL=/dev/null
GIT_CONFIG_SYSTEM=/dev/null
export HOME GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM
mkdir -p "$HOME"

# at <dir> <args…> — the script run from <dir>, captured as run captures it.
at() {
	at_dir=$1
	shift
	( cd "$at_dir" && sh "$SCRIPT" "$@" ) >"$WORK/.stdout" 2>"$WORK/.stderr"
	CT_STATUS=$?
	CT_OUT=$(cat "$WORK/.stdout")
	CT_ERR=$(cat "$WORK/.stderr")
	CT_ALL="$CT_OUT
$CT_ERR"
}

# store_of <dir> — the store tasks folder of a root, derived here rather than asked of the lookup.
store_of() {
	printf '%s/.claude-core-workflow/%s/tasks' "$HOME" \
		"$(cd "$1" && pwd -P | LC_ALL=C tr -d '\n' | LC_ALL=C tr -c 'A-Za-z0-9' '-')"
}

PROJECT_CFG=.claude/workflow.config.json
PERSONAL_CFG=.claude/workflow.config.local.json

for shape in multi index plain; do
	cp -R "$FIX/$shape" "$WORK/lk-$shape"
	mkdir -p "$WORK/lk-$shape/.claude"
	cp "$FIX/$shape/config.json" "$WORK/lk-$shape/$PROJECT_CFG"
	at "$WORK/lk-$shape" --config "$PROJECT_CFG" --project-root .
	given_status=$CT_STATUS
	cp "$WORK/.stdout" "$WORK/lk-given.txt"
	at "$WORK/lk-$shape" --project-root .
	expect_exit "no --config finds the project config ($shape)" 0
	[ "$given_status" -eq 0 ] && [ -s "$WORK/lk-given.txt" ] && cmp -s "$WORK/lk-given.txt" "$WORK/.stdout"
	record "…and prints the same bytes as --config naming it ($shape)" $? \
		"$(diff "$WORK/lk-given.txt" "$WORK/.stdout" | head -6)"
done

mkdir -p "$WORK/lk-personal/.claude"
cp -R "$FIX/multi/docs" "$WORK/lk-personal/docs"
cp "$FIX/multi/config.json" "$WORK/lk-personal/$PERSONAL_CFG"
at "$WORK/lk-personal" --project-root .
expect_exit "no --config with only the personal config counts" 0
expect_line "…from that config's docs.tasks" "total_counts: 6/9"

mkdir -p "$WORK/lk-none"
at "$WORK/lk-none" --project-root .
expect_exit "no --config and no config in the root exits 3" 3
[ -z "$CT_OUT" ]
record "…with nothing on stdout" $? "stdout: $CT_OUT"
expect_out "…saying no config was found for the root" "no config was found"

at "$WORK/elsewhere" --project-root "$WORK/lk-personal"
expect_exit "no --config, run from another directory, looks up the root given" 0
expect_line "…counting that root's ledger" "tasks_dir: $WORK/lk-personal/docs/tasks"
expect_line "…all of it" "total_counts: 6/9"

mkdir -p "$WORK/lk-locked"
chmod 000 "$WORK/lk-locked" 2>/dev/null
if ( cd "$WORK/lk-locked" ) 2>/dev/null; then
	echo "$(basename "$0"): skipping the failed-lookup assertions (mode 000 is still enterable here)"
else
	at "$WORK" --project-root "$WORK/lk-locked"
	expect_exit "a lookup that fails for another reason exits 1" 1
	expect_out "…passing on the lookup's line" "cannot enter --project-root"
fi
chmod 755 "$WORK/lk-locked" 2>/dev/null

# ─── docs.tasks "uncommitted": the store's tasks folder ───────────────────────────────────
UNC_CFG='{ "docs": { "tasks": "uncommitted", "tasksIndexFile": null, "tasksSequenceFile": null } }'

REPO="$WORK/repo"
mkdir -p "$REPO/.claude"
git init -q "$REPO" 2>/dev/null
git -C "$REPO" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init 2>/dev/null
git -C "$REPO" worktree add -q --detach "$WORK/repo-wt" 2>/dev/null
printf '%s\n' "$UNC_CFG" >"$REPO/$PERSONAL_CFG"
REPO_STORE=$(store_of "$REPO")
mkdir -p "$REPO_STORE"
printf '# A\n\n- [x] one\n- [ ] two\n' >"$REPO_STORE/01-a.md"

at "$REPO" --project-root .
expect_exit "uncommitted, no --config, in a git repository counts" 0
expect_line "…tasks_dir: is the store's tasks folder" "tasks_dir: $REPO_STORE"
expect_line "…whose file is counted" "file: $REPO_STORE/01-a.md"
expect_line "…all of it" "total_counts: 1/2"
cp "$WORK/.stdout" "$WORK/unc-repo.txt"

if [ -f "$WORK/repo-wt/.git" ]; then
	at "$WORK/repo-wt" --project-root .
	expect_exit "uncommitted from a linked worktree counts" 0
	expect_line "…from the main checkout's store" "tasks_dir: $REPO_STORE"
	expect_line "…all of it" "total_counts: 1/2"
else
	echo "$(basename "$0"): skipping the linked-worktree assertions (git worktree add failed)"
fi

ln -s "$REPO" "$WORK/repo-link"
at "$REPO" --config "$WORK/repo-link/$PERSONAL_CFG" --project-root .
expect_exit "uncommitted, --config naming the file the lookup finds, through a symlink, counts" 0
cmp -s "$WORK/unc-repo.txt" "$WORK/.stdout"
record "…with the same stdout as without --config" $? "$(diff "$WORK/unc-repo.txt" "$WORK/.stdout" | head -6)"
at "$REPO" --config "$PERSONAL_CFG" --project-root .
expect_exit "…and as a relative path" 0
expect_line "…counting the store" "tasks_dir: $REPO_STORE"

printf '%s\n' "$UNC_CFG" >"$WORK/unc-copy.json"
at "$REPO" --config "$WORK/unc-copy.json" --project-root .
expect_exit "uncommitted, --config naming a copy outside the root, exits 5" 5
[ -z "$CT_OUT" ]
record "…counting nothing" $? "stdout: $CT_OUT"
expect_out "…telling the caller to leave --config out" "leave --config out"
mkdir -p "$WORK/unc-none"
at "$WORK/unc-none" --config "$WORK/unc-copy.json" --project-root .
expect_exit "…the same when the root holds no config" 5
expect_out "…with the same line" "leave --config out"

mkdir -p "$WORK/unc-nostore/.claude"
printf '%s\n' "$UNC_CFG" >"$WORK/unc-nostore/$PROJECT_CFG"
NOSTORE=$(store_of "$WORK/unc-nostore")
at "$WORK/unc-nostore" --project-root .
expect_exit "uncommitted with no store folder exits 5" 5
expect_out "…naming the store path" "$NOSTORE"
( cd "$REPO" && unset HOME && sh "$SCRIPT" --project-root . ) >"$WORK/.stdout" 2>"$WORK/.stderr"
CT_STATUS=$?
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT
$(cat "$WORK/.stderr")"
expect_exit "uncommitted with HOME unset exits 5" 5
expect_out "…passing on the lookup's cause" "HOME is not set"

rel_n=0
for value in uncommitted/ Uncommitted ./uncommitted; do
	dir=${value#./}
	dir=${dir%/}
	rel_n=$((rel_n + 1))
	rel="$WORK/rel-$rel_n"
	mkdir -p "$rel/.claude" "$rel/$dir"
	printf '{ "docs": { "tasks": "%s", "tasksIndexFile": null, "tasksSequenceFile": null } }\n' "$value" \
		>"$rel/$PROJECT_CFG"
	printf -- '- [ ] here\n' >"$rel/$dir/01.md"
	at "$rel" --config "$PROJECT_CFG" --project-root .
	expect_exit "docs.tasks $value is a relative directory" 0
	expect_line "…under the root" "tasks_dir: ${value%/}"
	at "$rel" --project-root .
	expect_exit "…without --config too ($value)" 0
	expect_line "…counted there ($value)" "total_counts: 0/1"
done

mkdir -p "$WORK/unc-multi/.claude"
printf '%s\n' '{ "docs": { "tasks": "uncommitted", "tasksIndexFile": null, "tasksSequenceFile": "sequence.md" } }' \
	>"$WORK/unc-multi/$PROJECT_CFG"
MS_STORE=$(store_of "$WORK/unc-multi")
mkdir -p "$MS_STORE"
printf '# Sequence\n\n- 01-a.md\n- uncommitted/02-b.md\n' >"$MS_STORE/sequence.md"
printf -- '- [ ] a\n' >"$MS_STORE/01-a.md"
printf -- '- [ ] b\n' >"$MS_STORE/02-b.md"
at "$WORK/unc-multi" --project-root .
expect_exit "the multi-section shape in the store counts" 0
expect_line "…a bare name binds its file" "file: $MS_STORE/01-a.md"
expect_no_line "…a mention under uncommitted/ does not" "file: $MS_STORE/02-b.md"
expect_line "…and is no section name" "sections_named: 1"

mkdir -p "$WORK/pl-root/.claude" "$WORK/pl-outside"
printf '%s\n' '{ "docs": { "tasks": ".claude/plans/", "tasksIndexFile": null, "tasksSequenceFile": "sequence.md" } }' \
	>"$WORK/pl-root/$PROJECT_CFG"
printf -- '- 01-a.md\n' >"$WORK/pl-outside/sequence.md"
printf -- '- [x] a\n- [ ] b\n' >"$WORK/pl-outside/01-a.md"
ln -s "$WORK/pl-outside" "$WORK/pl-root/.claude/plans"
at "$WORK/pl-root" --config "$PROJECT_CFG" --project-root .
expect_exit "a symlinked .claude/plans/ outside the root counts with --config" 0
expect_line "…all of it" "total_counts: 1/2"
cp "$WORK/.stdout" "$WORK/pl-given.txt"
at "$WORK/pl-root" --project-root .
expect_exit "…and without" 0
cmp -s "$WORK/pl-given.txt" "$WORK/.stdout"
record "…with the same stdout" $? "$(diff "$WORK/pl-given.txt" "$WORK/.stdout" | head -6)"

# ─── the store lookup: the config's name, the root it runs for, a failure that is not "no config" ───
mkdir -p "$WORK/unc-both/.claude"
printf '%s\n' "$UNC_CFG" >"$WORK/unc-both/$PROJECT_CFG"
printf '%s\n' "$UNC_CFG" >"$WORK/unc-both/$PERSONAL_CFG"
at "$WORK/unc-both" --config "$PERSONAL_CFG" --project-root .
expect_exit "uncommitted, --config naming the personal file beside a project config, exits 5" 5
[ -z "$CT_OUT" ]
record "…counting nothing (personal beside project)" $? "stdout: $CT_OUT"
expect_out "…telling the caller to leave --config out (personal beside project)" "leave --config out"

at / --project-root "$REPO"
expect_exit "uncommitted, run from another directory with an absolute --project-root, counts" 0
expect_line "…that root's store" "tasks_dir: $REPO_STORE"
expect_line "…all of it (other directory)" "total_counts: 1/2"
at / --config "$REPO/$PERSONAL_CFG" --project-root "$REPO"
expect_exit "…and with --config naming the root's config, from another directory" 0
expect_line "…the same store (other directory, --config)" "tasks_dir: $REPO_STORE"

mkdir -p "$WORK/unc-locked"
chmod 000 "$WORK/unc-locked" 2>/dev/null
if ( cd "$WORK/unc-locked" ) 2>/dev/null; then
	echo "$(basename "$0"): skipping the failed-store-lookup assertions (mode 000 is still enterable here)"
else
	at "$WORK" --config "$WORK/unc-copy.json" --project-root "$WORK/unc-locked"
	expect_exit "uncommitted with --config, and a lookup that fails for another reason, exits 1" 1
	expect_out "…with the lookup's own line" "cannot enter --project-root"
	expect_not_out "…not the leave --config out line" "leave --config out"
fi
chmod 755 "$WORK/unc-locked" 2>/dev/null

# ─── docs.tasks that is a symlink to a folder ─────────────────────────────────────────────
mkdir -p "$WORK/sl-outside/real" "$WORK/sl-other"
printf -- '- [ ] T-1 first\n- [ ] T-2 second\n- [x] T-3 third\n' >"$WORK/sl-outside/01-a.md"
printf -- '- [ ] never counted\n' >"$WORK/sl-other/02-x.md"
ln -s "$WORK/sl-other" "$WORK/sl-outside/sub"
ln -s "$WORK/sl-other" "$WORK/sl-outside/sub.md"
for shape in sections multi; do
	mkdir -p "$WORK/sl-$shape/.claude"
	if [ "$shape" = multi ]; then
		seq=sequence.md
		printf -- '- see 01-a.md\n' >"$WORK/sl-outside/sequence.md"
	else
		seq=null
	fi
	[ "$seq" = null ] || seq="\"$seq\""
	printf '{ "docs": { "tasks": ".claude/plans/", "tasksIndexFile": null, "tasksSequenceFile": %s } }\n' "$seq" \
		>"$WORK/sl-$shape/$PROJECT_CFG"
	ln -s "$WORK/sl-outside" "$WORK/sl-$shape/.claude/plans"
	at "$WORK/sl-$shape" --config "$PROJECT_CFG" --project-root . --open-list
	expect_exit "a symlinked docs.tasks, $shape shape, with --config counts" 0
	expect_line "…1 of 3 ($shape, --config)" "total_counts: 1/3"
	if [ "$shape" = multi ]; then
		expect_not_out "…its section name binds the file under the symlink" "section_missing:"
	fi
	expect_line "…listing the first open item ($shape, --config)" "open: .claude/plans/01-a.md:1 T-1 first"
	expect_line "…and the second ($shape, --config)" "open: .claude/plans/01-a.md:2 T-2 second"
	expect_not_out "…nothing from a symlink inside it ($shape, --config)" "never counted"
	at "$WORK/sl-$shape" --project-root . --open-list
	expect_exit "…and without --config ($shape)" 0
	expect_line "…1 of 3 ($shape, no --config)" "total_counts: 1/3"
	expect_line "…listing the first open item ($shape, no --config)" "open: .claude/plans/01-a.md:1 T-1 first"
	expect_line "…and the second ($shape, no --config)" "open: .claude/plans/01-a.md:2 T-2 second"
	expect_not_out "…nothing from a symlink inside it ($shape, no --config)" "never counted"
	at "$WORK/sl-$shape" --config "$PROJECT_CFG" --project-root . --task T-2
	expect_exit "--task through a symlinked docs.tasks, $shape shape" 0
	expect_line "…finds the task ($shape)" "task: .claude/plans/01-a.md:2 open T-2 second"
	expect_whole "…the whole report unchanged ($shape, symlinked)" "task: .claude/plans/01-a.md:2 open T-2 second"
done

# ─── docs.tracker: the tasks live in an outside tracker ─────────────────────────────────────
TRK='"tracker": { "keyPattern": "[A-Z]+-[0-9]+", "read": "Read it.", "create": null }'
TRK_BAD='"tracker": { "keyPattern": "[A-Z]+-[0-9]+" }'
trk_n=0
for tasks in null '"docs/tasks/", "tasksSequenceFile": "sequence.md", "tasksIndexFile": "index.md"' '"uncommitted"'; do
	trk_n=$((trk_n + 1))
	mkdir -p "$WORK/trk-$trk_n/.claude"
	printf '{ "docs": { "tasks": %s, %s } }\n' "$tasks" "$TRK" >"$WORK/trk-$trk_n/$PROJECT_CFG"
	for args in "" "--task ABC-1" "--config $PROJECT_CFG"; do
		# shellcheck disable=SC2086 # the words of args are the arguments
		at "$WORK/trk-$trk_n" --project-root . $args
		expect_exit "a tracker, docs.tasks $trk_n, ${args:-no other argument}: exits 6" 6
		[ "$CT_OUT" = "tracker: [A-Z]+-[0-9]+" ]
		record "…printing the tracker: line alone ($trk_n, ${args:-none})" $? "stdout: $CT_OUT"
		expect_not_out "…no line about tasks not tracked ($trk_n, ${args:-none})" "track tasks"
	done
done
mkdir -p "$WORK/trk-null/.claude"
printf '{ "docs": { "tasks": null, "tracker": null } }\n' >"$WORK/trk-null/$PROJECT_CFG"
at "$WORK/trk-null" --project-root .
expect_exit "docs.tracker null and docs.tasks null: exits 4 as before" 4
expect_line "…tasks_configured: no" "tasks_configured: no"
mkdir -p "$WORK/cfg-empty/.claude"
: >"$WORK/cfg-empty/$PROJECT_CFG"
for args in "" "--section 01-a" "--open-list"; do
	# shellcheck disable=SC2086 # the words of args are the arguments
	at "$WORK/cfg-empty" --project-root . $args
	expect_exit "an empty config the lookup finds, ${args:-no other argument}: exits 2" 2
	expect_line "…reporting config_parses: no (${args:-no other argument})" "config_parses: no"
done
mkdir -p "$WORK/trk-bad/.claude" "$WORK/trk-bad/docs/tasks"
printf '{ "docs": { "tasks": "docs/tasks/", %s } }\n' "$TRK_BAD" >"$WORK/trk-bad/$PROJECT_CFG"
printf -- '- [ ] T-1 first\n' >"$WORK/trk-bad/docs/tasks/01-a.md"
# expect_invalid <label> — exit 6, stdout `tracker: invalid` alone, the reason on stderr.
expect_invalid() {
	expect_exit "$1: exits 6" 6
	[ "$CT_OUT" = "tracker: invalid" ]
	record "…printing tracker: invalid alone ($1)" $? "stdout: $CT_OUT"
	expect_out "…naming docs.tracker on stderr ($1)" "docs.tracker"
}
for args in "" "--section 01-a" "--task T-1" "--task T-1 --section 01-a" "--config $PROJECT_CFG" "--config $PROJECT_CFG --section 01-a"; do
	# shellcheck disable=SC2086 # the words of args are the arguments
	at "$WORK/trk-bad" --project-root . $args
	expect_invalid "an invalid docs.tracker beside a tasks folder, ${args:-no other argument}"
done
TRK_REPO="$WORK/trk-repo"
mkdir -p "$TRK_REPO/.claude"
git init -q "$TRK_REPO" 2>/dev/null
printf '{ "docs": { "tasks": "uncommitted", "tasksIndexFile": null, "tasksSequenceFile": null, %s } }\n' "$TRK_BAD" \
	>"$TRK_REPO/$PROJECT_CFG"
TRK_STORE=$(store_of "$TRK_REPO")
mkdir -p "$TRK_STORE"
printf '# A\n\n- [x] one\n- [ ] two\n' >"$TRK_STORE/01-a.md"
for args in "" "--section 01-a" "--config $PROJECT_CFG --section 01-a"; do
	# shellcheck disable=SC2086 # the words of args are the arguments
	at "$TRK_REPO" --project-root . $args
	expect_invalid "an invalid docs.tracker, uncommitted, ${args:-no other argument}"
done
# A keyPattern grep -E rejects is invalid to the counter as to the lookup.
TRK_RE='"tracker": { "keyPattern": "(ABC", "read": "Read it." }'
mkdir -p "$WORK/trk-re/.claude" "$WORK/trk-re/docs/tasks"
printf '{ "docs": { "tasks": "docs/tasks/", %s } }\n' "$TRK_RE" >"$WORK/trk-re/$PROJECT_CFG"
printf -- '- [ ] T-1 first\n' >"$WORK/trk-re/docs/tasks/01-a.md"
for args in "" "--section 01-a" "--task T-1" "--task T-1 --section 01-a" "--config $PROJECT_CFG" "--config $PROJECT_CFG --section 01-a"; do
	# shellcheck disable=SC2086 # the words of args are the arguments
	at "$WORK/trk-re" --project-root . $args
	expect_invalid "a keyPattern grep -E rejects, ${args:-no other argument}"
done
printf '{ "docs": { "tasks": "uncommitted", "tasksIndexFile": null, "tasksSequenceFile": null, %s } }\n' "$TRK_RE" \
	>"$TRK_REPO/$PROJECT_CFG"
for args in "" "--section 01-a"; do
	# shellcheck disable=SC2086 # the words of args are the arguments
	at "$TRK_REPO" --project-root . $args
	expect_invalid "a keyPattern grep -E rejects, uncommitted, ${args:-no other argument}"
done
# The pattern is tested in the file this run reads, whatever the lookup resolves or does.
printf '{ "docs": { "tasks": "docs/tasks/", %s } }\n' "$TRK" >"$WORK/trk-re-other.json"
at "$WORK/trk-re" --config "$WORK/trk-re-other.json" --project-root .
expect_exit "--config naming a valid tracker, the root's pattern rejected by grep -E: exits 6" 6
[ "$CT_OUT" = "tracker: [A-Z]+-[0-9]+" ]
record "…printing the named file's pattern" $? "stdout: $CT_OUT"
cp "$WORK/trk-re/$PROJECT_CFG" "$WORK/trk-re-copy.json"
ln -s "$PROJECT_CFG" "$WORK/trk-re/link.json"
for cfg in link.json "$WORK/trk-re-copy.json"; do
	at "$WORK/trk-re" --config "$cfg" --project-root .
	expect_invalid "a keyPattern grep -E rejects, --config $cfg"
done
( cd "$WORK/trk-re" && sh "$NOLK_SCRIPT" --config "$PROJECT_CFG" --project-root . ) \
	>"$WORK/.stdout" 2>"$WORK/.stderr"
CT_STATUS=$?
CT_OUT=$(cat "$WORK/.stdout")
CT_ERR=$(cat "$WORK/.stderr")
CT_ALL="$CT_OUT
$CT_ERR"
expect_invalid "a keyPattern grep -E rejects, --config beside a lookup that fails"
# The stderr reason is the pattern's, whatever docs.tasks holds.
for tasks in '""' null 5 '"docs/tasks/"'; do
	printf '{ "docs": { "tasks": %s, %s } }\n' "$tasks" "$TRK_RE" >"$WORK/trk-re/$PROJECT_CFG"
	at "$WORK/trk-re" --project-root .
	expect_invalid "a keyPattern grep -E rejects, docs.tasks $tasks"
	check_contains "/$PROJECT_CFG is invalid: keyPattern is not a pattern grep -E accepts" "$CT_ERR" \
		"…the stderr line names the pattern (docs.tasks $tasks)"
	expect_not_out "…and no plans reason (docs.tasks $tasks)" "plans"
done
printf '{ "docs": { "tasks": "docs/tasks/", %s } }\n' "$TRK_RE" >"$WORK/trk-re/$PROJECT_CFG"
# With --section a tracker project counts that one file exactly as the same project without a
# tracker does: the same exit code and the same stdout, a section that names no file included.
for tasks in null '"docs/tasks/"' '"docs/tasks/", "tasksSequenceFile": "sequence.md"' '"docs/tasks/", "tasksIndexFile": "index.md"'; do
	trk_n=$((trk_n + 1))
	for twin in with without; do
		mkdir -p "$WORK/trs-$trk_n-$twin/.claude" "$WORK/trs-$trk_n-$twin/docs/tasks"
		if [ "$twin" = with ]; then
			printf '{ "docs": { "tasks": %s, %s } }\n' "$tasks" "$TRK" >"$WORK/trs-$trk_n-$twin/$PROJECT_CFG"
		else
			printf '{ "docs": { "tasks": %s } }\n' "$tasks" >"$WORK/trs-$trk_n-$twin/$PROJECT_CFG"
		fi
		printf '# ABC-123\n\n- [x] one\n- [ ] two\n' >"$WORK/trs-$trk_n-$twin/docs/tasks/ABC-123.md"
		printf '# ABC-7\n\n- [ ] seven\n' >"$WORK/trs-$trk_n-$twin/docs/tasks/ABC-7.md"
		printf -- '- ABC-123.md\n' >"$WORK/trs-$trk_n-$twin/docs/tasks/sequence.md"
		printf '# Index\n\n## ABC-123\n\n- [ ] two\n' >"$WORK/trs-$trk_n-$twin/docs/tasks/index.md"
	done
	for name in ABC-123 ABC-999; do
		at "$WORK/trs-$trk_n-without" --project-root . --section "$name"
		trs_status=$CT_STATUS
		trs_out=$CT_OUT
		at "$WORK/trs-$trk_n-with" --project-root . --section "$name"
		expect_exit "a tracker, --section $name, docs.tasks $tasks: the exit code of no tracker ($trs_status)" "$trs_status"
		[ "$CT_OUT" = "$trs_out" ]
		record "…the report of no tracker ($name, $tasks)" $? "stdout: $CT_OUT
  without a tracker: $trs_out"
	done
done
at "$WORK/trs-5-with" --project-root . --section ABC-123
expect_exit "a tracker, --section of a ticket's plan file: counted" 0
expect_line "…that file" "file: docs/tasks/ABC-123.md"
expect_line "…its boxes" "total_counts: 1/2"
expect_not_out "…no tracker: line among the counts" "tracker:"
at "$WORK/trs-4-with" --project-root . --section ABC-123
expect_exit "a tracker and docs.tasks null, --section: exits 4 as with no tracker" 4
TRS_REPO="$WORK/trs-repo"
mkdir -p "$TRS_REPO/.claude"
git init -q "$TRS_REPO" 2>/dev/null
printf '{ "docs": { "tasks": "uncommitted", "tasksIndexFile": null, "tasksSequenceFile": null, %s } }\n' "$TRK" \
	>"$TRS_REPO/$PROJECT_CFG"
TRS_STORE=$(store_of "$TRS_REPO")
mkdir -p "$TRS_STORE"
printf '# ABC-123\n\n- [x] one\n- [ ] two\n' >"$TRS_STORE/ABC-123.md"
at "$TRS_REPO" --project-root .
expect_exit "a tracker, uncommitted, no --section: exits 6" 6
at "$TRS_REPO" --project-root . --section ABC-123
expect_exit "a tracker, uncommitted, --section: counted from the store" 0
expect_line "…the store's tasks folder (tracker)" "tasks_dir: $TRS_STORE"
expect_line "…that file's boxes (tracker)" "total_counts: 1/2"
at "$TRS_REPO" --project-root . --task ABC-123 --section ABC-123
expect_whole "a tracker, uncommitted, --task with --section: the task from the store's file" \
	"task: $TRS_STORE/ABC-123.md:3 done one"

# --task with --section searches the one file {tasks folder}<name>.md, whatever the shape, with a
# tracker or without: C-1 also starts a box in three other files, and C-4 sits under an index
# heading named ABC-9 with no file of that name.
for shape in files multi single; do
	case "$shape" in
		files) tk_files='' ;;
		multi) tk_files=', "tasksSequenceFile": "sequence.md", "tasksIndexFile": "index.md"' ;;
		single) tk_files=', "tasksIndexFile": "index.md"' ;;
	esac
	for twin in with without; do
		tks="$WORK/tks-$shape-$twin"
		mkdir -p "$tks/.claude" "$tks/docs/tasks"
		if [ "$twin" = with ]; then
			printf '{ "docs": { "tasks": "docs/tasks/"%s, %s } }\n' "$tk_files" "$TRK" >"$tks/$PROJECT_CFG"
		else
			printf '{ "docs": { "tasks": "docs/tasks/"%s } }\n' "$tk_files" >"$tks/$PROJECT_CFG"
		fi
		printf '# ABC-123\n\n- [ ] C-1 first\n- [x] C-2 second\n' >"$tks/docs/tasks/ABC-123.md"
		printf -- '- [ ] C-1 elsewhere\n- [ ] C-3 only here\n' >"$tks/docs/tasks/ABC-7.md"
		printf -- '- ABC-123.md\n' >"$tks/docs/tasks/sequence.md"
		printf '# Index\n\n## ABC-9\n\n- [ ] C-4 under the heading\n- [ ] C-1 mirror\n' >"$tks/docs/tasks/index.md"
		printf -- '- [ ] C-1 outside the tasks folder\n' >"$tks/docs/outside.md"
		at "$tks" --project-root . --task C-1 --section ABC-123
		expect_whole "--task C-1 --section ABC-123 ($shape, $twin a tracker): that file's box alone" \
			"task: docs/tasks/ABC-123.md:3 open C-1 first"
		at "$tks" --project-root . --task C-1 --section ABC-123.md
		expect_whole "…a name with .md names {name}.md, no file here ($shape, $twin)" "task_missing: C-1"
		at "$tks" --project-root . --task C-3 --section ABC-123
		expect_whole "…a task in another file is missing ($shape, $twin)" "task_missing: C-3"
		at "$tks" --project-root . --task C-4 --section ABC-9
		expect_whole "…no file ABC-9.md: the index heading is not searched ($shape, $twin)" "task_missing: C-4"
		at "$tks" --project-root . --task C-1 --section ../outside
		expect_whole "…a name with a slash names no file in the tasks folder ($shape, $twin)" "task_missing: C-1"
		at "$tks" --project-root . --task C-1 --section ABC-123 --open-list
		expect_exit "…and --open-list is still a usage error ($shape, $twin)" 1
	done
	at "$WORK/tks-$shape-with" --project-root . --task C-1
	expect_exit "--task without --section in a tracker project still exits 6 ($shape)" 6
done
tks="$WORK/tks-files-with"
cp "$tks/docs/tasks/ABC-123.md" "$tks/docs/tasks/ABC-5.md"
chmod 000 "$tks/docs/tasks/ABC-5.md" 2>/dev/null
if [ ! -r "$tks/docs/tasks/ABC-5.md" ]; then
	at "$tks" --project-root . --task C-1 --section ABC-5
	expect_whole "an unreadable section file is named as a --task run names one" "file_unreadable: docs/tasks/ABC-5.md
totals_complete: no (1 file(s) not searched — a task in them is in no line below)
task_missing: C-1"
fi
chmod 644 "$tks/docs/tasks/ABC-5.md" 2>/dev/null

# With --config the tracker fact is the named file's own, whatever config the lookup would find.
mkdir -p "$WORK/trc-root/.claude" "$WORK/trc-root/docs/tasks"
printf -- '- [ ] T-1 first\n' >"$WORK/trc-root/docs/tasks/01-a.md"
printf '{ "docs": { "tasks": "docs/tasks/" } }\n' >"$WORK/trc-root/$PROJECT_CFG"
printf '{ "docs": { "tasks": "docs/tasks/", %s } }\n' "$TRK" >"$WORK/trc-tracker.json"
at "$WORK/trc-root" --config "$WORK/trc-tracker.json" --project-root .
expect_exit "--config naming a file with a tracker, the root's config without one: exits 6" 6
expect_line "…the named file's pattern" "tracker: [A-Z]+-[0-9]+"
printf '{ "docs": { "tasks": "docs/tasks/", %s } }\n' "$TRK" >"$WORK/trc-root/$PROJECT_CFG"
printf '{ "docs": { "tasks": "docs/tasks/" } }\n' >"$WORK/trc-plain.json"
at "$WORK/trc-root" --config "$WORK/trc-plain.json" --project-root .
expect_exit "--config naming a file without a tracker, the root's config with one: counts" 0
expect_line "…the folder's file (named file without a tracker)" "total_counts: 0/1"
# tracker.jq decides, the same with and without --config: a field it calls invalid stops the run.
printf '{ "docs": { "tasks": "docs/tasks/", "tracker": null } }\n' >"$WORK/trc-0.json"
at "$WORK/trc-root" --config "$WORK/trc-0.json" --project-root .
expect_exit "--config, a docs.tracker of null: no tracker, counts" 0
expect_not_out "…no tracker: line (null)" "tracker:"
trc_n=0
for tracker in "$TRK_BAD" '"tracker": { "keyPattern": "K-[0-9]+", "read": 7 }' \
	'"tracker": { "keyPattern": "none", "read": "Read it." }' '"tracker": { "keyPattern": "" }' \
	'"tracker": { "keyPattern": "A-\u0001" }' '"tracker": { "keyPattern": 7 }' '"tracker": { "read": "Read it." }' \
	'"tracker": []' '"tracker": "A-1"'; do
	trc_n=$((trc_n + 1))
	mkdir -p "$WORK/trc-$trc_n/.claude" "$WORK/trc-$trc_n/docs/tasks"
	printf -- '- [ ] T-1 first\n' >"$WORK/trc-$trc_n/docs/tasks/01-a.md"
	printf '{ "docs": { "tasks": "docs/tasks/", %s } }\n' "$tracker" >"$WORK/trc-$trc_n/$PROJECT_CFG"
	for args in "" "--section 01-a" "--config $PROJECT_CFG" "--config $PROJECT_CFG --section 01-a"; do
		# shellcheck disable=SC2086 # the words of args are the arguments
		at "$WORK/trc-$trc_n" --project-root . $args
		expect_invalid "$tracker, ${args:-no other argument}"
	done
done
# A root whose path holds a line break makes the lookup fail; a --config run never asks it.
TRC_NL=$(printf '%s/trc-line\nbreak' "$WORK")
mkdir -p "$TRC_NL/.claude" "$TRC_NL/docs/tasks"
printf -- '- [ ] T-1 first\n' >"$TRC_NL/docs/tasks/01-a.md"
printf '{ "docs": { "tasks": "docs/tasks/" } }\n' >"$TRC_NL/$PROJECT_CFG"
at "$TRC_NL" --config "$PROJECT_CFG" --project-root .
expect_exit "--config in a root the lookup cannot report: counts" 0
expect_line "…the folder's file (line-break root)" "total_counts: 0/1"
printf '{ "docs": { "tasks": "docs/tasks/", %s } }\n' "$TRK" >"$TRC_NL/$PROJECT_CFG"
at "$TRC_NL" --config "$PROJECT_CFG" --project-root .
expect_exit "…and with a tracker there, exits 6" 6

# A no-tracker run starts only the commands below; the status band runs the counter on every
# refresh. Without --config the lookup names the config file alone, which starts no git, and the
# tracker fact is read by the jq run that checks the parse. PATH holds only logging stubs, so a
# command with no stub breaks the run, and the stubbed run's output must equal the plain run's.
PL_STUBS="$WORK/pathlog-bin"
PL_SH=$(command -v sh)
mkdir -p "$PL_STUBS"
for pl_cmd in awk basename cat cksum cmp cut dirname env expr find git grep head jq ls mkdir od \
	readlink realpath sed sh sort stat tail tr uname uniq wc xargs; do
	pl_real=$(command -v "$pl_cmd" 2>/dev/null) || continue
	case "$pl_real" in /*) ;; *) continue ;; esac
	printf '#!/bin/sh\necho %s >>"$PL_LOG"\nexec "%s" "$@"\n' "$pl_cmd" "$pl_real" >"$PL_STUBS/$pl_cmd"
	chmod +x "$PL_STUBS/$pl_cmd"
done
# pl_check <label> <dir> <allowed names> <jq runs or -> <args…>
pl_check() {
	pl_label=$1 pl_dir=$2 pl_allowed=$3 pl_jq=$4
	shift 4
	at "$pl_dir" "$@"
	: >"$WORK/.pl-log"
	( cd "$pl_dir" && PL_LOG="$WORK/.pl-log" PATH="$PL_STUBS" "$PL_SH" "$SCRIPT" "$@" ) \
		>"$WORK/.pl-stdout" 2>"$WORK/.pl-stderr"
	pl_status=$?
	[ "$pl_status" = "$CT_STATUS" ] && cmp -s "$WORK/.stdout" "$WORK/.pl-stdout" \
		&& cmp -s "$WORK/.stderr" "$WORK/.pl-stderr"
	record "$pl_label: the same exit and output under the logging stubs" $? \
		"exit $pl_status, not $CT_STATUS; stderr: $(cat "$WORK/.pl-stderr")"
	pl_extra=""
	for pl_name in $(LC_ALL=C sort -u "$WORK/.pl-log"); do
		case " $pl_allowed " in *" $pl_name "*) ;; *) pl_extra="$pl_extra $pl_name" ;; esac
	done
	[ -z "$pl_extra" ]
	record "…starts no command outside: $pl_allowed ($pl_label)" $? "it started:$pl_extra"
	[ "$pl_jq" = - ] && return
	pl_n=$(grep -c '^jq$' "$WORK/.pl-log")
	[ "$pl_n" -eq "$pl_jq" ]
	record "…starts jq $pl_jq times ($pl_label)" $? "it started jq $pl_n times"
}
mkdir -p "$WORK/pl-folder/.claude" "$WORK/pl-folder/docs/tasks" "$WORK/pl-repo/.claude"
printf -- '- [ ] T-1 first\n' >"$WORK/pl-folder/docs/tasks/01-a.md"
printf '{ "docs": { "tasks": "docs/tasks/" } }\n' >"$WORK/pl-folder/$PROJECT_CFG"
git init -q "$WORK/pl-repo" 2>/dev/null
printf '%s\n' "$UNC_CFG" >"$WORK/pl-repo/$PROJECT_CFG"
mkdir -p "$(store_of "$WORK/pl-repo")"
printf -- '- [ ] T-1 first\n' >"$(store_of "$WORK/pl-repo")/01-a.md"
PL_FOLDER="awk basename dirname find grep jq sed sort"
for args in "" "--config $PROJECT_CFG"; do
	pl_allowed=$PL_FOLDER
	[ -n "$args" ] || pl_allowed="$PL_FOLDER sh"
	# shellcheck disable=SC2086 # the words of args are the arguments
	pl_check "no tracker, a tasks folder, ${args:-no --config}" "$WORK/pl-folder" "$pl_allowed" 2 --project-root . $args
	# shellcheck disable=SC2086 # the words of args are the arguments
	pl_check "no tracker, uncommitted, ${args:-no --config}" "$WORK/pl-repo" "$PL_FOLDER sh git tr" - --project-root . $args
done

# A tracker run starts no full lookup, which starts git: the status band runs it on every refresh.
# Each cap is one command, the pattern's grep, above the run that does not test the pattern.
# pl_cap <label> <most> — after pl_check, how many commands the stubbed run started.
pl_cap() {
	pl_total=$(grep -c '' "$WORK/.pl-log")
	[ "$pl_total" -le "$2" ]
	record "…starts at most $2 commands ($1)" $? "it started $pl_total: $(LC_ALL=C sort "$WORK/.pl-log" | LC_ALL=C tr '\n' ' ')"
}
for pl_pattern in '[A-Z]+-[0-9]+' '(ABC'; do
	mkdir -p "$WORK/pl-trk/.claude" "$WORK/pl-trk/docs/tasks"
	printf -- '- [ ] T-1 first\n' >"$WORK/pl-trk/docs/tasks/01-a.md"
	printf '{ "docs": { "tasks": "docs/tasks/", "tracker": { "keyPattern": "%s", "read": "Read it." } } }\n' \
		"$pl_pattern" >"$WORK/pl-trk/$PROJECT_CFG"
	pl_check "tracker $pl_pattern, no --config" "$WORK/pl-trk" "awk basename dirname grep jq sh" 1 --project-root .
	pl_cap "tracker $pl_pattern, no --config" 7
	pl_check "tracker $pl_pattern, --config" "$WORK/pl-trk" "basename dirname grep jq" 1 --project-root . --config "$PROJECT_CFG"
	pl_cap "tracker $pl_pattern, --config" 4
done
printf '{ "docs": { "tasks": "docs/tasks/", %s } }\n' "$TRK" >"$WORK/pl-trk/$PROJECT_CFG"
pl_check "tracker, --section" "$WORK/pl-trk" "$PL_FOLDER sh" 2 --project-root . --section 01-a
pl_cap "tracker, --section" 18
for tp_file in "$SCRIPT" "$PLUGIN/skills/init/scripts/resolve-config.sh"; do
	grep -q 'tracker_pattern_refused "' "$tp_file" && ! grep -q 'grep -E -- "\$' "$tp_file"
	record "${tp_file##*/} tests a pattern through _tracker-pattern.sh alone" $?
done

# The lookup's own report lines are never its error line: a lookup that fails after printing them
# is named by its exit code.
lk_stub lk-report "printf 'scope: project\nconfig: x.json\nplans: none\ntracker: [A-Z]+-[0-9]+\n'; exit 1"
( cd "$WORK" && sh "$WORK/lk-report/skills/lead/scripts/count-tasks.sh" --project-root . ) \
	>"$WORK/.stdout" 2>"$WORK/.stderr"
CT_STATUS=$?
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT
$(cat "$WORK/.stderr")"
expect_exit "a lookup that fails after its report lines: exits 1" 1
expect_out "…naming the lookup's exit code" "count-tasks.sh: resolve-config.sh exited 1"
expect_not_out "…not its tracker: line" "tracker:"

lk_stub lk-comments "printf 'scope: project\nconfig: x.json\ncomments: invalid\n'; exit 1"
( cd "$WORK" && sh "$WORK/lk-comments/skills/lead/scripts/count-tasks.sh" --project-root . ) \
	>"$WORK/.stdout" 2>"$WORK/.stderr"
CT_STATUS=$?
CT_OUT=$(cat "$WORK/.stdout")
CT_ALL="$CT_OUT
$(cat "$WORK/.stderr")"
expect_exit "a lookup that fails after a comments: line: exits 1" 1
expect_out "…naming the lookup's exit code (comments:)" "count-tasks.sh: resolve-config.sh exited 1"
expect_not_out "…not its comments: line" "comments:"

run --help
expect_out "--help says --config defaults to the file the lookup finds" "the one the lookup finds"
expect_out "--help states the uncommitted rule" "exactly uncommitted"
expect_out "--help states the invalid-tracker exit" "\`tracker: invalid\` alone and exits 6"
ct_help_flat=$(printf '%s\n' "$CT_OUT" | tr '\n' ' ' | tr -s ' ')
check_contains "A run with --config starts no lookup unless docs.tasks is uncommitted." "$ct_help_flat" \
	"--help says a tracker pattern starts no lookup"
check_contains "When it says invalid, or names a pattern grep -E rejects," "$ct_help_flat" \
	"--help says a pattern grep -E rejects is an invalid docs.tracker"
check_contains " 1 usage error, a --project-root that is not a directory, a lookup that failed, or a tracker.jq" \
	"$ct_help_flat" "--help gives exit 1 for a missing tracker.jq"
check_contains "--project-root <dir> --task <id> [--section <name>]" "$ct_help_flat" \
	"--help's usage gives --task an optional --section"
check_contains "With --section <name> only the file {docs.tasks}<name>.md is searched" "$ct_help_flat" \
	"--help's task lookup names the one file --section searches"
check_contains "A --task run with --section looks the task up in that file" "$ct_help_flat" \
	"--help's tracker rule says a --task run with --section looks the task up"
! printf '%s' "$ct_help_flat" | grep -qF "takes neither --section"
record "--help no longer says --task takes no --section" $?
for text in .claude-core-workflow .claude/plans .local.; do
	! grep -qF -- "$text" "$SCRIPT"
	record "count-tasks.sh does not hold the text $text" $?
done

FIXTURES_AFTER=$(fixture_manifest)
printf '%s\n' "$FIXTURES_BEFORE" >"$WORK/fixtures-before.txt"
printf '%s\n' "$FIXTURES_AFTER" >"$WORK/fixtures-after.txt"
fixture_drift=$(diff "$WORK/fixtures-before.txt" "$WORK/fixtures-after.txt" | head -6)
[ -z "$fixture_drift" ]
record "the committed fixtures are byte-identical after the whole run" $? "$fixture_drift"

# A scratch file, a lock, a `.DS_Store` — anything hidden under the fixtures is either a script that
# wrote where it shouldn't or a mutation run that wasn't cleaned up. Both are things a later run
# would silently absorb, so they fail here rather than becoming the new expected state.
stray=$(find "$FIX" -name '.*' 2>/dev/null | head -5)
[ -z "$stray" ]
record "no hidden file has appeared under the count-tasks fixtures" $? "$stray"

report_and_exit
