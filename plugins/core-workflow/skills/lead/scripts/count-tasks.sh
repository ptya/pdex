#!/bin/sh
# count-tasks.sh — read-only checkbox counting and task location for a project's task ledger.
#
# The deterministic half of the ledger reading that `lead`'s task-ledger reference, `handoff` and the
# status band need: resolve which of the three task-file shapes this project uses, enumerate the
# sections, count `- [ ]` / `- [x]` per file and per heading, and name the first open item.
# It counts and locates; every judgment stays with the calling skill.
#
# ── IT NEVER WRITES, AND IT NEVER FLIPS A BOX ────────────────────────────────────────────
# Not a temp file, not a backup, not a ledger. The `- [ ]` → `- [x]` write is the calling skill's,
# gated on that skill's own definition of done (the task-ledger reference verifies first). A script
# that could tick would make "verified before ticking" a claim nobody enforces.
#
# ── SHAPE DISPATCH LIVES HERE, AND BRANCHES ON BOTH FILENAME FIELDS ──────────────────────
# `docs.tasksSequenceFile` and `docs.tasksIndexFile` are INDEPENDENTLY nullable, so there are three
# shapes, not two. Branching on the sequence field alone treats the third as the second and builds a
# path out of a `null` filename — the bug that shipped in three skills at once. A `null` filename is
# never interpolated here: each branch is entered only after both fields have been read.
#
# ── A MISSING LEDGER IS A REPORT LINE, NOT A FAILURE ─────────────────────────────────────
# A configured sequence or index file that isn't on disk is a state the prose already defines a
# fallback for, so it is reported (`sequence_missing:` / `index_missing:` / `fallback:`) and the run
# continues. Likewise a sequence-file section name with no matching file: `section_missing:` names
# it, so it can never be silently skipped or counted as `0/0`. A name that binds a file OTHER than
# the one it spells gets `section_bound:` naming both halves, and a file that cannot be read gets
# `file_unreadable:` plus a `totals_complete: no` note — the same doctrine, applied to the ways a
# ledger can be counted incompletely without anyone noticing. Exactly four states get their own
# exit code: the config is absent, it doesn't parse, `docs.tasks` isn't configured at all, and
# `docs.tasks` names a directory that isn't there or a plan store that cannot be found. A project
# whose tasks live in an outside tracker gets a fifth: there is no ledger to count, only one
# ticket's plan file, which `--section` names. An invalid `docs.tracker` shares it, `--section` or not.
#
# ── THE CONFIG AND THE PLAN STORE COME FROM resolve-config.sh ────────────────────────────
# Without --config the lookup names the config file, by `--config-only`: the status band runs this
# script on every refresh, and a full lookup starts git and jq. A `docs.tasks` of exactly
# `uncommitted` takes its directory from a full lookup's `plans:` line, so the store's location is
# known in one place. The tracker fact comes from the config file through init's tracker.jq, the
# one definition of a valid `docs.tracker`, in the jq run that checks the parse; a pattern it names
# is tested by init's _tracker-pattern.sh, the lookup's own test, which starts one grep.
#
# ── AN UNREADABLE LEDGER FILE IS THE SAME FINDING, NOT AN EMPTY ONE ──────────────────────
# A sequence file that exists but cannot be read used to have its read failure discarded, so the run
# saw zero section names, took the "names no .md section" fallback, enumerated the whole directory
# and reported COMPLETE totals for a ledger it never opened. Every ledger read is now guarded by
# `-r` first: an unreadable one is `file_unreadable:` with `totals_complete: no`, exactly as an
# unreadable section file is, and the `fallback:` line states that cause rather than the wrong one.
#
# ── A FILENAME THAT CANNOT SURVIVE THE RECORD STREAM IS REFUSED BY NAME ──────────────────
# The scanner's records are tab-separated and carry the path as a field, so a filename containing a
# tab silently desynced every record after it — a heading read as a path, counts read as text. Such
# a file is skipped and NAMED (`file_skipped:`, tabs escaped so the line stays one field) with the
# same `totals_complete: no` note. Refusing loudly beats counting the wrong thing quietly.
#
# ── COUNTING RULES ARE PINNED HERE BECAUSE THE PROSE LEFT THEM OPEN ──────────────────────
# A task line is one whose first non-whitespace is `- [ ]`, `- [x]` or `- [X]`. Lines inside a
# fenced code block never count, which is why fence state is tracked for both ``` and ~~~ (a
# `- [ ]` in a documentation example is not a task). `- [X]` counts as done AND is noted, never
# rewritten. Indented and nested boxes count exactly as top-level ones do, and `## Retrospective`
# gets no special case: a real checkbox under it is a real task.
#
# ── ORDER IS THE SEQUENCE FILE'S, ELSE BYTEWISE ──────────────────────────────────────────
# A sequence file states the project's frontier, so the multi-section shape enumerates in its order
# of first mention, which is already identical on every machine. The shapes with no sequence file
# sort filenames under LC_ALL=C: a locale-collated sort puts `10-x.md` and `2-x.md` in an order that
# depends on the machine, and "the lowest-ordered incomplete unit" is the whole point of `first_open:`.
#
# POSIX sh + jq + awk only. No bashisms, no GNU-only flags — runs on macOS BSD userland and on
# Linux. Invocable as `sh count-tasks.sh …` as well as directly, so it does not depend on the
# executable bit surviving a marketplace install.

PROG=$(basename "$0")
LOOKUP="$(dirname "$0")/../../init/scripts/resolve-config.sh"
TRACKER_JQ="${LOOKUP%/*}/tracker.jq"
TRACKER_PATTERN_SH="${LOOKUP%/*}/_tracker-pattern.sh"

# ── Exit codes ───────────────────────────────────────────────────────────────────────────
EX_OK=0        # counted — whatever the counts are
EX_USAGE=1     # bad invocation, a --project-root that isn't a directory, or a failed lookup
EX_PARSE=2     # the config exists but is not valid JSON (jq's error is quoted), or holds no value or several
EX_ABSENT=3    # --config does not exist, or the lookup found no config
EX_NOTASKS=4   # docs.tasks is null, absent, not a string, or an empty string — no task files to count
EX_TASKSDIR=5  # docs.tasks is set, but names a directory that isn't there or a store not found
EX_TRACKER=6   # the tasks live in an outside tracker and no --section names a ticket's plan file, or docs.tracker is invalid

