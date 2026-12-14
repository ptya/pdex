#!/bin/sh
# workflow-block.sh — renders the ## Workflow section of a project's text file as a block between two
# marker lines, reports the file's state, and writes the block. `--help` is the contract.
#
# The template is <plugin root>/skills/init/references/workflow-block.md, in this form: the lines of
# the ## Workflow section, from its heading; then the "Picking up the next task" subsection after
# $SUB_LINE, its bullets after $BUL_LINE; then the tracker part after $TRK_LINE, its plans line after
# $PLN_LINE, its ready bullet after $RDY_LINE. No marker line is rendered; --help says which part is. A placeholder is replaced where it
# stands, so a value never re-wraps a line, and a value is never searched for placeholders again.
#
# POSIX sh. Invocable as `sh workflow-block.sh …`, so it does not depend on the executable bit.

PROG=${0##*/}
case "$0" in
	*/*) HERE=${0%/*} ;;
	*) HERE=. ;;
esac

SUB_LINE='<!-- subsection: rendered only when docs.tasks is a non-empty string -->'
BUL_LINE='<!-- bullets: also rendered after the plans line -->'
TRK_LINE='<!-- tracker: rendered in place of the subsection when docs.tracker is set -->'
PLN_LINE='<!-- plans: rendered with the tracker part only when docs.tasks is a non-empty string -->'
RDY_LINE='<!-- ready: rendered after the bullets that follow the plans line -->'
BEGIN_PREFIX='<!-- pdex workflow begin v'
BEGIN_TAIL=': managed, overwritten by init and update; put your own text below the end marker -->'
END_LINE='<!-- pdex workflow end -->'
HEADING='## Workflow'
FALLBACK_TEXT='.claude/CLAUDE.md'

# ── Exit codes ───────────────────────────────────────────────────────────────────────────
EX_OK=0
EX_USAGE=2
EX_NOCONFIG=3
EX_RENDER=4
EX_BROKEN=5
EX_TARGET=6

usage() {
	cat <<EOF
Usage:
  $PROG render --project-root <dir> [--plugin-root <dir>]
  $PROG check  --project-root <dir> [--plugin-root <dir>]
  $PROG apply  --project-root <dir> [--plugin-root <dir>]
  $PROG --help

Renders the ## Workflow section of a project's text file as a managed block and keeps it there.

  --project-root <dir>   The project. Resolved to an absolute physical path.
  --plugin-root <dir>    The plugin whose block is rendered; default: the plugin this script sits in.

The block:
  $BEGIN_PREFIX<version>$BEGIN_TAIL
  <the template, substituted; it starts with the line $HEADING>
  $END_LINE
<version> is "version" in <plugin root>/.claude-plugin/plugin.json. The template is
<plugin root>/skills/init/references/workflow-block.md, these lines in this order, each marker line
held exactly once and never rendered:
  the section's lines
  $SUB_LINE
  the subsection's lines up to its bullets
  $BUL_LINE
  the bullets
  $TRK_LINE
  the tracker part's lines
  $PLN_LINE
  the plans line
  $RDY_LINE
  the ready bullet
The tracker fact is resolve-config.sh --project-root <dir>'s tracker: line: "tracker: none" is no
tracker, a pattern is a tracker. The subsection is rendered, after one blank line, only when the config's
docs.tasks is a non-empty string and there is no tracker; the bullets are its end. With a tracker,
the tracker part is rendered after one blank line in place of the subsection, and, only when
docs.tasks is a non-empty string, a blank line, the plans line, a blank line, the bullets and the
ready bullet after it. Substituted values:
  {config}   resolve-config.sh --path config --scope <scope>
  {list}     the config's stacks, in order, joined with ", "; none when empty or absent
  {skills}   each folder under <plugin root>/skills/ except init and personal-setup, then each file
             under <plugin root>/commands/ without .md; each in backticks, joined with ", ", each
             group in LC_ALL=C sorted order
  \`{tasksIndexFile or the section files under docs.tasks}\`, backticks included:
             \`<docs.tasks><docs.tasksIndexFile>\`             when docs.tasksIndexFile is set
             \`<docs.tasks>\`                                  otherwise
  {section|phase} and {order}:
             docs.tasksSequenceFile set   section  in the order \`<docs.tasks><docs.tasksSequenceFile>\` lists them
             only docs.tasksIndexFile set phase    in the order they appear in that file
             neither set                  section  in filename order
  \`{docs.tasks}{KEY}.md\`, backticks included: \`<docs.tasks>{KEY}.md\`; {KEY} is rendered as it stands
A docs field is set when it is a non-empty string; null, absent and "" are unset.
A docs.tasks of exactly uncommitted is a plan store outside the repository; no path is rendered:
  the ledger    \`<docs.tasksIndexFile>\` in this repository's plan store   when docs.tasksIndexFile is set
                This repository's plan store                              otherwise
  {order}       in the order \`<docs.tasksSequenceFile>\` in the plan store lists them
                                                       when docs.tasksSequenceFile is set
                the other two shapes as above
  the plan file \`{KEY}.md\` in this repository's plan store

The scope and the config come from resolve-config.sh --project-root <dir>, beside this script.

The target file. Personal scope: the path resolve-config.sh --path text --scope personal prints.
Project scope: the path --path text --scope project prints, unless that file holds neither a begin
marker nor a heading line and $FALLBACK_TEXT exists and holds one of the two: then
$FALLBACK_TEXT.

A marker is a whole line, a trailing CR ignored: a begin marker starts with "$BEGIN_PREFIX" and
ends with "-->"; the end marker is "$END_LINE". The span is the lines from the begin marker to the
end marker. A heading line is "$HEADING" followed by nothing but blanks, tabs and CRs.

A fence. A fence opens with a line whose first characters, after at most three spaces, are three or
more backticks with no backtick after them on the line, or three or more tildes, and closes with a
line of the same character, at least as many of them, and nothing else but blanks; an unclosed
fence runs to the end of the file. A line from an opening to its closing fence line, both
included, is never a marker, a heading line, or a line that starts with "## ": not for the target,
the state, duplicate: lines or a section's end.
One exception: the end marker closes a fence opened after a begin marker and is the span's end.

Line endings. When the file exists and every line break outside the span (the whole file when it
holds no single span or no line break outside it) is CR LF, the block's lines end in CR LF: in the
comparison of check and in what apply writes, the line breaks apply adds included. Else they end
in LF.

render   Prints the block. Reads no target and writes nothing.

check    Writes nothing. Prints "file: <target, relative to the project root>" and one state line:
  state: absent      no file, or no marker, no heading line and no fence open at the end of the file;
                     with no file, one line on stderr says "the text file does not exist" and names
                     the target
  state: current     one begin marker, then one end marker; every line of the span after the begin
                     marker equals the block's line byte for byte, whatever version and text the
                     begin marker holds
  state: stale       the same pair; a line after the begin marker differs. Also prints "stamp:
                     v<old>", <old> being the begin marker's text after "v", up to the first ":" or
                     blank
  So the version in a begin marker is the version that last changed the block's text: a new version
  that renders the same text leaves the marker as it is.
  state: unmarked    no marker, one or more heading lines
  state: broken      any other arrangement of markers, or no marker and no heading line with a fence
                     open at the end of the file, where an appended block would be fenced. Also
                     prints "broken: line <n>": the second begin marker, the second end marker, an
                     end marker before any begin marker, or else the marker that has no partner; with
                     no marker, the open fence's first line
  With current or stale, each heading line outside the span adds "duplicate: line <n>"; such a
  heading starts a section of the project's own and is left alone.

apply    Prints the file: line, then by state:
  absent     creates the file with the block, or appends a blank line (unless one already ends the
             file) and the block. "result: created" or "result: appended"
  current    writes nothing, the begin marker included; bytes and modification time are kept.
             "result: unchanged"
  stale      replaces the span with the block, its begin marker naming the installed version.
             "result: updated from v<old>"
  unmarked   replaces every section by one block at the place of the first. A section runs from a
             heading line to the line before the next line that starts with "## ", or the end of the
             file; the blank lines that end the first section stay after the block. Prints one line
             for each sentence of the removed sections the block does not hold, in file order, each
             once: "retired: <sentence>" when it matches a line of workflow-retired.txt, else
             "dropped: <sentence>"; then "result: converted"
  workflow-retired.txt, beside this script, holds the wording of earlier templates: one sentence per
  line, normalised like a sentence below, {*} matching one or more characters, the rest compared
  byte for byte; a line starting with "#" and a blank line are skipped. A {*} right after a backtick
  and right before one matches only names in backticks joined with a comma (a blank before or after
  it allowed, "and" after it allowed) or with " and ", a name being one or more characters that are
  neither a backtick nor a blank: \`{*}\` is a list of names in backticks. Only apply reads it.
  broken     writes nothing; one stderr line; exit $EX_BROKEN
  The duplicate: lines of check come before the result line. Every line of the file outside the
  replaced span or sections is kept byte for byte. A write goes to a temp file beside the target,
  then a rename; the file's mode is kept. Every refusal is decided before the first write; a missing
  folder of the target is created only then.

A sentence. The text is cut into units: a heading (a line starting with "#" and a blank) is one
unit; a list item (a line starting with "-", "*", "+" or digits and "." or ")", then a blank) starts
one; any other non-blank line joins the open unit; a blank line closes it. A unit's lines are joined
with one space, runs of blanks and tabs squeezed to one space, and the ends trimmed. A unit that is a
heading or a list item is one sentence. Any other unit is split after ".", "?" or "!" (and a ")" or
"]" right after it) when a blank and then an upper-case letter, a backtick, "(" or "*" follow; the
blank is dropped. The block holds a sentence when the sentence is a byte substring of one of the
block's units, normalised the same way. A fence is no unit and closes the open one: each of its
lines that is not blank prints "dropped: <line>" as it stands, its CR removed, never matched against
the block or workflow-retired.txt, and each time it occurs.

Config values are data: read with jq and passed through the environment, never spliced into a
program. A value that holds a line break or another control character is a refusal.

Limits:
  - A target that is a symbolic link is read, but never written: apply refuses when a write is due.
  - A worktree's text file is not looked up in the main checkout.

Exit | Meaning
  $EX_OK    done; the lines are the result
  $EX_USAGE    usage: no subcommand, an unknown subcommand or option, an extra argument, an option given
       twice or without its value, --project-root missing or not a directory, --plugin-root not a
       directory, or either root holds a line break
  $EX_NOCONFIG    no config: resolve-config.sh reports scope none
  $EX_RENDER    the block cannot be rendered: resolve-config.sh fails, or exits 0 with no tracker:
       line; its tracker: line is invalid, or it exits 4 with no tracker: line (its exit 4 with a
       tracker: line is no failure): one stderr line names docs.tracker and passes on the lookup's
       line on the tracker; with no tracker: line, the faults below are reported too; jq is missing;
       the config cannot be
       read, is not a JSON object, or has stacks that are not an array of strings, docs that is not an
       object, or a docs.tasks, docs.tasksIndexFile or docs.tasksSequenceFile that is neither a
       string nor null; plugin.json has no x.y.z version; the template is missing or does not hold
       its four marker lines once each, in order; a value holds a
       line break or another control character;
       apply only: workflow-retired.txt cannot be read
  $EX_BROKEN    broken markers, or a fence open at the end of a file with no marker (apply only; check
       reports them and exits $EX_OK)
  $EX_TARGET    the target cannot be read (check, apply), or a write is due and it cannot be written: not
       a regular file, a symbolic link, not writable, its folder not writable or, when missing, not
       creatable, or the write failed; folders this run created are removed again
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }
NL='
'

# ── Arguments ────────────────────────────────────────────────────────────────────────────
subcommand=""
root_arg=""
root_given=0
plugin_arg=""
plugin_given=0

while [ $# -gt 0 ]; do
	case "$1" in
		--help|-h) usage; exit $EX_OK ;;
		--project-root|--plugin-root)
			[ $# -ge 2 ] || { err "$1 needs a value"; exit $EX_USAGE; }
			if [ "$1" = "--project-root" ]; then
				[ "$root_given" -eq 0 ] || { err "--project-root given twice"; exit $EX_USAGE; }
				root_arg=$2; root_given=1
			else
				[ "$plugin_given" -eq 0 ] || { err "--plugin-root given twice"; exit $EX_USAGE; }
				plugin_arg=$2; plugin_given=1
			fi
			shift 2 ;;
		-*) err "unknown option: $1"; exit $EX_USAGE ;;
		*)
			[ -z "$subcommand" ] || { err "unexpected argument: $1"; exit $EX_USAGE; }
			subcommand=$1; shift ;;
	esac
done

case "$subcommand" in
	render|check|apply) ;;
	"") err "no subcommand; use render, check or apply"; exit $EX_USAGE ;;
	*) err "unknown subcommand: $subcommand"; exit $EX_USAGE ;;
esac
[ "$root_given" -eq 1 ] || { err "--project-root is required"; exit $EX_USAGE; }

# enter_dir <option> <value> — prints the physical path of a directory, or exits 2.
enter_dir() {
	case "$2" in
		*"$NL"*) err "$1 holds a line break"; exit $EX_USAGE ;;
	esac
	[ -d "$2" ] || { err "$1 is not a directory: $2"; exit $EX_USAGE; }
	case "$2" in
		/*) ed_enter=$2 ;;
		*) ed_enter=./$2 ;;
	esac
	ed_out=$(cd -P -- "$ed_enter" && pwd) || { err "cannot enter $1: $2"; exit $EX_USAGE; }
	case "$ed_out" in
		*"$NL"*) err "$1 holds a line break"; exit $EX_USAGE ;;
	esac
	printf '%s\n' "$ed_out"
}
root=$(enter_dir --project-root "$root_arg") || exit $EX_USAGE
if [ "$plugin_given" -eq 1 ]; then
	plugin=$(enter_dir --plugin-root "$plugin_arg") || exit $EX_USAGE
else
	plugin=$(enter_dir "the plugin root" "$HERE/../../..") || exit $EX_USAGE
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/workflow-block.XXXXXX") || { err "cannot create a temp directory"; exit $EX_TARGET; }
tmp_target=""
made=""
# made: the folders this run created, deepest first, one per line; removed again unless the write ends.
cleanup() {
	rm -r -f "$work"
	[ -z "$tmp_target" ] || rm -f "$tmp_target"
	printf '%s' "$made" | while IFS= read -r m; do rmdir "$m" 2>/dev/null; done
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

# has_ctl <value> — true when the value holds a byte below 0x20 or 0x7f.
has_ctl() {
	case "$1" in
		*"$NL"*) return 0 ;;
	esac
	[ "$(printf '%s' "$1" | LC_ALL=C awk '/[\001-\037\177]/ { print "y"; exit }')" = "y" ]
}

# ── The config ───────────────────────────────────────────────────────────────────────────
RESOLVE="$HERE/resolve-config.sh"
# Exit 4 is a plans: line not read, or a tracker: or comments: line invalid or not read. plans: and
# comments: are not used here: the config is read below.
lookup=$(sh "$RESOLVE" --project-root "$root" 2>"$work/lookup.err")
lookup_rc=$?
case "$lookup_rc" in
	0|4) ;;
	*) err "resolve-config.sh failed: $(sed -n '1p' "$work/lookup.err")"; exit $EX_RENDER ;;
esac
scope=$(printf '%s\n' "$lookup" | sed -n 's/^scope: //p')
config=$(printf '%s\n' "$lookup" | sed -n 's/^config: //p')
tracker=$(printf '%s\n' "$lookup" | sed -n 's/^tracker: //p')
case "$scope" in
	none) err "no config in $root: nothing to render from"; exit $EX_NOCONFIG ;;
	project|personal) ;;
	*) err "resolve-config.sh reported no scope"; exit $EX_RENDER ;;
esac
# The lookup's stderr line on the tracker, its program name dropped: a docs.tasks line may come first.
trk_reason=$(LC_ALL=C awk 'index($0, "tracker:") { sub(/^resolve-config\.sh: /, ""); print; exit }' "$work/lookup.err")
trk_unread=0
case "$tracker" in
	invalid)
		err "cannot render: docs.tracker is invalid: ${trk_reason:-resolve-config.sh gave no reason}"
		exit $EX_RENDER ;;
	"")
		[ "$lookup_rc" -eq 4 ] || { err "resolve-config.sh printed no tracker: line"; exit $EX_RENDER; }
		# The config's own faults below are reported too, a jq parse error among them.
		err "cannot render: docs.tracker not read: ${trk_reason:-resolve-config.sh gave no reason}"
		trk_unread=1 ;;
esac
config_rel=$(sh "$RESOLVE" --project-root "$root" --path config --scope "$scope") \
	|| { err "resolve-config.sh --path config failed"; exit $EX_RENDER; }
text_rel=$(sh "$RESOLVE" --project-root "$root" --path text --scope "$scope") \
	|| { err "resolve-config.sh --path text failed"; exit $EX_RENDER; }
has_ctl "$config_rel" && { err "the config path holds a control character"; exit $EX_RENDER; }
has_ctl "$text_rel" && { err "the text file path holds a control character"; exit $EX_RENDER; }

command -v jq >/dev/null 2>&1 || { err "jq is not on PATH"; exit $EX_RENDER; }
[ -f "$config" ] && [ -r "$config" ] || { err "cannot read the config: $config"; exit $EX_RENDER; }
# Four lines: the stacks joined, docs.tasks, docs.tasksIndexFile, docs.tasksSequenceFile; "" when unset.
values=$(jq -r '
	def ctl: explode | any(. < 32 or . == 127);
	if type != "object" then error("the config is not a JSON object") else . end
	| (.stacks // []) as $s
	| if ($s | type) != "array" or any($s[]; type != "string") then error("stacks is not an array of strings") else . end
	| (.docs // {}) as $d
	| if ($d | type) != "object" then error("docs is not an object") else . end
	| [ "tasks", "tasksIndexFile", "tasksSequenceFile" ]
	| map(. as $k | $d[$k] | if . == null then "" elif type == "string" then . else error("docs.\($k) is not a string") end)
	| if any($s[]; ctl) or any(.[]; ctl) then error("a value holds a line break or another control character") else . end
	| ($s | join(", ")), .[]
' "$config" 2>"$work/jq.err")
jq_rc=$?
jq_err=$(sed -n '1p' "$work/jq.err")
[ "$jq_rc" -eq 0 ] || { err "cannot render from the config: ${jq_err:-jq failed}"; exit $EX_RENDER; }
[ "$trk_unread" -eq 0 ] || exit $EX_RENDER
list=$(printf '%s\n' "$values" | sed -n '1p')
tasks=$(printf '%s\n' "$values" | sed -n '2p')
index_file=$(printf '%s\n' "$values" | sed -n '3p')
seq_file=$(printf '%s\n' "$values" | sed -n '4p')
[ -n "$list" ] || list=none

# ── The plugin's values ──────────────────────────────────────────────────────────────────
plugin_json="$plugin/.claude-plugin/plugin.json"
version=$(jq -r '.version // empty' "$plugin_json" 2>/dev/null)
LC_ALL=C awk -v v="$version" 'BEGIN { exit !(v ~ /^[0-9]+\.[0-9]+\.[0-9]+$/) }' \
	|| { err "no x.y.z version in $plugin_json"; exit $EX_RENDER; }

# names <folder> <suffix> — prints each entry's name, suffix removed, one per line, LC_ALL=C sorted;
# folders only for an empty suffix. Fails on a name with a control character.
names() {
	n_out=""
	for n_path in "$1"/*; do
		[ -e "$n_path" ] || continue
		n_name=${n_path##*/}
		if [ -z "$2" ]; then
			[ -d "$n_path" ] || continue
		else
			[ -f "$n_path" ] || continue
			case "$n_name" in
				*"$2") n_name=${n_name%"$2"} ;;
				*) continue ;;
			esac
		fi
		has_ctl "$n_name" && return 1
		n_out=$n_out$n_name$NL
	done
	printf '%s' "$n_out" | LC_ALL=C sort
}
skill_names=$(names "$plugin/skills" "") || { err "a skill folder name holds a control character"; exit $EX_RENDER; }
command_names=$(names "$plugin/commands" ".md") || { err "a command file name holds a control character"; exit $EX_RENDER; }
skills=$(
	{
		printf '%s\n' "$skill_names" | LC_ALL=C awk '$0 != "" && $0 != "init" && $0 != "personal-setup"'
		printf '%s\n' "$command_names" | LC_ALL=C awk '$0 != ""'
	} | LC_ALL=C awk '{ out = out (out == "" ? "" : ", ") "`" $0 "`" } END { print out }'
)

