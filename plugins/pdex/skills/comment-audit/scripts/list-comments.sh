#!/bin/sh
# list-comments.sh — lists the comment blocks of a project's tracked files that the comment mode
# names, one row per block. Writes nothing. `--help` is the contract.
#
# POSIX sh, git, awk; jq when the project has a config. The scan is comment-forms.awk's, the one
# the comment-style reminder runs, so a row here is a block the reminder names on a Write of the
# same text. Invocable as `sh list-comments.sh …`, so it does not depend on the executable bit.

PROG=${0##*/}
case $0 in
	*/*) HERE=${0%/*} ;;
	*) HERE=. ;;
esac
# Absolute, because the scan runs after the cd into the project root.
case $HERE in
	/*) ;;
	*) HERE=$(pwd)/$HERE ;;
esac
FORMS="$HERE/../../../hooks/scripts/comment-forms.awk"
FILTER="$HERE/../../init/scripts/comments.jq"
LOOKUP="$HERE/../../init/scripts/resolve-config.sh"

# ── Exit codes ───────────────────────────────────────────────────────────────────────────
EX_OK=0
EX_USAGE=2
EX_NOTGIT=3
EX_INVALID=4
EX_MISSING=5

usage() {
	cat <<EOF
Usage:
  $PROG --project-root <dir> [--all]
  $PROG --help

Lists the comment blocks of the project's files that its comment mode names. Writes nothing.
With --all, agentic mode lists every block it lists without it and every other block that default
mode's noise test keeps; default mode lists the same rows with --all as without it.

The mode is the config's comments field as comments.jq (skills/init/scripts) reads it, from the
config file resolve-config.sh --config-only names; no config is default mode.

Files: every path git ls-files prints in the project root, whose extension has a comment family
(ts, tsx, js, jsx, mjs and cjs; sh, yml, yaml and py), outside any node_modules or dist folder. No
untracked file. A tracked entry that is no regular file (a folder, a submodule, a symbolic link)
or is missing from the work tree is skipped in silence. A file of a comment family that cannot be
read, or that stops the scan, is skipped with the stderr line "skipped: <path>", and the list goes
on.

Each file is scanned as the comment-style reminder hook scans a Write of its text: the scan of
hooks/scripts/comment-forms.awk, whole file, no cap.
  agentic   a row for every block that fits none of the three forms of the Agentic comments
            section of comment-style.md; an empty list means every comment fits a form
  agentic --all
            a row for every block agentic mode lists and every other block that is not machine
            noise as default mode tests it, a block that fits a form included; blocks are grouped
            as in agentic mode, so a directive line is a block of its own, a directive that fits
            its form gets no row, and a shebang is no comment
  default   a row for every block that is not machine noise (a directive, a separator, a shebang,
            no letter or digit)

Stdout, nothing else, one row per block, in the order git ls-files gives (byte order of the path)
and then by line:
  <path>:<first line of the block><TAB><kind>
<path> is relative to the project root, as git prints it with core.quotePath false (a path with a
quote, a backslash or a control character stays in git's quotes). <kind> is the block's shape, the
first that holds:
  doc          a block that opens with /** (and is no /**/)
  multi-line   a block of more than one line
  trailing     a comment after code on its line
  line         any other

Every refusal prints one stderr line and nothing on stdout. When two hold, the first in this list
wins: usage, a missing file or tool, not a git work tree, the comments field.

Exit | Meaning
  $EX_OK    listed; an empty stdout is a list of none
  $EX_USAGE    usage: no --project-root, an unknown or extra argument, --project-root given twice
       or without a value, --all given twice, a project root that is no folder, or one the config
       lookup refuses
  $EX_NOTGIT    the project root is not inside a git work tree
  $EX_INVALID    the comments field is invalid, or the config is not JSON: the reason on stderr
  $EX_MISSING    git or awk is not installed, jq is not installed and the project has a config,
       comment-forms.awk, comments.jq or resolve-config.sh is missing, git ls-files fails, or the
       scan fails
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }
usage_error() { err "$1"; exit $EX_USAGE; }

# ── Arguments ────────────────────────────────────────────────────────────────────────────
root=""
root_given=0
all=0
while [ $# -gt 0 ]; do
	case $1 in
		--help)
			[ $# -eq 1 ] || usage_error "--help takes no other argument"
			usage
			exit $EX_OK
			;;
		--all)
			[ "$all" -eq 0 ] || usage_error "--all given twice"
			all=1
			shift
			;;
		--project-root)
			[ "$root_given" -eq 0 ] || usage_error "--project-root given twice"
			[ $# -ge 2 ] || usage_error "--project-root needs a value"
			root=$2
			root_given=1
			shift 2
			;;
		*) usage_error "unknown argument: $1" ;;
	esac