usage() {
	cat <<EOF
Usage:
  $PROG [--config <path>] --project-root <dir> [--open-list] [--section <name>]
  $PROG [--config <path>] --project-root <dir> --task <id> [--section <name>]
  $PROG --help

Read-only checkbox counting and task location — the computed half of the ledger reading
\`lead\` and \`handoff\` each need. It writes NOTHING,
ever, and it NEVER flips a box: the \`- [ ]\` → \`- [x]\` write stays with the calling skill, gated
on that skill's own definition of done.

Arguments:
  --config <path>       The config file to read. Default: the one the lookup finds —
                        \`resolve-config.sh --config-only --project-root <dir>\`, from the init
                        skill's scripts. Absent and unparseable are both real states with their
                        own exit codes, not usage errors.
  --project-root <dir>  The project root every \`docs.*\` value is relative to. No cwd is ever
                        assumed; pass \`.\` to report paths exactly as configured. A relative
                        \`docs.tasks\` always joins under this root — including \`.\` and \`./\`,
                        which name the root itself rather than the caller's working directory.
  --open-list           Also emit one \`open:\` line per open item, in enumeration order.
  --section <name>      Count only the matching units. In the shapes whose unit is a file a unit
                        is a section file, matched when <name> equals its basename with or without
                        the \`.md\`; in the single-index shape a unit is a heading, matched when
                        <name> equals its text or is contained in it — case-sensitively, against
                        the text after the \`#\` marks.
  --task <id>           Look up one task's own box instead of counting. Prints only the lines
                        under "Task lookup" below. Takes --section, never --open-list.
  --help                This text.

The three shapes, resolved from BOTH filename fields — never from the sequence field alone:
  multi-section   docs.tasksSequenceFile set: that file names the active sections; the section
                  files under docs.tasks hold the boxes. The names are the \`.md\` filenames the
                  sequence file mentions, in order of first mention, its own and the index
                  file's excluded. Enumerated — and \`first_open:\` computed — in that order.
  single-index    sequence null, docs.tasksIndexFile set: {docs.tasks}{docs.tasksIndexFile} IS
                  the ledger, grouped by its headings.
  section-files   both null: no ledger file exists — enumerate the \`.md\` files directly in
                  docs.tasks (no recursion) in filename order.
A configured ledger file that isn't on disk falls back the way the prose does — sequence missing
to the index if one is set, else to section files; index missing to section files — reported on
\`sequence_missing:\`, \`index_missing:\` and \`fallback:\` lines rather than failing.

The config and the plan store:
  * Without --config the lookup runs for --project-root. When it finds no config the run exits
    $EX_ABSENT; any other failure of the lookup exits $EX_USAGE with its stderr line passed on.
  * A docs.tasks of exactly uncommitted keeps its plans in a store under the home folder: the
    tasks directory is the \`plans:\` line of \`resolve-config.sh --project-root <dir>\`, its
    trailing slash dropped, and it is what \`tasks_dir:\` prints and what a sequence-file
    mention's directory must be. With --config, that holds only when the lookup resolves that
    same file, compared as physical paths; otherwise the run exits $EX_TASKSDIR and counts nothing:
    leave --config out. A lookup that cannot read \`plans:\` exits $EX_TASKSDIR with its stderr line.
  * Every other value is a path: \`uncommitted/\`, \`Uncommitted\` and \`./uncommitted\` are
    directories under the root.
  * The config's docs.tracker is read by tracker.jq from the init skill's scripts, with or
    without --config. A run with --config starts no lookup unless docs.tasks is uncommitted.
  * When tracker.jq says none, there is no tracker. When it says invalid,
    or names a pattern grep -E rejects, as _tracker-pattern.sh from the init skill's scripts
    tests it, every run prints
    \`tracker: invalid\` alone and exits $EX_TRACKER, with or without --section: nothing is counted.
    The reason is on stderr.
  * Otherwise, when tracker.jq names a pattern, the tasks live in an outside tracker. A run
    without --section prints \`tracker: <pattern>\` alone and exits $EX_TRACKER. A run with --section counts that one
    unit, a ticket's plan file, as a project with no tracker does: the same report and the same
    exit codes. A --task run with --section looks the task up in that file, as "Task lookup"
    below says.

Counting rules:
  * A task line is one whose first non-whitespace is \`- [ ]\` (open), \`- [x]\` or \`- [X]\` (done).
  * Lines inside a fenced code block never count. Fence state is tracked for \`\`\` and ~~~,
    including fences carrying an info string; a line whose opening backticks have another
    backtick after them is inline code and opens no fence; a fence left unclosed runs to end
    of file.
  * \`- [X]\` counts as done and is reported on an \`uppercase_done:\` line. It is never rewritten.
  * Indented and nested boxes count exactly as top-level ones do.
  * \`## Retrospective\` gets no special case — a real checkbox under it is a real task.
  * A box under a \`Success criteria\` heading (any depth, any case), or under any heading nested
    inside it, is a criterion, not a task: the done-gate of its section. It is in no task count,
    never an \`open:\` item and never \`first_open:\`; \`criteria_counts:\`, \`criteria_open:\` and
    \`criteria_due:\` carry it. The next heading at the same depth or shallower ends the criteria.
    A criterion gates its unit: the file where the unit is a file; in the single-index shape the
    heading its Success criteria heading sits under, with every heading nested in that one, or
    the whole ledger when it sits under none.
  * Where the order is by filename it is bytewise (LC_ALL=C), so it does not depend on the
    machine's locale.
  * A trailing carriage return is stripped, so a CRLF file counts, reports its headings and
    matches \`--section\` exactly as an LF one does.
  * A section name is read out of the sequence file whole — an accented or space-bearing
    filename reaches \`file:\` and \`section_missing:\` with its bytes intact. A name that
    names no file, but whose tail after a space or a run of glue punctuation
    (\`Next:01-auth.md\`) does, binds that file and says so on a \`section_bound:\` line; a
    name that binds nothing at all is reported missing with its original text, never a
    truncation of it.
  * A mention carrying a directory is a section name only when that directory is docs.tasks
    itself, as configured (the store path for uncommitted), with or without a leading \`./\`. A
    \`.md\` under any other directory is a
    reference to a file this ledger does not hold: it is neither counted nor reported missing.
  * A leading markdown list marker (\`-\`, \`*\`, \`+\`, \`N.\`, \`N)\`) is structural syntax, not
    part of a section name — unless a file really is named that way. So the entry is matched
    against the files on disk EXACTLY as written FIRST; only when that binds nothing is the
    marker stripped and the match retried. \`- 01-auth.md\` binds \`01-auth.md\` silently, and a
    real \`1. setup.md\` binds itself. Whichever text bound is what \`section_bound:\` and
    \`section_missing:\` report.
  * A file in the enumeration that cannot be read is reported on \`file_unreadable:\` and is
    left out of every count — including total_counts, which then carries a
    \`totals_complete: no\` note. It is never reported as an empty unit. A configured
    sequence or index file that exists but cannot be read is the same finding, and the
    \`fallback:\` line then says so rather than blaming the file's contents.
  * A filename carrying a byte the tab-separated record stream cannot represent — a tab, or a
    newline, which arrives already split by the enumeration — is REFUSED rather than counted:
    \`file_skipped:\` names it with its tabs escaped as \\t, and \`totals_complete: no\`
    follows. A desynced record would have mis-parsed every file after it.

Report (one \`key: value\` per line on stdout, in this order — the order below is the contract,
and the suite asserts a maximal run emits its line kinds in exactly it):
  shape:            multi-section | single-index | section-files — the shape actually used
  configured_shape: only when a fallback changed it
  tasks_dir:        the resolved docs.tasks directory, or the store's for uncommitted
  order:            sequence | filename | heading — the order first_open is computed in, one
                    per shape, as the three shapes above define it
  unit:             file | heading — what a section is in this shape, and what --section matches
  sequence_file: / index_file:        the ledger this run read, when there is one
  sequence_missing: / index_missing:  a configured ledger file that isn't on disk
  fallback:         what it did instead
  section_filter:   the --section value, when given
  sections_named:   how many section names the sequence file yielded (multi-section only)
  section_bound:    <entry> -> <file> — a sequence entry that names no file itself but whose
                    tail names one. The file IS counted; this line is what makes that visible
  section_missing:  one line per sequence-named section with no file under docs.tasks, with
                    the entry's marker-stripped text. Never counted as 0/0, never skipped
  file_unreadable:  <file> — a file in the enumeration, or a configured ledger file, that
                    could not be read. It is NOT a unit, it carries no counts, and its boxes
                    are in NO number below
  file_skipped:     <file> (unrepresentable byte in filename) — a filename the record stream
                    cannot carry. Same standing as file_unreadable: named, never counted
  file: / file_counts:        one pair per counted file, \`done/total\`
  heading: / heading_counts:  one pair per heading inside the file above it. Boxes before the
                    first heading are reported under \`(no heading)\`
  criteria_counts:  \`met/total\` of a unit's criteria, only where it has some, directly after
                    that unit's counts line: its \`file_counts:\` where the unit is a file; in the
                    single-index shape its \`heading_counts:\`, or the ledger's \`file_counts:\`
                    for criteria under no heading (left out under a --section)
  uppercase_done:   <file>:<line> — a \`- [X]\` counted as done, a criterion's included
  open:             <file>:<line> <text> — every open item, with --open-list
  criteria_open:    <file>:<line> <text> — every unmet criterion, with --open-list
  units_counted:    how many units the report covers
  total_counts:     done/total across every counted unit
  totals_complete:  \`no (…)\`, and only then — at least one file could not be read or was
                    skipped, so the counts above cover less than the ledger does. It comes
                    directly after the totals because it is a statement ABOUT them. Absent
                    means complete
  frontier:         file <file> | heading <text> — the unit the next item sits in (the first
                    criteria_due:'s, else first_open:'s), named as its file: or heading: line
                    names it. In the single-index shape, a due criterion under no heading makes
                    it the ledger's file. Absent when there is no next item
  frontier_counts:  done/total — that unit's tasks, as its own counts line has them. Printed
                    here because a heading's text can repeat, so a heading: line found by name
                    may be another unit's
  frontier_criteria: met/total — that unit's criteria, only where it has some
  criteria_due:     <file>:<line> <text> — every unmet criterion of the first unit, in the
                    order above, whose tasks are all done and whose criteria are not, when that
                    unit comes before first_open's. It is the frontier then, ahead of
                    first_open: — with or without --open-list, and with first_open: (none) too
  first_open:       <file>:<line> — the first \`- [ ]\` in the lowest-ordered incomplete unit, or
                    \`(none)\`. WHICH unit is ready to work is the calling skill's judgment: this
                    is enumeration order, not readiness, and it never looks past the frontier
                    for you
  first_open_text:  that item's text, with the box marker stripped
  plan_doc:         <file> — the plan document of the next item (the first criteria_due:, else
                    first_open:), one line per document. Where the unit is a file, that file; in
                    the single-index shape, each .md directly in docs.tasks that the item's section
                    of the index names, and the index itself when it names none

Task lookup (--task <id>): every .md directly in docs.tasks is searched, whatever the shape
enumerates, except the sequence file. The id matches as a whole token (T-1 is not T-10), never
inside a fenced block or a Success criteria section. Best rank first, and only the best that
matches is printed: a heading that starts with the id (its first box), a box that starts with it,
a heading that mentions it (its first box), a box that mentions it. With --section <name> only
the file {docs.tasks}<name>.md is searched, whatever the shape, and an index heading of that name
is not. When that file is not there, or a <name> holds a \`/\`, no file is searched: the run
prints \`task_missing:\` as for a task no file holds.
  task:             <file>:<line> open|done <text> — the task's box. More than one means the id
                    is ambiguous at that rank
  task_mirror:      <file>:<line> open|done <text> — the same task's box in the index file, when
                    the shape is not single-index and a task: line is elsewhere. Ranked on its own
  task_unboxed:     <file>:<line> <heading> — no box matches, but this heading starts with the id:
                    the task is written up with no box under it
  task_missing:     <id> — no box and no such heading: the task is not tracked, unless
                    totals_complete: says a file went unsearched
  file_unreadable: / file_skipped:    as in a counting run
  totals_complete:  \`no (…)\`, before the task lines — a file could not be searched, so a
                    task_missing: is no answer

Exit codes:
  $EX_OK  counted. Whatever the counts, and whatever the report says — a missing ledger file, a
     missing section, a rebound name or a file that could not be read are findings the calling
     skill reports on the lines above, not failures of this script
  $EX_USAGE  usage error, a --project-root that is not a directory, a lookup that failed, or a
     tracker.jq in the init skill's scripts that is missing or cannot be read, or for a pattern its
     _tracker-pattern.sh. Nothing is counted
  $EX_PARSE  the config exists but is not valid JSON (jq's own error is quoted), or it holds no JSON
     value or several (\`jq: the config is not one JSON value, it holds <n>\`). Nothing is counted
  $EX_ABSENT  --config does not exist, or, without --config, the lookup found no config for the
     root. Nothing is counted
  $EX_NOTASKS  docs.tasks is null or absent — this project does not track tasks in files. That is a
     recorded answer, not a fault: say so and skip the step. It is also 4 when docs.tasks is not a
     string (a number, a boolean, an array) or is an empty string: nothing was counted
  $EX_TASKSDIR  docs.tasks is set but names a directory that is not there; or it is uncommitted and
     the store cannot be used: its folder is not there, the lookup cannot read \`plans:\`, or
     --config names a file other than the one the lookup resolves. Nothing is counted
  $EX_TRACKER  a run without --section, a --task run included, in a project whose tasks live in an
     outside tracker, as "The config and the plan store" above says. Stdout is \`tracker: <pattern>\`
     alone. With --section the run counts, or looks the task up, and exits as above. Also any run,
     --section included, when docs.tracker is invalid: stdout is \`tracker: invalid\` alone.
     Nothing is counted
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }

# ── Arguments ────────────────────────────────────────────────────────────────────────────
config=""
project_root=""
open_list=0
section=""
have_filter=0
task_id=""
have_task=0

need_value() {
	[ "$1" -ge 2 ] || { err "$2 needs a value"; usage >&2; exit $EX_USAGE; }
}

while [ $# -gt 0 ]; do
	case "$1" in
		--help|-h) usage; exit $EX_OK ;;
		--config) need_value $# "--config"; config="$2"; shift 2 ;;
		--project-root) need_value $# "--project-root"; project_root="$2"; shift 2 ;;
		--section) need_value $# "--section"; section="$2"; have_filter=1; shift 2 ;;
		--open-list) open_list=1; shift ;;
		--task) need_value $# "--task"; task_id="$2"; have_task=1; shift 2 ;;
		--) shift ;;
		*) err "unexpected argument: $1"; usage >&2; exit $EX_USAGE ;;
	esac
done

if [ -z "$project_root" ]; then
	if [ -z "$config" ]; then
		err "missing --config <path> and --project-root <dir>; --project-root is required, --config is not"
	else
		err "missing --project-root <dir>"
	fi
	usage >&2
	exit $EX_USAGE
fi
[ -d "$project_root" ] || { err "--project-root is not a directory: $project_root"; exit $EX_USAGE; }
if [ "$have_filter" -eq 1 ] && [ -z "$section" ]; then
	err "--section was given an empty name"
	exit $EX_USAGE
fi
if [ "$have_task" -eq 1 ]; then
	[ -n "$task_id" ] || { err "--task was given an empty id"; exit $EX_USAGE; }
	if [ "$open_list" -eq 1 ]; then
		err "--task is a lookup of its own; it takes no --open-list"
		exit $EX_USAGE
	fi
fi

command -v jq >/dev/null 2>&1 || { err "jq is required and was not found on PATH"; exit $EX_USAGE; }
command -v awk >/dev/null 2>&1 || { err "awk is required and was not found on PATH"; exit $EX_USAGE; }

# ── The lookup ───────────────────────────────────────────────────────────────────────────
# run_lookup <args…> — lk_out is the lookup's stdout and stderr together, since nothing here may
# write a file to hold them apart; lk_status is its exit code.
run_lookup() {
	lk_out=$(sh "$LOOKUP" "$@" 2>&1)
	lk_status=$?
}

lookup_value() {
	printf '%s\n' "$lk_out" | awk -v k="$1: " 'index($0, k) == 1 { print substr($0, length(k) + 1); exit }'
}

# The stderr line: the lookup's own, else the first line that is not a report line, since the shell
# can print its own message ahead of the lookup's.
lookup_err() {
	le_line=$(printf '%s\n' "$lk_out" | awk -v p="$(basename "$LOOKUP"): " '
		index($0, p) == 1 { print; found = 1; exit }
		!/^(scope|config|main|ignored|plans|tracker|comments|key|key_source): / && NF && other == "" { other = $0 }
		END { if (!found && other != "") print other }')
	printf '%s' "${le_line:-$(basename "$LOOKUP") exited $lk_status}"
}

# physical <file> — the file's directory through `pwd -P`, plus its name; empty when it cannot be entered.
physical() {
	case "$1" in
		*/*) ph_dir=${1%/*} ;;
		*) ph_dir=. ;;
	esac
	[ -n "$ph_dir" ] || ph_dir=/
	ph_dir=$(CDPATH= cd -- "$ph_dir" 2>/dev/null && pwd -P) || return 0
	printf '%s/%s' "${ph_dir%/}" "${1##*/}"
}

config_given=1
if [ -z "$config" ]; then
	config_given=0
	run_lookup --config-only --project-root "$project_root"
	[ "$lk_status" -eq 0 ] || { err "$(lookup_err)"; exit $EX_USAGE; }
	if [ "$(lookup_value scope)" = "none" ]; then
		err "nothing was counted — no config was found for $project_root"
		exit $EX_ABSENT
	fi
	config=$(lookup_value config)
	[ -n "$config" ] || { err "$(basename "$LOOKUP") printed no config: line"; exit $EX_USAGE; }
fi

# ── Parse ────────────────────────────────────────────────────────────────────────────────
if [ ! -f "$config" ]; then
	err "nothing was counted — the config does not exist: $config"
	exit $EX_ABSENT
fi

[ -r "$TRACKER_JQ" ] || { err "the tracker filter cannot be read: $TRACKER_JQ"; exit $EX_USAGE; }

# One jq run both checks the parse and reads the tracker fact: a file jq cannot parse fails it with
# jq's own error; any other file gets the filter's one line.
tracker=$(jq -r -s -f "$TRACKER_JQ" "$config" 2>&1)
if [ $? -ne 0 ]; then
	printf 'config_parses: no\n'
	printf 'jq: %s\n' "$tracker"
	err "nothing was counted past the parse failure — that is itself the finding"
	exit $EX_PARSE
fi
# jq parses a file of no value or of several without an error; tracker.jq names that fault first.
if [ "$tracker" = "invalid	the config is not one JSON value" ]; then
	printf 'config_parses: no\n'
	printf 'jq: the config is not one JSON value, it holds %s\n' "$(jq -s length "$config")"
	err "nothing was counted past the parse failure — that is itself the finding"
	exit $EX_PARSE
fi

# The pattern is printed as data: never passed to a shell, and tested by the lookup's own library.
case "$tracker" in
	none) tracker="" ;;
	set?*)
		tracker=${tracker#set?}
		[ -r "$TRACKER_PATTERN_SH" ] || { err "the tracker pattern test cannot be read: $TRACKER_PATTERN_SH"; exit $EX_USAGE; }
		. "$TRACKER_PATTERN_SH"
		if tracker_pattern_refused "$tracker"; then
			printf 'tracker: invalid\n'
			err "nothing was counted — docs.tracker in $config is invalid: $(tracker_pattern_reason)"
			exit $EX_TRACKER
		fi
		;;
	*)
		printf 'tracker: invalid\n'
		err "nothing was counted — docs.tracker in $config is invalid: ${tracker#invalid?}"
		exit $EX_TRACKER
		;;
esac
if [ -n "$tracker" ] && [ "$have_filter" -eq 0 ]; then
	printf 'tracker: %s\n' "$tracker"
	exit $EX_TRACKER
fi

# The three fields, as six lines: type then value for each. Walked as a pair because a field
# written `null` and a field never written are the same answer HERE (nothing to interpolate), while
# a non-string value is a config defect worth naming rather than coercing.
#
# Every line carries a one-character tag so that none of them can be empty: command substitution
# strips trailing newlines, so an unset last field would silently shorten the list and desync the
# read below — which is exactly the failure the line count is here to catch.
raw_fields=$(jq -r '
	(.docs // {}) as $d
	| ["tasks", "tasksSequenceFile", "tasksIndexFile"]
	| map(
	    . as $k
	    | (if ($d | type) == "object" then $d[$k] else null end) as $v
	    | (("t" + ($v | type)), ("v" + (if ($v | type) == "string" then $v else "" end)))
	  )
	| .[]
' "$config")

field_lines=$(printf '%s\n' "$raw_fields" | grep -c '')
if [ "$field_lines" -ne 6 ]; then
	err "a docs.* value spans more than one line — a path with an embedded newline cannot be used"
	exit $EX_USAGE
fi

i=0
tasks_type=""; tasks_val=""
seq_type="";   seq_val=""
idx_type="";   idx_val=""
while IFS= read -r line; do
	i=$((i + 1))
	line=${line#?}
	case $i in
		1) tasks_type=$line ;;
		2) tasks_val=$line ;;
		3) seq_type=$line ;;
		4) seq_val=$line ;;
		5) idx_type=$line ;;
		6) idx_val=$line ;;
	esac
done <<EOF
$raw_fields
EOF

# ── docs.tasks: the fourth state, and the one that is an answer rather than a fault ──────
case "$tasks_type" in
	string) ;;
	"null")
		printf 'tasks_configured: no\n'
		err "docs.tasks is null — this project does not track tasks in files"
		exit $EX_NOTASKS
		;;
	*)
		printf 'tasks_configured: no\n'
		err "docs.tasks is of type $tasks_type, not a string — nothing was counted"
		exit $EX_NOTASKS
		;;
esac
if [ -z "$tasks_val" ]; then
	printf 'tasks_configured: no\n'
	err "docs.tasks is an empty string — nothing was counted"
	exit $EX_NOTASKS
fi

# A filename field is a name, not a path: it is only ever joined under its directory below, and a
# non-string value is treated as unset rather than interpolated.
[ "$seq_type" = "string" ] && [ -n "$seq_val" ] || seq_val=""
[ "$idx_type" = "string" ] && [ -n "$idx_val" ] || idx_val=""

# An absolute value is taken as given; EVERY relative one joins under --project-root, including
# `.` and `./`, which name the project root itself. Returning those two verbatim resolved them
# against the caller's cwd instead, so a project whose tasks live at its root got counted wherever
# the skill happened to be standing.
resolve() {
	case "$1" in
		/*) printf '%s' "$1" ;;
		*)
			rel=$1
			case "$rel" in .|./) rel="" ;; esac
			case "$project_root" in
				.|./)
					[ -n "$rel" ] || rel="."
					printf '%s' "$rel"
					;;
				*/) printf '%s%s' "$project_root" "$rel" ;;
				*)
					if [ -n "$rel" ]; then
						printf '%s/%s' "$project_root" "$rel"
					else
						printf '%s' "$project_root"
					fi
					;;
			esac
			;;
	esac
}

# The directory a sequence-file mention must carry to bind: docs.tasks as configured, or the store.
tasks_rel=$tasks_val
if [ "$tasks_val" = "uncommitted" ]; then
	run_lookup --project-root "$project_root"
	[ "$lk_status" -eq 0 ] || [ "$lk_status" -eq 4 ] || { err "$(lookup_err)"; exit $EX_USAGE; }
	if [ "$config_given" -eq 1 ]; then
		lk_config=$(lookup_value config)
		if [ -z "$lk_config" ] || [ "$(physical "$lk_config")" != "$(physical "$config")" ]; then
			err "nothing was counted — the plan store is found only for the config the lookup resolves for $project_root; leave --config out"
			exit $EX_TASKSDIR
		fi
	fi
	tasks_dir=$(lookup_value plans)
	# An exit 4 with a plans: line is the lookup's own verdict on the tracker: or comments: line, not on
	# the store.
	[ "$lk_status" -eq 0 ] || [ -n "$tasks_dir" ] || { err "$(lookup_err)"; exit $EX_TASKSDIR; }
	tasks_dir=${tasks_dir%/}
	case "$tasks_dir" in
		/*) ;;
		*)
			err "nothing was counted — the lookup gave no plan store for $config"
			exit $EX_TASKSDIR
			;;
	esac
	tasks_rel=$tasks_dir
else
	tasks_dir=$(resolve "$tasks_val")
	tasks_dir=${tasks_dir%/}
fi

if [ ! -d "$tasks_dir" ]; then
	printf 'tasks_dir: %s\n' "$tasks_dir"
	err "docs.tasks names a directory that is not there: $tasks_dir"
	err "  nothing was counted — create it, or record docs.tasks as null via /core-workflow:update"
	exit $EX_TASKSDIR
fi

basename_of() { printf '%s' "${1##*/}"; }

# A path printed with its tabs escaped as `\t`, so a report line about an unrepresentable filename
# does not itself carry the byte that made it unrepresentable — and so the reader can see what is
# wrong with the name. Done in awk rather than with `sed 's/\t/\\t/'`, which no BSD/GNU pair spells
# the same way, and via a variable rather than a gsub replacement, where a lone backslash is
# undefined.
printable_path() {
	printf '%s' "$1" | awk -v bs='\\' '{
		pn = split($0, ppart, "\t")
		ps = ppart[1]
		for (pi = 2; pi <= pn; pi++) ps = ps bs "t" ppart[pi]
		printf "%s", ps
	}'
}

# ── Shape dispatch — on BOTH filename fields, and never on the sequence field alone ──────
configured_shape=""
shape=""
notes=""            # sequence_missing / index_missing / fallback lines, in the order found
seq_path=""
idx_path=""

note() { notes="$notes$1
"; }

# Seeded here rather than beside the scanner, because an unreadable LEDGER file is found during
# shape dispatch and belongs on the same `file_unreadable:` channel as an unreadable section file.
unreadable_files=""
unreadable_count=0

if [ -n "$seq_val" ]; then
	configured_shape="multi-section"
	seq_path="$tasks_dir/$(basename_of "$seq_val")"

	# TWO CAUSES, ONE LADDER. A configured sequence file the run cannot use is either absent or
	# present-and-unreadable; what happens NEXT is identical in both cases, so only the reason
	# differs. Two copies of the ladder drifted on exactly that — the wording of one cell said
	# "neither configured ledger file exists" while its twin named the read failure — and a
	# behavior change would have had to be made twice. `seq_gone_reason` empty means the sequence
	# file is usable and no fallback happens at all.
	seq_gone_reason=""
	if [ -f "$seq_path" ] && [ ! -r "$seq_path" ]; then
		# Present but unreadable is not "absent" and not "names no section" either. Discarding the
		# read failure made this look like an empty sequence file, so the run enumerated the whole
		# directory and called the totals complete.
		unreadable_files="$unreadable_files$seq_path
"
		unreadable_count=$((unreadable_count + 1))
		seq_gone_reason="the sequence file could not be read"
	elif [ -f "$seq_path" ]; then
		shape="multi-section"
	else
		note "sequence_missing: $seq_path"
		seq_gone_reason="the sequence file is absent"
	fi

	if [ -n "$seq_gone_reason" ]; then
		if [ -n "$idx_val" ]; then
			idx_path="$tasks_dir/$(basename_of "$idx_val")"
			if [ -f "$idx_path" ]; then
				shape="single-index"
				note "fallback: $seq_gone_reason — read the configured index file instead"
			else
				note "index_missing: $idx_path"
				shape="section-files"
				note "fallback: $seq_gone_reason and the configured index file is absent — enumerated docs.tasks in filename order"
			fi
		else
			shape="section-files"
			note "fallback: $seq_gone_reason and no index file is configured — enumerated docs.tasks in filename order"
		fi
	fi
elif [ -n "$idx_val" ]; then
	configured_shape="single-index"
	idx_path="$tasks_dir/$(basename_of "$idx_val")"
	if [ -f "$idx_path" ]; then
		shape="single-index"
	else
		note "index_missing: $idx_path"
		shape="section-files"
		note "fallback: the configured index file is absent — enumerated docs.tasks in filename order"
	fi
else
	configured_shape="section-files"
	shape="section-files"
fi

# ── The enumeration, per shape ───────────────────────────────────────────────────────────
files_list=""
sections_named=""
missing_sections=""
bound_sections=""
TAB=$(printf '\t')

# Every `.md` filename the sequence file mentions, in order of first mention, reduced to basenames.
# One `<name>\tab<original>` record per name, where <original> is empty when the two are the same —
# a machine channel, so the caller never re-parses the human-readable text back apart.
# The sequence file's format is a project's own — a list, a table, a set of links — so the one thing
# that is safe to read out of it is the filenames it names.
#
# BYTES MUST ROUND-TRIP. A character-class match (`[A-Za-z0-9._/-]+\.md`) silently truncated every
# name it could not spell: `01-fejlécek.md` came back as `cek.md`, which is both a phantom
# `section_missing:` line and a real section that is never counted. So a candidate is the widest run
# ending in `.md` bounded by markdown's own structural characters — never by the alphabet.
#
# NARROWING IS EXISTENCE-CHECKED AND NEVER SILENT. A candidate that swallowed prose (`Phase two
# overview.md`) or glued a name onto a word (`Next:01-auth.md`, `see→02-second.md`) is narrowed
# against the basenames actually present under docs.tasks, one suffix per byte the candidate could
# not be part of a filename at — so both the space form and the punctuation form are covered by one
# rule, and a name that IS present binds first and whole. Nothing is ever returned that no file
# answers to: the old "fall back to the last space-separated word" branch turned `Phase three
# summary.md` into a `section_missing: summary.md` for a section nobody wrote, hiding the one they
# did. A narrowed bind carries its original back for the `section_bound:` line.
#
# A DIRECTORY BINDS ONLY WHEN IT IS docs.tasks. A sequence file's prose names documents elsewhere
# (`docs/history.md`), and a `.md` under any other directory is a reference this ledger does not
# hold: neither counted nor reported. A bare basename is a section name as before.
sequence_names() {
	seq_present=$(find -H "$tasks_dir" -maxdepth 1 -type f -name '*.md' 2>/dev/null \
		| awk '{ sub(/.*\//, ""); print }')
	CT_PRESENT="$seq_present" CT_TASKS_REL="$tasks_rel" awk '
		function narrow(cand,   c, i, L, prev) {
			if (cand in present) return cand
			L = length(cand)
			for (i = 2; i <= L; i++) {
				prev = substr(cand, i - 1, 1)
				# A filename byte glues nothing: only a character a name cannot carry opens a
				# candidate tail. Multibyte lead/continuation bytes are not in SAFE either, which
				# is what makes an arrow work without naming it.
				if (index(SAFE, prev) > 0) continue
				c = substr(cand, i)
				if (c in present) return c
			}
			return cand
		}
		# The directory may carry prose ahead of it (`see docs/tasks/01-auth.md`), so a start is
		# any position no PATH byte precedes — `/` included, or a deeper directory merely ending
		# in docs.tasks would answer to it.
		function dir_is_tasks(d,   i, L, prev, s) {
			L = length(d)
			for (i = 1; i <= L; i++) {
				if (i > 1) {
					prev = substr(d, i - 1, 1)
					if (index(PATHSAFE, prev) > 0) continue
				}
				s = substr(d, i)
				if (s == DIR1 || s == DIR2) return 1
			}
			return 0
		}
		function emit(cand,   name, stripped) {
			sub(/^[ ]+/, "", cand)
			sub(/[ ]+$/, "", cand)
			# A path outside docs.tasks names a file this ledger does not hold, so its
			# basename is not a section name.
			if (match(cand, /^.*\//)) {
				if (!dir_is_tasks(substr(cand, 1, RLENGTH))) return
				cand = substr(cand, RLENGTH + 1)
			}
			if (cand == "" || cand == ".md") return
			# THE EXACT BIND IS TESTED FIRST, BEFORE ANYTHING IS STRIPPED. A file may be NAMED
			# `1. setup.md` or `- notes.md`: a list marker is only syntax when it is not part of
			# the name, and the files on disk are the only authority on which it is. Stripping
			# first made an exactly-named file unfindable — `1. setup.md` was tested as
			# `setup.md`, matched nothing, and was reported `section_missing:` while sitting
			# right there under docs.tasks.
			#
			# A LEADING LIST MARKER IS SYNTAX WHEN THE RAW TEXT BINDS NOTHING, which is the
			# ordinary case: `- 01-auth.md` and `1. 02-second.md` are the two commonest ways a
			# sequence file spells its list, and neither `-` nor `.` bounds a candidate (both are
			# filename bytes), so the marker used to travel into the bind test — the name never
			# matched a file whole, the narrowing pass rebound it to the same file one byte
			# later, and every ordinary list line produced a `section_bound:` line saying nothing
			# at all. So the marker is stripped on the RETRY, and the stripped text is what a
			# bound or missing line then reports. Checkbox and `*` markers were already handled:
			# `[`, `]` and `*` are structural characters the candidate scan stops at.
			if (!(cand in present)) {
				stripped = cand
				sub(/^([-*+]|[0-9]+[.)])[ ]+/, "", stripped)
				sub(/^[ ]+/, "", stripped)
				sub(/[ ]+$/, "", stripped)
				if (stripped != "" && stripped != ".md") cand = stripped
			}
			name = narrow(cand)
			if (name == "" || name == ".md") return
			if (seen[name]++) return
			printf "%s\t%s\n", name, (name == cand ? "" : cand)
		}
		BEGIN {
			DELIM = "`\"()[]<>|,;*{}#" sprintf("%c", 39)
			SAFE = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-"
			PATHSAFE = SAFE "/"
			# docs.tasks as configured, and the same path written `./`-prefixed.
			tdir = ENVIRON["CT_TASKS_REL"]
			sub(/^\.\//, "", tdir)
			sub(/\/+$/, "", tdir)
			if (tdir == ".") tdir = ""
			DIR1 = (tdir == "" ? "./" : tdir "/")
			DIR2 = (tdir == "" ? "./" : "./" tdir "/")
			pn = split(ENVIRON["CT_PRESENT"], pa, "\n")
			for (pi = 1; pi <= pn; pi++) if (pa[pi] != "") present[pa[pi]] = 1
		}
		{
			line = $0
			sub(/\r$/, "", line)
			gsub(/\t/, " ", line)
			L = length(line)
			start = 1
			i = 1
			while (i <= L) {
				c = substr(line, i, 1)
				if (index(DELIM, c) > 0) { start = i + 1; i++; continue }
				if (substr(line, i, 3) == ".md") {
					nxt = substr(line, i + 3, 1)
					if (nxt !~ /^[A-Za-z0-9]$/) {
						emit(substr(line, start, i + 2 - start + 1))
						i = i + 3
						start = i
						continue
					}
				}
				i++
			}
		}
	' <"$1" 2>/dev/null
}

case "$shape" in
	multi-section)
		seq_base=$(basename_of "$seq_val")
		idx_base=""
		[ -n "$idx_val" ] && idx_base=$(basename_of "$idx_val")
		named=$(sequence_names "$seq_path" | CT_SKIP1="$seq_base" CT_SKIP2="$idx_base" awk -F'\t' '
			BEGIN { skip1 = ENVIRON["CT_SKIP1"]; skip2 = ENVIRON["CT_SKIP2"] }
			$1 != skip1 && ($1 != skip2 || skip2 == "") { print }')
		sections_named=$(printf '%s' "$named" | awk 'NF { c++ } END { print c + 0 }')

		# Enumerated in the sequence file's order of first mention: that order is the project's
		# stated frontier, and it is already the same on every machine.
		ordered=$(printf '%s\n' "$named" | grep -v '^$')
		while IFS= read -r record_line; do
			[ -n "$record_line" ] || continue
			name=${record_line%%"$TAB"*}
			original=${record_line#*"$TAB"}
			[ "$original" = "$record_line" ] && original=""
			[ -n "$name" ] || continue
			if [ -f "$tasks_dir/$name" ]; then
				files_list="$files_list$tasks_dir/$name
"
				# The bind is existence-checked, so it is a reading rather than a guess — but a
				# reading the report has to carry, or the run counts a file the sequence never
				# named and says nothing about which one.
				[ -n "$original" ] && bound_sections="$bound_sections$original -> $name
"
			else
				missing_sections="$missing_sections${original:-$name}
"
			fi
		done <<EOF
$ordered
EOF

		if [ "$sections_named" -eq 0 ]; then
			note "fallback: the sequence file names no .md section — enumerated docs.tasks in filename order"
			files_list=""
			shape="section-files"
		fi
		;;
	single-index)
		files_list="$idx_path
"
		;;
esac

if [ "$shape" = "section-files" ]; then
	# Directly in docs.tasks, no recursion (a per-phase subdirectory layout is a different shape,
	# not a silent guess), and never the configured ledger files themselves.
	skip_seq=""
	skip_idx=""
	[ -n "$seq_val" ] && skip_seq=$(basename_of "$seq_val")
	[ -n "$idx_val" ] && skip_idx=$(basename_of "$idx_val")
	files_list=$(find -H "$tasks_dir" -maxdepth 1 -type f -name '*.md' 2>/dev/null \
		| LC_ALL=C sort \
		| CT_SKIP1="$skip_seq" CT_SKIP2="$skip_idx" awk '
			BEGIN { s1 = ENVIRON["CT_SKIP1"]; s2 = ENVIRON["CT_SKIP2"] }
			{
				bn = $0; sub(/.*\//, "", bn)
				if (s1 != "" && bn == s1) next
				if (s2 != "" && bn == s2) next
				print
			}')
	[ -n "$files_list" ] && files_list="$files_list
"
fi

case "$shape" in
	single-index)  order="heading";  unit="heading" ;;
	multi-section) order="sequence"; unit="file" ;;
	*)             order="filename"; unit="file" ;;
esac

# ── The header lines ─────────────────────────────────────────────────────────────────────
# A --task run is a lookup, not a count: it prints only its own lines, after the scanner below.
if [ "$have_task" -eq 0 ]; then
	printf 'shape: %s\n' "$shape"
	[ "$shape" != "$configured_shape" ] && printf 'configured_shape: %s\n' "$configured_shape"
	printf 'tasks_dir: %s\n' "$tasks_dir"
	printf 'order: %s\n' "$order"
	printf 'unit: %s\n' "$unit"
	[ -n "$seq_path" ] && [ "$shape" = "multi-section" ] && printf 'sequence_file: %s\n' "$seq_path"
	[ -n "$idx_path" ] && [ "$shape" = "single-index" ] && printf 'index_file: %s\n' "$idx_path"
	printf '%s' "$notes"
	[ "$have_filter" -eq 1 ] && printf 'section_filter: %s\n' "$section"
	[ -n "$sections_named" ] && printf 'sections_named: %s\n' "$sections_named"
	if [ -n "$bound_sections" ]; then
		printf '%s' "$bound_sections" | while IFS= read -r bound; do
			[ -n "$bound" ] && printf 'section_bound: %s\n' "$bound"
		done
	fi
	if [ -n "$missing_sections" ]; then
		printf '%s' "$missing_sections" | while IFS= read -r name; do
			[ -n "$name" ] && printf 'section_missing: %s\n' "$name"
		done
	fi
fi

# ── The scanner: one file at a time, emitting tab-separated records ──────────────────────
# Records (the emission pass below is the only consumer):
#   H <file> <heading> <done> <total> <hline>   a unit closed; <hline> is its heading's line, 0 for
#                                          the boxes before the first heading
#   O <file> <heading> <line> <text>       an open item, in encounter order
#   U <file> <heading> <line>              a `- [X]` counted as done
#   C <file> <line> <mark> <attach> <start> <end> <attach-text> <text>
#                                          a box under a Success criteria heading: a criterion, in
#                                          no task count and never an open task. <attach> is the
#                                          line of the heading the criteria heading sits under (-1
#                                          for none), and <start>..<end> the lines that heading
#                                          spans — the tasks the criterion gates. All C records come
#                                          at the end of the file's stream, in line order, because
#                                          <end> is only known once the span closes
#   F <file> <done> <total>                the file's own totals — emitted even for an empty file,
#                                          which is what makes a zero-task section visible at all
#   B <file> <hline> <heading> <line> <open|done> <text>
#                                          every task box, criteria excluded — only under CT_BOXES,
#                                          which --task sets and the counting run never does
#
# The file is fed on STDIN, never as an awk operand: an operand whose first segment contains `=`
# (`w=t/docs/tasks/01.md`) is a variable assignment to awk, so it reads stdin — which here is the
# heredoc holding the rest of the file list — and the run silently counts the wrong thing. FNR is
# still per-file because scan_one is invoked once per file.
scan_one() {
	CT_FILE="$1" awk '
		function flush(   ) {
			if (unit_open) printf "H\t%s\t%s\t%d\t%d\t%d\n", file, heading, hdone, htotal, hline
			unit_open = 0
		}
		# A heading at depth d ends the span of every criterion whose parent heading is at depth d or
		# deeper. A criterion with no parent spans the whole file and is closed at END.
		function close_spans(d,   i) {
			for (i = 1; i <= nc; i++) if (!(i in cb_end) && cb_pdepth[i] >= d) cb_end[i] = FNR
		}
		function clean(s) { gsub(/\t/, " ", s); sub(/[ \t]+$/, "", s); return s }
		BEGIN {
			file = ENVIRON["CT_FILE"]
			boxes = (ENVIRON["CT_BOXES"] != "")
			fence_char = ""; fence_len = 0
			heading = "(no heading)"; unit_open = 0; hline = 0
			hdone = 0; htotal = 0; fdone = 0; ftotal = 0
			crit_depth = 0; nc = 0
		}
		{
			# A CRLF file is a task file too. Without this the closing fence of every fenced block
			# reads as `\r` rather than empty, so the fence never closes and every checkbox after
			# it goes uncounted — and every heading and item text carries a trailing `\r` that no
			# --section value can match.
			sub(/\r$/, "", $0)
			t = $0
			sub(/^[ \t]+/, "", t)

			# Fence state, for ``` and ~~~ alike. An opening fence may carry an info string, with no
			# backtick in it after a backtick run; a closing one is the same character, at least as
			# long, and nothing else. Unclosed runs to EOF, which is the correct reading of a
			# truncated document.
			c = substr(t, 1, 1)
			if (c == "`" || c == "~") {
				n = 0
				while (substr(t, n + 1, 1) == c) n++
			} else {
				n = 0
			}
			if (fence_char == "") {
				if (n >= 3 && !(c == "`" && index(substr(t, n + 1), "`"))) { fence_char = c; fence_len = n; next }
			} else {
				if (c == fence_char && n >= fence_len) {
					rest = substr(t, n + 1)
					sub(/[ \t]+$/, "", rest)
					if (rest == "") { fence_char = ""; fence_len = 0; next }
				}
				next
			}

			# A heading closes the previous unit and opens a new one — including a `## Retrospective`,
			# which gets no special case anywhere here. Counted character by character rather than
			# with an `{1,6}` interval, which the BSD awk in older macOS userlands does not parse.
			if (t ~ /^#+[ \t]/) {
				hn = 0
				while (substr(t, hn + 1, 1) == "#") hn++
				if (hn <= 6) {
					flush()
					close_spans(hn)
					hline = FNR
					heading = t
					sub(/^#+[ \t]+/, "", heading)
					heading = clean(heading)
					if (heading == "") heading = "(untitled heading)"
					# A Success criteria heading, and every heading under it, holds the done-gate of the section:
					# its boxes are criteria, never the next thing to build.
					if (crit_depth && hn <= crit_depth) crit_depth = 0
					if (!crit_depth && tolower(heading) == "success criteria") {
						crit_depth = hn
						# The criteria gate the heading they sit under: the deepest one above at a shallower
						# depth. In the single-index shape that heading is the section they belong to.
						cp_line = -1; cp_depth = 0; cp_text = ""
						for (d = hn - 1; d >= 1; d--) {
							if (d in hs_line) { cp_line = hs_line[d]; cp_depth = d; cp_text = hs_text[d]; break }
						}
					}
					if (!crit_depth) {
						hs_line[hn] = FNR; hs_text[hn] = heading
						for (d = hn + 1; d <= 6; d++) { delete hs_line[d]; delete hs_text[d] }
					}
					unit_open = crit_depth ? 0 : 1
					hdone = 0; htotal = 0
					next
				}
			}

			# The task line. Indentation was stripped above, so a nested box counts like any other.
			if (t ~ /^- \[[ xX]\]/) {
				mark = substr(t, 4, 1)
				text = clean(substr(t, 6))
				sub(/^[ \t]+/, "", text)
				if (text == "") text = "(no text)"
				if (crit_depth) {
					nc++
					cb_line[nc] = FNR; cb_mark[nc] = (mark == " " ? "open" : "done"); cb_text[nc] = text
					cb_attach[nc] = cp_line; cb_start[nc] = (cp_line < 0 ? 0 : cp_line)
					cb_pdepth[nc] = cp_depth; cb_atext[nc] = cp_text
					if (mark == "X") printf "U\t%s\t%s\t%d\n", file, cp_text, FNR
					next
				}
				if (!unit_open) unit_open = 1
				if (boxes) printf "B\t%s\t%d\t%s\t%d\t%s\t%s\n", file, hline, heading, FNR, (mark == " " ? "open" : "done"), text
				htotal++; ftotal++
				if (mark == " ") {
					printf "O\t%s\t%s\t%d\t%s\n", file, heading, FNR, text
				} else {
					hdone++; fdone++
					if (mark == "X") printf "U\t%s\t%s\t%d\n", file, heading, FNR
				}
			}
		}
		END {
			flush()
			for (i = 1; i <= nc; i++) {
				if (!(i in cb_end)) cb_end[i] = FNR + 1
				printf "C\t%s\t%d\t%s\t%d\t%d\t%d\t%s\t%s\n", file, cb_line[i], cb_mark[i], \
					cb_attach[i], cb_start[i], cb_end[i], cb_atext[i], cb_text[i]
			}
			printf "F\t%s\t%d\t%d\n", file, fdone, ftotal
		}
	' <"$1"
}

# A file the scan cannot open emitted NOTHING — not even the `F` record that makes a zero-task
# section visible — so the emission pass saw an empty record, printed a `file:` unit with no path
# and no counts, and the file's real boxes left total_counts with nothing saying they had. Both
# halves are caught here: the read failure is named on its own line, and the file never reaches the
# record stream at all. The counts stay honest by being visibly partial rather than quietly short.
#
# A path carrying a TAB is refused before it reaches the stream at all. The records are
# tab-separated and the path is a field, so one such filename shifted every field after it: a
# heading read as a path, a count read as text, and a report that looks ordinary and is wrong. It
# gets the same standing as an unreadable file — named on its own line, in no count — because a
# silent desync is the failure this whole section exists to prevent. (A newline in a filename is
# unrepresentable one step earlier: `find`'s output is read line by line, so such a name arrives
# already split into fragments that name nothing, and each fragment is reported unreadable.)
# ── --task: the task's own box, by its ID ────────────────────────────────────────────────
# Searched in every .md directly in docs.tasks, whatever the shape enumerates — an ID in a section
# the sequence file does not name yet is still a tracked task — but never the sequence file, which
# names sections, not tasks. Ranked, best first, and only the best rank that matches is printed:
#   1 a heading that starts with the ID    2 a box whose text starts with it
#   3 a heading that mentions it           4 a box that mentions it
# A heading match is the first box under that heading. A box's text mentions other tasks' IDs
# ("so F002-019 can check"), so a heading that starts with the ID outranks every box.
# With --section only the file named <section>.md is searched, matched against the same listing so
# a name holding a `/` reaches no file outside docs.tasks; a missing file leaves the list empty.
if [ "$have_task" -eq 1 ]; then
	skip_seq=""
	only=""
	[ -n "$seq_val" ] && skip_seq=$(basename_of "$seq_val")
	[ "$have_filter" -eq 1 ] && { only="$section.md"; skip_seq=""; }
	lookup_list=$(find -H "$tasks_dir" -maxdepth 1 -type f -name '*.md' 2>/dev/null | LC_ALL=C sort \
		| CT_SKIP1="$skip_seq" CT_ONLY="$only" awk 'BEGIN { s1 = ENVIRON["CT_SKIP1"]; o = ENVIRON["CT_ONLY"] }
			{ bn = $0; sub(/.*\//, "", bn); if ((s1 == "" || bn != s1) && (o == "" || bn == o)) print }')
	lookup_records=""
	unsearched=0
	while IFS= read -r f; do
		[ -n "$f" ] || continue
		case "$f" in
			*"$TAB"*)
				printf 'file_skipped: %s (unrepresentable byte in filename)\n' "$(printable_path "$f")"
				unsearched=$((unsearched + 1))
				continue ;;
		esac
		if [ ! -r "$f" ] || ! chunk=$(CT_BOXES=1 scan_one "$f" 2>/dev/null); then
			printf 'file_unreadable: %s\n' "$f"
			unsearched=$((unsearched + 1))
			continue
		fi
		lookup_records="$lookup_records$chunk
"
	done <<EOF
$lookup_list
EOF
	[ "$unsearched" -gt 0 ] \
		&& printf 'totals_complete: no (%d file(s) not searched — a task in them is in no line below)\n' "$unsearched"
	index_file=""
	[ -n "$idx_val" ] && [ "$shape" != "single-index" ] && index_file="$tasks_dir/$(basename_of "$idx_val")"
	printf '%s' "$lookup_records" | CT_ID="$task_id" CT_INDEX="$index_file" awk -F'\t' '
		function at(s, p,   b, a) {
			b = (p == 1 ? "" : substr(s, p - 1, 1)); a = substr(s, p + length(id), 1)
			return b !~ /[A-Za-z0-9_-]/ && a !~ /[A-Za-z0-9_-]/
		}
		function mentions(s,   off, p) {
			off = 0
			while ((p = index(substr(s, off + 1), id)) > 0) { p += off; if (at(s, p)) return 1; off = p }
			return 0
		}
		function starts(s) { sub(/^[*`[( \t]+/, "", s); return index(s, id) == 1 && at(s, 1) }
		# Ranks 5-8 are the same four in the index file: a mirror is ranked on its own, so a heading
		# match in the section file never hides the index box that mirrors it.
		function add(r, f, l, m, t) {
			if (f == idx) r += 4
			n[r]++; mf[r, n[r]] = f; ml[r, n[r]] = l; mm[r, n[r]] = m; mt[r, n[r]] = t
		}
		function show(kind, r,   i) { for (i = 1; i <= n[r]; i++) printf "%s: %s:%s %s %s\n", kind, mf[r, i], ml[r, i], mm[r, i], mt[r, i] }
		BEGIN { id = ENVIRON["CT_ID"]; idx = ENVIRON["CT_INDEX"] }
		$1 == "H" && $6 > 0 && !(($2) in unboxed) && starts($3) { unboxed[$2] = 1; nu++; uf[nu] = $2; ul[nu] = $6; ut[nu] = $3 }
		$1 == "B" {
			key = $2 SUBSEP $3
			first = !(key in seen); seen[key] = 1
			if (first && $3 > 0 && starts($4)) add(1, $2, $5, $6, $7)
			else if (starts($7)) add(2, $2, $5, $6, $7)
			else if (first && $3 > 0 && mentions($4)) add(3, $2, $5, $6, $7)
			else if (mentions($7)) add(4, $2, $5, $6, $7)
		}
		END {
			for (r = 1; r <= 4 && !n[r]; r++) ;
			for (x = 5; x <= 8 && !n[x]; x++) ;
			if (r <= 4) { show("task", r); if (x <= 8) show("task_mirror", x) }
			else if (x <= 8) show("task", x)
			else if (nu) for (i = 1; i <= nu; i++) printf "task_unboxed: %s:%s %s\n", uf[i], ul[i], ut[i]
			else printf "task_missing: %s\n", id
		}'
	exit $EX_OK
fi

records=""
skipped_files=""
skipped_count=0
while IFS= read -r f; do
	[ -n "$f" ] || continue
	case "$f" in
		*"$TAB"*)
			skipped_files="$skipped_files$(printable_path "$f")
"
			skipped_count=$((skipped_count + 1))
			continue
			;;
	esac
	if [ ! -r "$f" ] || ! chunk=$(scan_one "$f" 2>/dev/null); then
		unreadable_files="$unreadable_files$f
"
		unreadable_count=$((unreadable_count + 1))
		continue
	fi
	records="$records$chunk
"
done <<EOF
$files_list
EOF

if [ -n "$unreadable_files" ]; then
	printf '%s' "$unreadable_files" | while IFS= read -r u; do
		[ -n "$u" ] && printf 'file_unreadable: %s\n' "$u"
	done
fi
if [ -n "$skipped_files" ]; then
	printf '%s' "$skipped_files" | while IFS= read -r s; do
		[ -n "$s" ] && printf 'file_skipped: %s (unrepresentable byte in filename)\n' "$s"
	done
fi

# Built here and printed by the emission pass, directly after the totals it qualifies — a consumer
# reading top-down must not meet `total_counts:` and `first_open:` before being told the counts
# cover less than the ledger.
incomplete_note=""
if [ "$unreadable_count" -gt 0 ] || [ "$skipped_count" -gt 0 ]; then
	incomplete_note="no ("
	[ "$unreadable_count" -gt 0 ] \
		&& incomplete_note="$incomplete_note$unreadable_count file(s) could not be read"
	if [ "$skipped_count" -gt 0 ]; then
		[ "$unreadable_count" -gt 0 ] && incomplete_note="$incomplete_note, "
		incomplete_note="$incomplete_note$skipped_count file(s) skipped for an unrepresentable filename"
	fi
	incomplete_note="$incomplete_note — their boxes are in no count above)"
fi

# ── The emission pass ────────────────────────────────────────────────────────────────────
report=$(printf '%s' "$records" | CT_FILTER="$section" CT_INCOMPLETE="$incomplete_note" awk -F'\t' \
	-v have_filter="$have_filter" -v unit="$unit" -v openlist="$open_list" '
	function keep_file(path,   bn, noext) {
		bn = path; sub(/.*\//, "", bn)
		noext = bn; sub(/\.md$/, "", noext)
		return (bn == filter || noext == filter)
	}
	function keep_heading(h) { return (h == filter || index(h, filter) > 0) }
	function keep(i) {
		if (!have_filter) return 1
		if (unit == "file") return keep_file(rf[i])
		return keep_heading(rh[i])
	}
	# A criterion belongs to its file where the unit is a file, and to the heading its Success criteria
	# heading sits under in the single-index shape — so it is kept exactly when that unit is.
	function keep_crit(i) {
		if (!have_filter) return 1
		if (unit == "file") return keep_file(rf[i])
		return ra[i] >= 0 && keep_heading(rh[i])
	}
	# `met/total` of the criteria gating a unit, "" where it has none. <attach> "" takes the whole file.
	function criteria_of(path, attach,   i, met, total) {
		met = 0; total = 0
		for (i = 1; i <= n; i++) {
			if (rt[i] != "C" || rf[i] != path) continue
			if (attach != "" && ra[i] != attach) continue
			total++; if (rm[i] == "done") met++
		}
		return total ? met "/" total : ""
	}
	function print_criteria(path, attach,   c) {
		c = criteria_of(path, attach)
		if (c != "") printf "criteria_counts: %s\n", c
	}
	BEGIN { filter = ENVIRON["CT_FILTER"]; incomplete = ENVIRON["CT_INCOMPLETE"] }
	{
		n++
		rt[n] = $1; rf[n] = $2
		if ($1 == "H")      { rh[n] = $3; rd[n] = $4; rc[n] = $5; rhl[n] = $6 }
		else if ($1 == "O") { rh[n] = $3; rl[n] = $4; rx[n] = $5 }
		else if ($1 == "U") { rh[n] = $3; rl[n] = $4 }
		else if ($1 == "F") { rd[n] = $3; rc[n] = $4 }
		else if ($1 == "C") { rl[n] = $3; rm[n] = $4; ra[n] = $5; rs[n] = $6; re[n] = $7; rh[n] = $8; rx[n] = $9 }
		if (!(rf[n] in fseen)) { fseen[rf[n]] = 1; forder[++fn] = rf[n]; fidx[rf[n]] = fn }
	}
	END {
		units = 0; tdone = 0; ttotal = 0
		first_file = ""; first_line = ""; first_text = ""

		for (k = 1; k <= fn; k++) {
			path = forder[k]
			if (have_filter && unit == "file" && !keep_file(path)) continue

			# Reported before its headings, so a consumer reading top-down always has the file in
			# hand. Counts come from the kept units, which is what makes --section arithmetic honest.
			fdone = 0; ftotal = 0; any = 0
			for (i = 1; i <= n; i++) {
				if (rt[i] != "H" || rf[i] != path) continue
				if (!keep(i)) continue
				fdone += rd[i]; ftotal += rc[i]; any = 1
			}
			if (!any) {
				for (i = 1; i <= n; i++) {
					if (rt[i] == "F" && rf[i] == path) { fdone = rd[i]; ftotal = rc[i] }
				}
				if (have_filter && unit == "heading") { fdone = 0; ftotal = 0 }
			}
			printf "file: %s\n", path
			printf "file_counts: %d/%d\n", fdone, ftotal
			fcounts[path] = fdone "/" ftotal
			# Each criteria_counts: line directly follows the counts line of the unit it gates: the file
			# where the unit is a file; in the single-index shape the heading, or the ledger itself for
			# criteria under no heading — which a heading --section leaves out with the rest of the file.
			if (unit == "file") print_criteria(path, "")
			else if (!have_filter) print_criteria(path, -1)

			for (i = 1; i <= n; i++) {
				if (rt[i] != "H" || rf[i] != path) continue
				if (!keep(i)) continue
				printf "heading: %s\n", rh[i]
				printf "heading_counts: %d/%d\n", rd[i], rc[i]
				if (unit == "heading") { units++; print_criteria(path, rhl[i]) }
			}
			if (unit == "file") units++
			tdone += fdone; ttotal += ftotal
		}

		for (i = 1; i <= n; i++) {
			if (rt[i] != "U" || !keep(i)) continue
			printf "uppercase_done: %s:%s\n", rf[i], rl[i]
		}

		for (i = 1; i <= n; i++) {
			if (rt[i] != "O" || !keep(i)) continue
			if (openlist) printf "open: %s:%s %s\n", rf[i], rl[i], rx[i]
			if (first_file == "") { first_file = rf[i]; first_line = rl[i]; first_text = rx[i] }
			}
		if (openlist) {
			for (i = 1; i <= n; i++) {
				if (rt[i] != "C" || rm[i] != "open" || !keep_crit(i)) continue
				printf "criteria_open: %s:%s %s\n", rf[i], rl[i], rx[i]
			}
		}

		# The frontier can be a unit whose tasks are all done and whose criteria are not: first_open:
		# skips it, and a last section in that state leaves first_open: at (none). So the unmet
		# criteria of the first such unit that comes before first_open: are named here. A unit spans
		# the parent of its criteria heading (in the single-index shape) or its whole file, and it is due
		# when no open task at all lies in that span — filtered or not, since the tasks of a phase
		# usually sit under child headings a --section on the phase does not match.
		due_key = ""
		for (i = 1; i <= n; i++) {
			if (rt[i] != "C" || rm[i] != "open" || !keep_crit(i)) continue
			k = fidx[rf[i]]
			if (unit == "file") { s = 0; e = -1 } else { s = rs[i] + 0; e = re[i] + 0 }
			open_in_span = 0
			for (j = 1; j <= n; j++) {
				if (rt[j] != "O" || rf[j] != rf[i]) continue
				if (e < 0 || (rl[j] + 0 >= s && rl[j] + 0 < e)) { open_in_span = 1; break }
			}
			if (open_in_span) continue
			if (first_file != "") {
				fk = fidx[first_file]
				if (!(k < fk || (k == fk && s < first_line + 0))) continue
			}
			# The span that closes first is the frontier: an earlier section before a later one, and
			# a phase before the whole-ledger criteria that enclose it.
			if (due_key == "" || k < due_k || (k == due_k && (e < due_e || (e == due_e && s > due_s)))) {
				due_key = rf[i] SUBSEP s; due_k = k; due_e = e; due_s = s; due_f = rf[i]
			}
		}

		printf "units_counted: %d\n", units
		printf "total_counts: %d/%d\n", tdone, ttotal
		# Said immediately after the totals, because it is a statement ABOUT them: there is no
		# exit code for this (a ledger with one locked file is still counted, and a sixth code
		# would make every caller re-branch on a state the report already carries), so the note
		# is what stops a consumer reading the ledger as complete — and reading first_open: as
		# the whole frontier.
		if (incomplete != "") printf "totals_complete: %s\n", incomplete
		# The unit the next item sits in. Its counts are printed with it, since a heading name can
		# repeat and a reader matching it back to a heading: line could take the wrong one.
		fr_file = ""; fr_h = 0
		if (due_key != "") {
			fr_file = due_f
			# A due criterion under no heading gates the whole ledger (due_s 0), which is its file.
			if (unit == "heading" && due_s > 0) {
				for (i = 1; i <= n; i++) if (rt[i] == "H" && rf[i] == fr_file && rhl[i] == due_s) fr_h = i
			}
		} else if (first_file != "") {
			fr_file = first_file
			if (unit == "heading") {
				for (i = 1; i <= n; i++) {
					if (rt[i] != "H" || rf[i] != fr_file || rhl[i] > first_line + 0) continue
					if (!fr_h || rhl[i] > rhl[fr_h]) fr_h = i
				}
			}
		}
		if (fr_h) {
			printf "frontier: heading %s\n", rh[fr_h]
			printf "frontier_counts: %d/%d\n", rd[fr_h], rc[fr_h]
			fr_crit = criteria_of(fr_file, rhl[fr_h])
		} else if (fr_file != "") {
			printf "frontier: file %s\n", fr_file
			printf "frontier_counts: %s\n", fcounts[fr_file]
			fr_crit = criteria_of(fr_file, unit == "file" ? "" : -1)
		}
		if (fr_file != "" && fr_crit != "") printf "frontier_criteria: %s\n", fr_crit
		if (due_key != "") {
			for (i = 1; i <= n; i++) {
				if (rt[i] != "C" || rm[i] != "open" || !keep_crit(i)) continue
				if (rf[i] SUBSEP (unit == "file" ? 0 : rs[i] + 0) != due_key) continue
				printf "criteria_due: %s:%s %s\n", rf[i], rl[i], rx[i]
				if (next_file == "") { next_file = rf[i]; next_line = rl[i] }
			}
		}
		if (first_file == "") {
			print "first_open: (none)"
		} else {
			printf "first_open: %s:%s\n", first_file, first_line
			printf "first_open_text: %s\n", first_text
			if (next_file == "") { next_file = first_file; next_line = first_line }
		}
		# The next item as fields, for plan_doc below and never printed: a path or a criterion text
		# can hold a colon, digits and a space, so a report line cannot be split back into the two.
		printf "\t%s\t%s\n", next_file, next_line
	}
')
next_item=${report##*"
"}
report=${report%"
"*}
printf '%s\n' "$report"

# ── plan_doc: the plan document(s) of the next item ──────────────────────────────────────
# The next item is the first criteria_due:, else first_open:. Where the unit is a file, that file
# is the plan. In the single-index shape the index only lists the boxes: the plan is every .md
# directly in docs.tasks that the item's section of the index names, and the index itself when it
# names none.
next_item=${next_item#"$TAB"}
item_file=${next_item%"$TAB"*}
item_line=${next_item##*"$TAB"}
if [ -n "$item_file" ]; then
	if [ "$shape" = "single-index" ]; then
		named=$(CT_LINE="$item_line" awk '
			BEGIN { at = ENVIRON["CT_LINE"] + 0 }
			{ sub(/\r$/, "") }
			/^#+[ \t]/ {
				d = 0; while (substr($0, d + 1, 1) == "#") d++
				if (NR <= at) { start = NR; depth = d; buf = "" }
				else if (start && d <= depth) exit
			}
			start { buf = buf " " $0 }
			END {
				while (match(buf, /[A-Za-z0-9._-]+\.md/)) {
					print substr(buf, RSTART, RLENGTH); buf = substr(buf, RSTART + RLENGTH)
				}
			}' <"$item_file" | awk '!seen[$0]++')
		idx_base=$(basename_of "$item_file")
		seq_base=""
		[ -n "$seq_val" ] && seq_base=$(basename_of "$seq_val")
		found=""
		for name in $named; do
			[ "$name" = "$idx_base" ] || [ "$name" = "$seq_base" ] && continue
			[ -f "$tasks_dir/$name" ] || continue
			printf 'plan_doc: %s\n' "$tasks_dir/$name"
			found=1
		done
		[ -n "$found" ] || printf 'plan_doc: %s\n' "$item_file"
	else
		printf 'plan_doc: %s\n' "$item_file"
	fi
fi

exit $EX_OK