# A docs.tasks of exactly uncommitted names a plan store outside the repository: no path is written.
if [ "$tasks" = "uncommitted" ]; then
	if [ -n "$index_file" ]; then
		ledger="\`$index_file\` in this repository's plan store"
	else
		ledger="This repository's plan store"
	fi
elif [ -n "$index_file" ]; then
	ledger="\`$tasks$index_file\`"
else
	ledger="\`$tasks\`"
fi
if [ -n "$seq_file" ]; then
	unit=section
	if [ "$tasks" = "uncommitted" ]; then
		order="in the order \`$seq_file\` in the plan store lists them"
	else
		order="in the order \`$tasks$seq_file\` lists them"
	fi
elif [ -n "$index_file" ]; then
	unit=phase
	order="in the order they appear in that file"
else
	unit=section
	order="in filename order"
fi
if [ "$tasks" = "uncommitted" ]; then
	plan_file="\`{KEY}.md\` in this repository's plan store"
else
	plan_file="\`$tasks{KEY}.md\`"
fi

# ── The block ────────────────────────────────────────────────────────────────────────────
template="$plugin/skills/init/references/workflow-block.md"
[ -f "$template" ] && [ -r "$template" ] || { err "cannot read the template: $template"; exit $EX_RENDER; }
seps=$(LC_ALL=C awk -v a="$SUB_LINE" -v b="$BUL_LINE" -v c="$TRK_LINE" -v d="$PLN_LINE" -v e="$RDY_LINE" '{ sub(/\r$/, "") }
	$0 == a { s = s "a" } $0 == b { s = s "b" } $0 == c { s = s "c" } $0 == d { s = s "d" } $0 == e { s = s "e" }
	END { print s }' "$template")
[ "$seps" = abcde ] || { err "the template does not hold its five marker lines once each, in order: $template"; exit $EX_RENDER; }
retired="$HERE/workflow-retired.txt"
if [ "$subcommand" = apply ]; then
	[ -f "$retired" ] && [ -r "$retired" ] || { err "cannot read the retired wording: $retired"; exit $EX_RENDER; }
fi

WB_BEGIN="$BEGIN_PREFIX$version$BEGIN_TAIL" WB_END="$END_LINE" \
WB_SUB="$SUB_LINE" WB_BUL="$BUL_LINE" WB_TRK="$TRK_LINE" WB_PLN="$PLN_LINE" WB_RDY="$RDY_LINE" \
WB_TASKS_ON="$([ -n "$tasks" ] && echo 1 || echo 0)" \
WB_TRK_ON="$([ "$tracker" != none ] && echo 1 || echo 0)" \
WB_CONFIG="$config_rel" WB_LIST="$list" WB_SKILLS="$skills" WB_LEDGER="$ledger" \
WB_UNIT="$unit" WB_ORDER="$order" WB_PLAN_FILE="$plan_file" \
LC_ALL=C awk '
	BEGIN {
		np = 7
		ph[1] = "{config}"; val[1] = ENVIRON["WB_CONFIG"]
		ph[2] = "{list}"; val[2] = ENVIRON["WB_LIST"]
		ph[3] = "{skills}"; val[3] = ENVIRON["WB_SKILLS"]
		ph[4] = "`{tasksIndexFile or the section files under docs.tasks}`"; val[4] = ENVIRON["WB_LEDGER"]
		ph[5] = "{section|phase}"; val[5] = ENVIRON["WB_UNIT"]
		ph[6] = "{order}"; val[6] = ENVIRON["WB_ORDER"]
		ph[7] = "`{docs.tasks}{KEY}.md`"; val[7] = ENVIRON["WB_PLAN_FILE"]
		tasks = ENVIRON["WB_TASKS_ON"] == "1"
		trk = ENVIRON["WB_TRK_ON"] == "1"
		# The part each line is in: sec, sub, bul, trk, pln or rdy; on[] says whether it is rendered
		# where it stands. The bullets and the ready bullet are also kept for the end.
		part = "sec"
		on["sec"] = 1; on["sub"] = tasks && !trk; on["bul"] = on["sub"]; on["trk"] = trk; on["pln"] = trk && tasks
		print ENVIRON["WB_BEGIN"]
	}
	# fill — each placeholder replaced at its earliest place, left to right; a value is not rescanned.
	function fill(s,   out, best, bk, k, i) {
		out = ""
		while (1) {
			best = 0
			for (k = 1; k <= np; k++) {
				i = index(s, ph[k])
				if (i > 0 && (best == 0 || i < best)) { best = i; bk = k }
			}
			if (!best) return out s
			out = out substr(s, 1, best - 1) val[bk]
			s = substr(s, best + length(ph[bk]))
		}
	}
	{ sub(/\r$/, "") }
	$0 == ENVIRON["WB_SUB"] { part = "sub"; if (on[part]) print ""; next }
	$0 == ENVIRON["WB_BUL"] { part = "bul"; next }
	$0 == ENVIRON["WB_TRK"] { part = "trk"; if (on[part]) print ""; next }
	$0 == ENVIRON["WB_PLN"] { part = "pln"; if (on[part]) print ""; next }
	$0 == ENVIRON["WB_RDY"] { part = "rdy"; next }
	part == "bul" { bullets[++nb] = fill($0) }
	part == "rdy" { bullets[++nb] = fill($0); next }
	on[part] { print fill($0) }
	END {
		if (on["pln"]) { print ""; for (i = 1; i <= nb; i++) print bullets[i] }
		print ENVIRON["WB_END"]
	}
' "$template" >"$work/block" || { err "cannot render the template"; exit $EX_RENDER; }

if [ "$subcommand" = "render" ]; then
	cat "$work/block"
	exit $EX_OK
fi

# ── The target ───────────────────────────────────────────────────────────────────────────
# LINES — awk functions for every scan of the target. infence(l) is called once per line, in order,
# with the line's trailing CR removed; it is true for a fence line and every line between two.
# ishead(l) is true for a heading line; it needs -v h="$HEADING".
LINES='
	function infence(l,   t, c, re) {
		if (fc != "") {
			re = (fc == "`") ? "^[ \t]*`+[ \t]*$" : "^[ \t]*~+[ \t]*$"
			t = l; gsub(/[ \t]/, "", t)
			if (l ~ re && length(t) >= fn) fc = ""
			return 1
		}
		if (l ~ /^ ? ? ?(```|~~~)/) {
			t = l; sub(/^ */, "", t)
			c = substr(t, 1, 1)
			match(t, (c == "`") ? "^`+" : "^~+")
			if (c == "`" && index(substr(t, RLENGTH + 1), "`")) return 0
			fc = c; fn = RLENGTH
			return 1
		}
		return 0
	}
	function ishead(l,   t) { t = l; sub(/[ \t\r]+$/, "", t); return t == h }
'
# readable <path> — exits 6 when the path exists and is not a readable regular file.
readable() {
	[ -e "$1" ] || [ -L "$1" ] || return 0
	[ -f "$1" ] && [ -r "$1" ] || { err "cannot read: $1"; exit $EX_TARGET; }
}
# marked <path> — true when the file holds a begin marker or a heading line.
marked() {
	[ -f "$1" ] || return 1
	[ "$(LC_ALL=C awk -v p="$BEGIN_PREFIX" -v h="$HEADING" "$LINES"'
		{ l = $0; sub(/\r$/, "", l) }
		infence(l) { next }
		(index(l, p) == 1 && l ~ /-->$/) || ishead(l) { print "y"; exit }
	' "$1")" = "y" ]
}

target_rel=$text_rel
readable "$root/$text_rel"
if [ "$scope" = "project" ] && ! marked "$root/$text_rel"; then
	readable "$root/$FALLBACK_TEXT"
	if marked "$root/$FALLBACK_TEXT"; then
		target_rel=$FALLBACK_TEXT
	fi
fi
target="$root/$target_rel"

present=0
if [ -e "$target" ] || [ -L "$target" ]; then
	readable "$target"
	cat "$target" 2>/dev/null >"$work/orig" || { err "cannot read: $target"; exit $EX_TARGET; }
	present=1
fi

# scan: line 1 "nb ne b e bad open" (open: a fence still open at the end, its first line), 2 old, 3 headings.
b=0 e=0 bad=0 nb=0 ne=0 open=0 old="" heads=""
if [ "$present" -eq 1 ]; then
	scan=$(LC_ALL=C awk -v p="$BEGIN_PREFIX" -v end="$END_LINE" -v h="$HEADING" "$LINES"'
		{ l = $0; sub(/\r$/, "", l) }
		# A fence open while a span is open was opened inside the span: the end marker closes it.
		fc != "" && nb > ne && l == end { fc = "" }
		{ was = fc }
		infence(l) { if (was == "" && fc != "") fo = NR; next }
		index(l, p) == 1 && l ~ /-->$/ {
			nb++
			if (nb == 1) { b = NR; old = substr(l, length(p) + 1); sub(/[: ].*$/, "", old) }
			if (!bad && nb > 1) bad = NR
			next
		}
		l == end {
			ne++
			if (ne == 1) e = NR
			if (!bad && (ne > 1 || nb == 0)) bad = NR
			next
		}
		ishead(l) { heads = heads (heads == "" ? "" : " ") NR }
		END {
			if (!bad && nb != ne) bad = (nb > ne) ? b : e
			print nb + 0, ne + 0, b + 0, e + 0, bad + 0, (fc != "" ? fo : 0)
			print old
			print heads
		}
	' "$work/orig")
	set -- $(printf '%s\n' "$scan" | sed -n '1p')
	nb=$1 ne=$2 b=$3 e=$4 bad=$5 open=$6
	old=$(printf '%s\n' "$scan" | sed -n '2p')
	heads=$(printf '%s\n' "$scan" | sed -n '3p')
fi

# fblock: the block in the file's line endings, as --help's "Line endings" says.
eol=lf
if [ "$present" -eq 1 ]; then
	if [ "$bad" -eq 0 ] && [ "$nb" -eq 1 ]; then sb=$b se=$e; else sb=0 se=0; fi
	if [ "$(tail -c 1 "$work/orig" | wc -l)" -eq 0 ]; then ends_nl=0; else ends_nl=1; fi
	eol=$(LC_ALL=C awk -v b="$sb" -v e="$se" -v nl="$ends_nl" '
		{ cr = /\r$/; wn++; wc += cr; last = NR < b || NR > e; lastcr = cr }
		last { n++; c += cr }
		END {
			if (!nl) { wn--; wc -= lastcr; if (last) { n--; c -= lastcr } }
			# With no line break outside the span, the span is the only record of the endings.
			if (n == 0) { n = wn; c = wc }
			print (n > 0 && c == n) ? "crlf" : "lf"
		}
	' "$work/orig")
fi
if [ "$eol" = crlf ]; then
	LC_ALL=C awk '{ printf "%s\r\n", $0 }' "$work/block" >"$work/fblock"
else
	cat "$work/block" >"$work/fblock"
fi || { err "cannot render the template"; exit $EX_RENDER; }

if [ "$present" -eq 0 ]; then
	state=absent
elif [ "$bad" -gt 0 ]; then
	state=broken
elif [ "$nb" -eq 1 ]; then
	# The begin marker's line is not compared: its version and wording never make a span stale.
	head -n "$e" "$work/orig" | tail -n +$((b + 1)) >"$work/span"
	tail -n +2 "$work/fblock" >"$work/body"
	if cmp -s "$work/span" "$work/body"; then state=current; else state=stale; fi
elif [ -n "$heads" ]; then
	state=unmarked
elif [ "$open" -gt 0 ]; then
	# An appended block would land inside the fence, unseen by the next check, and be appended again.
	state=broken bad=$open
else
	state=absent
fi

duplicates=""
if [ "$state" = current ] || [ "$state" = stale ]; then
	for hl in $heads; do
		if [ "$hl" -lt "$b" ] || [ "$hl" -gt "$e" ]; then
			duplicates="${duplicates}duplicate: line $hl$NL"
		fi
	done
fi

if [ "$subcommand" = "check" ]; then
	printf 'file: %s\n' "$target_rel"
	printf 'state: %s\n' "$state"
	[ "$state" != stale ] || printf 'stamp: v%s\n' "$old"
	[ "$state" != broken ] || printf 'broken: line %s\n' "$bad"
	printf '%s' "$duplicates"
	[ "$present" -eq 1 ] || err "the text file does not exist: $target_rel"
	exit $EX_OK
fi

# ── apply ────────────────────────────────────────────────────────────────────────────────
if [ "$state" = broken ]; then
	if [ "$nb" -eq 0 ] && [ "$ne" -eq 0 ]; then
		err "a fence opened at line $bad of $target_rel is never closed; nothing written"
	else
		err "broken markers at line $bad of $target_rel; nothing written"
	fi
	exit $EX_BROKEN
fi

# sentences, after $LINES — one normalised sentence per line (with -v units=1, one unit); a fence's
# non-blank line as it stands after a tab, which no normalised sentence starts with.
SENTENCES='
	function squeeze(s) { gsub(/[ \t]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); return s }
	function emit(s, whole,   n, i, j, c, start) {
		if (s == "") return
		if (units || whole) { print s; return }
		n = length(s); start = 1
		for (i = 1; i <= n; i++) {
			c = substr(s, i, 1)
			if (c != "." && c != "?" && c != "!") continue
			j = i
			if (index(")]", substr(s, j + 1, 1)) > 0 && substr(s, j + 1, 1) != "") j++
			if (substr(s, j + 1, 1) == " " && substr(s, j + 2, 1) ~ /^[A-Z`(*]$/) {
				print substr(s, start, j - start + 1)
				start = j + 2
				i = j + 1
			}
		}
		if (start <= n) print substr(s, start)
	}
	function flush() { emit(buf, item); buf = ""; item = 0 }
	{ sub(/\r$/, "") }
	infence($0) { flush(); if ($0 ~ /[^ \t]/) print "\t" $0; next }
	{ l = squeeze($0) }
	l == "" { flush(); next }
	l ~ /^#+ / { flush(); emit(l, 1); next }
	l ~ /^([-*+]|[0-9]+[.)]) / { flush(); buf = l; item = 1; next }
	{ buf = (buf == "" ? l : buf " " l) }
	END { flush() }
