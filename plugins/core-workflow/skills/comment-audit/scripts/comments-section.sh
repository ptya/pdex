#!/bin/sh
# comments-section.sh — tells whether a text file's comments section is the plugin's text of a
# mode, and replaces it by the plugin's text of a mode. `--help` is the contract.
#
# POSIX sh and awk. Invocable as `sh comments-section.sh …`, so it does not depend on the
# executable bit surviving a marketplace install.

PROG=$(basename "$0")
LC_ALL=C
export LC_ALL

# ── Exit codes ───────────────────────────────────────────────────────────────────────────
EX_OK=0
EX_USAGE=2
EX_REFUSED=3
EX_RULE=4
EX_FILE=5

HERE=$(cd "$(dirname "$0")" && pwd)
RULE="$HERE/../../review/references/comment-style.md"

usage() {
	cat <<EOF
Usage:
  $PROG --check <file>
  $PROG --write default|agentic <file> [--force]
  $PROG --help

The plugin's text of a mode is the lines of skills/review/references/comment-style.md from the
line that is exactly the mode's heading up to, not including, the next line starting with "## ":
the section init appends. The heading of default is "## Comments", of agentic
"## Agentic comments". The script reads that file at each run and holds no copy of either text.

A section of <file> starts at a line outside a fenced block that is exactly "## Comments" or
"## Agentic comments" and ends before the next line outside a fenced block starting "## " or "# ",
or at the end of the file; a heading line inside a fenced block is neither a start nor an end. A
fenced block opens at a line of optional blanks and three or more backticks with no backtick after
them on the line, or three or more tildes, and closes at a line of optional blanks, at least as
many of the same character, optional blanks and an optional carriage return. Every byte is read as one character, so a byte that is no UTF-8 is read
like any other.
A section equals a text when their lines match byte for byte once the empty lines at the end of
each are dropped; a carriage return is a byte like any other, and a last line with no newline
differs from one with a newline. A symbolic link is read and written through.

--check   Prints exactly one line, writes nothing:
  section: default     one section, and it equals the plugin's text of default
  section: agentic     one section, and it equals the plugin's text of agentic
  section: edited      one section, and it equals neither
  section: absent      no section, or no file
  section: multiple    more than one section heading
  With no file, a dangling symbolic link included, one line on stderr says "the file does not
  exist" and names <file>; under --write too, beside "refused: absent".

--write   Writes nothing unless the state permits it, then prints one line:
  written: <mode>      the state was default, agentic, or edited with --force: the section's
                       lines, from its heading to its last non-empty line, are replaced by the
                       plugin's text of <mode> without its trailing empty lines; every other
                       byte of the file is unchanged
  unchanged: <mode>    the state already is <mode>; nothing is written
  refused: edited      the state is edited and --force is not given, or, with --force too, a
                       fenced block opened in the section meets a fence line with an info
                       string, which closes no block, before its closing line, or a fenced
                       block opened in the section and the file ends inside a fenced block,
                       since a later block's opening line may have closed it (a line on stderr
                       says so); nothing is written
  refused: absent      no section, or no file; nothing is written
  refused: multiple    more than one section heading; nothing is written
  A file the script cannot write is refused before the write. The write goes through a temp file
  beside the file (the link's target for a symbolic link), which takes the file's mode, and a
  rename, so another hard link to the file keeps the old text.

Exit | Meaning
  $EX_OK    printed the state, written, unchanged, or this help
  $EX_USAGE    usage: no option, an unknown option or mode, a missing or empty argument, an extra one
  $EX_REFUSED    (--write) refused: edited, absent or multiple
  $EX_RULE    the rule file is missing, unreadable, or holds no line that is a mode's heading
  $EX_FILE    the file is not a regular file or not readable, its symbolic links loop or pass 40,
       or (--write) it cannot be written or the write failed
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }
usage_fault() { printf 'usage: %s --check <file> | --write default|agentic <file> [--force] | --help\n' "$PROG" >&2; exit $EX_USAGE; }