done
[ "$root_given" -eq 1 ] || usage_error "--project-root is required"
[ -d "$root" ] || usage_error "the project root is no folder: $root"
# A relative root is entered as ./<value>: no CDPATH match, no option, never the previous folder.
case $root in
	/*) root_at=$root ;;
	*) root_at=./$root ;;
esac

# ── What the scan needs ──────────────────────────────────────────────────────────────────
for need in "$FORMS" "$FILTER" "$LOOKUP"; do
	[ -r "$need" ] || { err "missing: $need"; exit $EX_MISSING; }
done
for tool in git awk; do
	command -v "$tool" >/dev/null 2>&1 || { err "$tool is not installed"; exit $EX_MISSING; }
done

inside=$(git -C "$root" rev-parse --is-inside-work-tree 2>/dev/null)
[ "$inside" = true ] || { err "not a git work tree: $root"; exit $EX_NOTGIT; }

# ── The mode ─────────────────────────────────────────────────────────────────────────────
nl='
'
found=$(sh "$LOOKUP" --config-only --project-root "$root" 2>/dev/null) || {
	err "the config lookup refuses the project root: $root"
	exit $EX_USAGE
}
config=""
case "$nl$found" in
	*"${nl}config: "*)
		config=${found#*"config: "}
		config=${config%%"$nl"*}
		;;
esac
ag=0
globs="[]"
if [ -n "$config" ]; then
	command -v jq >/dev/null 2>&1 || { err "jq is not installed"; exit $EX_MISSING; }
	line=$(jq -r -s -f "$FILTER" "$config" 2>/dev/null) || {
		err "comments: the config is not JSON: $config"
		exit $EX_INVALID
	}
	case $line in
		default) ;;
		agentic"	"*)
			ag=1
			globs=${line#agentic?}
			;;
		invalid"	"*)
			err "comments: ${line#invalid?}"
			exit $EX_INVALID
			;;
		*)
			err "comments: comments.jq printed no verdict"
			exit $EX_INVALID
			;;
	esac
fi

# ── The list ─────────────────────────────────────────────────────────────────────────────
cd "$root_at" || usage_error "cannot enter the project root: $root"
files=$(git -c core.quotePath=false ls-files) || { err "git ls-files failed in $root"; exit $EX_MISSING; }

# entry_info <entry> — 1 when the scan reads a file of that name (a comment family, no excluded
# folder), else 0; then the path the entry names, git's quotes undone; then a dot.
entry_info() {
	CF_E=$1 awk "$(cat "$FORMS")$nl"'BEGIN { p = cf_unquote(ENVIRON["CF_E"]); printf "%d%s.", (!cf_excluded(p) && cf_lang(p) != ""), p }' </dev/null
}

# readable_entries — the entries that are regular files the shell can read, one a line; a file of a
# comment family that cannot be read gets its "skipped:" line on stderr.
readable_entries() {
	printf '%s\n' "$files" | while IFS= read -r entry; do
		[ -n "$entry" ] || continue
		fam=""
		path=$entry
		case $entry in
			\"*)
				info=$(entry_info "$entry") || continue
				fam=${info%"${info#?}"}
				path=${info#?}
				path=${path%.}
				;;
		esac
		{ [ -L "$path" ] || [ ! -f "$path" ]; } && continue
		if [ ! -r "$path" ]; then
			[ -n "$fam" ] || { info=$(entry_info "$entry") && fam=${info%"${info#?}"}; }
			[ "$fam" != 1 ] || printf 'skipped: %s\n' "$entry" >&2
			continue
		fi
		printf '%s\n' "$entry"
	done
}

scan() { CF_GLOBS="$globs" awk -v CF_MAIN=list -v CF_AG="$ag" -v CF_ALL="$all" -f "$FORMS" 2>/dev/null; }

readable=$(readable_entries)
rows=$(printf '%s\n' "$readable" | scan) && {
	[ -z "$rows" ] || printf '%s\n' "$rows"
	exit $EX_OK
}
# A file stopped the scan (a byte the locale cannot decode, say): each file alone, the rows of
# every other file kept. The scan of no file at all tells a broken scan from a file it stops on.
scan </dev/null >/dev/null || { err "the scan failed"; exit $EX_MISSING; }
printf '%s\n' "$readable" | while IFS= read -r entry; do
	rows=$(printf '%s\n' "$entry" | scan) || { printf 'skipped: %s\n' "$entry" >&2; continue; }
	[ -z "$rows" ] || printf '%s\n' "$rows"
done
exit $EX_OK