'

if [ "$state" = current ]; then
	printf 'file: %s\n' "$target_rel"
	printf '%s' "$duplicates"
	printf 'result: unchanged\n'
	exit $EX_OK
fi

# ── Can the target be written ────────────────────────────────────────────────────────────
# Decided before the new text is built, so a refusal prints one stderr line and nothing else.
if [ -L "$target" ]; then
	err "not written: $target_rel is a symbolic link"; exit $EX_TARGET
fi
if [ "$present" -eq 1 ]; then
	[ -w "$target" ] || { err "cannot write: $target_rel"; exit $EX_TARGET; }
fi
target_dir=$(dirname "$target")
# missing: the folders to create, outermost first, one per line; dir: the nearest existing one.
missing=""
dir=$target_dir
while [ ! -d "$dir" ]; do
	if [ -e "$dir" ] || [ -L "$dir" ]; then err "cannot create: $target_dir"; exit $EX_TARGET; fi
	missing="$dir$NL$missing"
	dir=$(dirname "$dir")
done
[ -w "$dir" ] || { err "cannot write in: $dir"; exit $EX_TARGET; }

# ── The new text ─────────────────────────────────────────────────────────────────────────
# Every file under $work is made by a redirection, so it is the script's own and writable whatever
# the target's mode. A step that fails ends the run before anything is written.
build_fail() { err "not written: the new text for $target_rel could not be built"; exit $EX_TARGET; }
# orig_lines <first> [<count>] — prints the original's lines from <first>, <count> of them or all to
# the end, byte for byte.
orig_lines() {
	tail -n +"$1" "$work/orig" >"$work/slice" || return 1
	if [ -n "${2:-}" ]; then head -n "$2" "$work/slice"; else cat "$work/slice"; fi
}