# ── Arguments ────────────────────────────────────────────────────────────────────────────
action=""
mode=""
file=""
force=0
case $#:${1:-} in
1:--help) usage; exit $EX_OK ;;
2:--check) action=check; file=$2 ;;
3:--write) action=write; mode=$2; file=$3 ;;
4:--write)
	action=write; mode=$2; file=$3
	[ "$4" = "--force" ] || usage_fault
	force=1
	;;
*) usage_fault ;;
esac
[ -n "$file" ] || usage_fault
if [ "$action" = write ]; then
	case "$mode" in default | agentic) ;; *) usage_fault ;; esac
fi
case "$file" in /*) ;; *) file="./$file" ;; esac

work=$(mktemp -d "${TMPDIR:-/tmp}/comments-section.XXXXXX") || { err "cannot create a temp directory"; exit $EX_FILE; }
tmp_target=""
trap 'rm -rf "$work"; [ -z "$tmp_target" ] || rm -f "$tmp_target"' EXIT
trap 'exit 1' HUP INT TERM

# ── The plugin's text of each mode ───────────────────────────────────────────────────────
[ -f "$RULE" ] && [ -r "$RULE" ] || { err "the rule file is missing or unreadable: $RULE"; exit $EX_RULE; }

# extract <heading> <out> — the rule file's slice for the heading, its trailing empty lines dropped.
extract() {
	CS_HEADING=$1 awk '
		BEGIN { h = ENVIRON["CS_HEADING"]; on = 0; n = 0 }
		on && /^## / { exit }
		$0 == h { on = 1 }
		on { line[++n] = $0 }
		END { while (n > 0 && line[n] == "") n--; for (i = 1; i <= n; i++) print line[i] }
	' <"$RULE" >"$2" || { err "cannot read the rule file: $RULE"; exit $EX_RULE; }
	[ -s "$2" ] || { err "the rule file holds no line \"$1\": $RULE"; exit $EX_RULE; }
}
extract "## Comments" "$work/default"
extract "## Agentic comments" "$work/agentic"

# ── The file, through its symbolic links ─────────────────────────────────────────────────
target=$file
hops=0
while [ -L "$target" ]; do
	hops=$((hops + 1))
	[ "$hops" -le 40 ] || { err "the file passes more than 40 symbolic links, or a loop: $file"; exit $EX_FILE; }
	link=$(readlink "$target") || { err "cannot read the symbolic link: $target"; exit $EX_FILE; }
	case "$link" in
	/*) target=$link ;;
	*) target=$(dirname "$target")/$link ;;
	esac
done

state=absent
if [ -e "$target" ]; then
	[ -f "$target" ] || { err "not a regular file: $file"; exit $EX_FILE; }
	[ -r "$target" ] || { err "not readable: $file"; exit $EX_FILE; }
	# Prints: <section headings> <first line> <last non-empty line> <lines in file> <state> <open>
	# where <open> is 1 when a fenced block opened in the section meets an info-string fence line before
	# its closing line, or the file ends inside a fenced block after one opened in the section: a later
	# block's opening line may then have closed the section's block.
	scan=$(CS_DEFAULT="$work/default" CS_AGENTIC="$work/agentic" awk '
		function load(path, arr,    n, l) {
			n = 0
			while ((getline l < path) > 0) arr[++n] = l
			close(path)
			return n
		}
		BEGIN {
			nd = load(ENVIRON["CS_DEFAULT"], d)
			na = load(ENVIRON["CS_AGENTIC"], a)
			fence = ""; heads = 0; start = 0; ended = 0; last = 0; in_section = 0; unclosed = 0; opened = 0
		}
		{
			line[NR] = $0
			outside = (fence == "")
			if (fence == "") {
				run = ""
				if (match($0, /^[ \t]*(```+|~~~+)/)) {
					run = substr($0, RSTART, RLENGTH); sub(/^[ \t]*/, "", run)
					if (substr(run, 1, 1) == "`" && index(substr($0, RSTART + RLENGTH), "`")) run = ""
				}
				if (run != "") {
					fence = run
					in_section = (start && !ended)
					if (in_section) opened = 1
				} else if (start && !ended && NR > start && ($0 ~ /^## / || $0 ~ /^# /)) {
					ended = 1
				}
			} else {
				rest = $0; sub(/^[ \t]*/, "", rest)
				c = substr(fence, 1, 1)
				k = 0
				while (substr(rest, k + 1, 1) == c) k++
				if (k >= length(fence)) {
					if (substr(rest, k + 1) ~ /^[ \t]*\r?$/) fence = ""
					else if (in_section) unclosed = 1
				}
			}
			if (outside && ($0 == "## Comments" || $0 == "## Agentic comments")) {
				heads++
				if (!start) start = NR
			}
			if (start && !ended && $0 != "") last = NR
		}
		END {
			state = "none"
			if (heads == 1) {
				n = last - start + 1
				state = "edited"
				if (n == nd) { same = 1; for (i = 1; i <= n; i++) if (line[start + i - 1] != d[i]) { same = 0; break } if (same) state = "default" }
				if (state == "edited" && n == na) { same = 1; for (i = 1; i <= n; i++) if (line[start + i - 1] != a[i]) { same = 0; break } if (same) state = "agentic" }
			}
			print heads, start, last, NR, state, (unclosed || (opened && fence != "")) ? 1 : 0
		}
	' <"$target") || { err "cannot read: $file"; exit $EX_FILE; }
	set -- $scan
	heads=$1 first=$2 last=$3 total=$4 state=$5 open=$6
	if [ "$heads" -eq 0 ]; then
		state=absent
	elif [ "$heads" -gt 1 ]; then
		state=multiple
	elif [ "$state" != edited ] && [ "$last" -eq "$total" ] && [ -n "$(tail -c 1 "$target")" ]; then
		state=edited
	fi