case "$state" in
	absent)
		if [ "$present" -eq 0 ]; then
			cat "$work/fblock" >"$work/new" || build_fail
			result=created
		else
			cat "$work/orig" >"$work/new" || build_fail
			if [ "$eol" = crlf ]; then br='\r\n'; else br='\n'; fi
			if [ -s "$work/orig" ]; then
				if [ "$(tail -c 1 "$work/orig" | wc -l)" -eq 0 ]; then
					printf "$br$br" >>"$work/new" || build_fail
				elif [ -n "$(tail -n 1 "$work/orig" | LC_ALL=C sed 's/\r$//')" ]; then
					printf "$br" >>"$work/new" || build_fail
				fi
			fi
			cat "$work/fblock" >>"$work/new" || build_fail
			result=appended
		fi
		;;
	stale)
		: >"$work/new" || build_fail
		[ "$b" -le 1 ] || orig_lines 1 $((b - 1)) >>"$work/new" || build_fail
		cat "$work/fblock" >>"$work/new" || build_fail
		orig_lines $((e + 1)) >>"$work/new" || build_fail
		result="updated from v$old"
		;;
	unmarked)
		# ranges: "start last end" per section: last leaves out the blank lines that end it.
		ranges=$(LC_ALL=C awk -v h="$HEADING" "$LINES"'
			{ l = $0; sub(/\r$/, "", l); f = infence(l) }
			!f && l ~ /^## / {
				if (open) print s, last, NR - 1
				open = ishead(l)
				if (open) { s = NR; last = NR }
				next
			}
			open && l !~ /^[ \t]*$/ { last = NR }
			END { if (open) print s, last, NR }
		' "$work/orig") || build_fail
		next_line=1
		first=1
		: >"$work/new" || build_fail
		: >"$work/removed" || build_fail
		total=$(LC_ALL=C awk 'END { print NR }' "$work/orig") || build_fail
		# The first section keeps its ending blank lines after the block; a later one loses them, so
		# no run of blank lines is left where it stood.
		while read -r rs re rf; do
			[ -n "$rs" ] || continue
			[ "$rs" -le "$next_line" ] || orig_lines "$next_line" $((rs - next_line)) >>"$work/new" || build_fail
			orig_lines "$rs" $((re - rs + 1)) >>"$work/removed" || build_fail
			printf '\n' >>"$work/removed" || build_fail
			if [ "$first" -eq 1 ]; then
				cat "$work/fblock" >>"$work/new" || build_fail
				first=0
				next_line=$((re + 1))
			else
				next_line=$((rf + 1))
			fi
		done <<EOF
$ranges
EOF
		[ "$next_line" -gt "$total" ] || orig_lines "$next_line" >>"$work/new" || build_fail
		LC_ALL=C awk -v units=1 "$LINES$SENTENCES" "$work/block" >"$work/block.units" || build_fail
		LC_ALL=C awk "$LINES$SENTENCES" "$work/removed" >"$work/removed.sentences" || build_fail
		# A wildcard between backticks takes only a list of names, so a project's own sentence with that opening stays dropped.
		dropped=$(WB_RETIRED="$retired" LC_ALL=C awk '
			function squeeze(s) { gsub(/[ \t]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); return s }
			function fills(r, k, x) {
				if (x == "") return 0
				if (!names[r, k]) return 1
				return x ~ /^[^` ]+(` ?, ?(and )?`[^` ]+|` and `[^` ]+)*$/
			}
			# Every place of the next literal is tried, since a list wildcard may refuse the first.
			function rest(s, r, k, pos,   lit, L, n, q) {
				lit = part[r, k + 1]; L = length(lit); n = length(s)
				if (k + 1 == parts[r]) {
					q = n - L + 1
					return q > pos && substr(s, q) == lit && fills(r, k, substr(s, pos, q - pos))
				}
				for (q = pos + 1; q + L - 1 <= n; q++)
					if (substr(s, q, L) == lit && fills(r, k, substr(s, pos, q - pos)) && rest(s, r, k + 1, q + L)) return 1
				return 0
			}
			function matches(s, r) {
				if (parts[r] == 1) return s == part[r, 1]
				if (substr(s, 1, length(part[r, 1])) != part[r, 1]) return 0
				return rest(s, r, 1, length(part[r, 1]) + 1)
			}
			BEGIN {
				while ((getline l < ENVIRON["WB_RETIRED"]) > 0) {
					sub(/\r$/, "", l)
					if (substr(l, 1, 1) == "#") continue
					l = squeeze(l)
					if (l == "") continue
					nr++; m = 0
					while ((i = index(l, "{*}")) > 0) { part[nr, ++m] = substr(l, 1, i - 1); l = substr(l, i + 3) }
					part[nr, ++m] = l
					parts[nr] = m
					for (k = 1; k < m; k++) names[nr, k] = part[nr, k] ~ /`$/ && part[nr, k + 1] ~ /^`/
				}
			}
			NR == FNR { held[NR] = $0; n = NR; next }
			substr($0, 1, 1) == "\t" { print "dropped: " substr($0, 2); next }
			seen[$0]++ { next }
			{
				for (k = 1; k <= n; k++) if (index(held[k], $0) > 0) next
				for (r = 1; r <= nr; r++) if (matches($0, r)) { print "retired: " $0; next }
				print "dropped: " $0
			}
		' "$work/block.units" "$work/removed.sentences") || build_fail
		result=converted
		;;
esac

# ── The write ────────────────────────────────────────────────────────────────────────────
while IFS= read -r m; do
	[ -n "$m" ] || continue
	mkdir "$m" 2>/dev/null || { err "cannot create: $target_dir"; exit $EX_TARGET; }
	made="$m$NL$made"
done <<EOF
$missing
EOF
tmp_target="$target.workflow-block.$$"
{ [ ! -e "$tmp_target" ] && [ ! -L "$tmp_target" ] && (set -C; : >"$tmp_target") 2>/dev/null; } || { tmp_target=""; err "cannot create a temp file beside: $target_rel"; exit $EX_TARGET; }
if [ "$present" -eq 1 ]; then
	cp -p "$target" "$tmp_target" 2>/dev/null || { err "cannot copy the mode of: $target_rel"; exit $EX_TARGET; }
fi
cat "$work/new" 2>/dev/null >"$tmp_target" || { err "cannot write the temp file for: $target_rel"; exit $EX_TARGET; }
mv -f "$tmp_target" "$target" 2>/dev/null || { err "cannot replace: $target_rel"; exit $EX_TARGET; }
tmp_target=""
made=""

printf 'file: %s\n' "$target_rel"
printf '%s' "$duplicates"
[ -z "${dropped:-}" ] || printf '%s\n' "$dropped"
printf 'result: %s\n' "$result"
exit $EX_OK