else
	err "the file does not exist: $file"
fi

if [ "$action" = check ]; then
	printf 'section: %s\n' "$state"
	exit $EX_OK
fi

# ── The write ────────────────────────────────────────────────────────────────────────────
case "$state" in
"$mode") printf 'unchanged: %s\n' "$mode"; exit $EX_OK ;;
default | agentic) ;;
edited)
	if [ "$open" -eq 1 ]; then
		err "a fenced block opened in the section is not closed before a fence line with an info string, or the file ends inside a fenced block: $file"
		printf 'refused: edited\n'
		exit $EX_REFUSED
	fi
	[ "$force" -eq 1 ] || { printf 'refused: edited\n'; exit $EX_REFUSED; }
	;;
*) printf 'refused: %s\n' "$state"; exit $EX_REFUSED ;;
esac

{
	[ "$first" -le 1 ] || sed -n "1,$((first - 1))p" "$target"
	cat "$work/$mode"
	tail -n "+$((last + 1))" "$target"
} >"$work/new" || { err "cannot build the new text of: $file"; exit $EX_FILE; }

[ -w "$target" ] || { err "cannot write: $file"; exit $EX_FILE; }
tmp_target="$(dirname "$target")/.comments-section.$$"
(set -C; : >"$tmp_target") 2>/dev/null || { tmp_target=""; err "cannot create a temp file beside: $target"; exit $EX_FILE; }
cp -p "$target" "$tmp_target" 2>/dev/null || { err "cannot copy the mode of: $target"; exit $EX_FILE; }
cat "$work/new" 2>/dev/null >"$tmp_target" || { err "cannot write the temp file for: $target"; exit $EX_FILE; }
mv -f "$tmp_target" "$target" 2>/dev/null || { err "cannot replace: $target"; exit $EX_FILE; }
tmp_target=""
printf 'written: %s\n' "$mode"
exit $EX_OK
