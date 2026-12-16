#!/bin/sh
# personal-ignore.sh — reports, adds and removes the block of personal-scope patterns in a project's
# .gitignore. `--help` is the contract.
#
# POSIX sh; git for the committed: line only. Invocable as `sh personal-ignore.sh …`, so it does not
# depend on the executable bit surviving a marketplace install.

PROG=${0##*/}
case "$0" in
	*/*) HERE=${0%/*} ;;
	*) HERE=. ;;
esac

COMMENT='# pdex, personal scope'
# One pattern ignores the personal files under .claude/ whose name holds the personal marker, so a
# new kind of them leaves the ignore lines as they are. --help states the rule that picks the kinds.
COLLECTOR='.claude/**/*.local.*'

# ── Exit codes ───────────────────────────────────────────────────────────────────────────
EX_OK=0
EX_USAGE=2
EX_LIST=3
EX_FILE=5

usage() {
	cat <<EOF
Usage:
  $PROG inspect --project-root <dir>
  $PROG apply   --project-root <dir>
  $PROG remove  --project-root <dir>
  $PROG --help

Keeps the files of personal scope out of git through <project root>/.gitignore.

  --project-root <dir>   The project. Resolved to an absolute physical path.

The list file is scope-files.tsv beside this script, or the file PDEX_SCOPE_FILES names: one line
per kind, four tab-separated non-empty fields. An empty line is skipped; any other line with not
exactly four non-empty fields is refused.

A kind's own pattern is the third field of its line (the personal-scope path) with every <name>
replaced by *. When the kind's own pattern starts with ${COLLECTOR%%/*}/ and its last path segment, a
final / aside, matches the glob ${COLLECTOR##*/}, the kind's pattern is
  $COLLECTOR
which ignores every file in any folder under ${COLLECTOR%%/*}/ whose name matches ${COLLECTOR##*/}; otherwise it
is the kind's own pattern. The patterns are the kinds' patterns in list order, each once. A kind's
own pattern that is not itself a pattern is a retired line: the line an older block held for the
kind.

The block is the comment line
  $COMMENT
followed directly by lines that each hold a pattern or a retired line. A line holds a pattern or a
retired line when the whole line equals it, byte for byte.

inspect   Writes nothing, ever. Prints two lines:
  block: complete       every pattern is held by some line of the file, in a block or not, and no
                        block holds a retired line
  block: partial        the comment line is in the file, and some pattern is held by no line or
                        a block holds a retired line
  block: absent         the comment line is not in the file and some pattern is held by no line;
                        a missing file is absent
  committed: yes        the project root is inside a git work tree, .gitignore is tracked, and
                        its bytes, as git would store them, equal those in HEAD
  committed: no         otherwise: git not on PATH, no repository, no commit yet, untracked,
                        changed, or missing

apply     Writes when some pattern is held by no line of the file, or a block holds a retired line.
          With no comment line in the file, it appends the comment line and each pattern no line
          holds at the end of the file, creating the file when absent; when the file's last byte is
          not a line break, it adds one first. With a comment line, it rewrites the block of the
          first comment line as the comment line followed, in list order, by each pattern that a
          line of that block holds or no line of the file holds, and it deletes each retired line
          from every other block. A pattern held only outside the blocks stays where it is and is
          not added; every line outside the blocks stays, a retired line included. Every line it
          writes ends with a line break. It never adds an empty line. Prints:
  added: <pattern>      one line per pattern no line held, in list order
  removed: <line>       one line per retired line deleted from a block, in file order
  written: yes|no       the closing line; no when it had nothing to write, and then the file's
                        bytes and modification time are as they were

remove    Deletes every comment line and the lines that follow it with no gap, stopping at the
          first line that holds neither a pattern nor a retired line, and no other line. A pattern
          line or a retired line outside a block stays. With no comment line it writes nothing. It
          never deletes the file, even when it leaves it empty. Prints:
  removed: <line>       one line per line deleted, in file order, the comment lines included
  written: yes|no       the closing line

apply, then remove, leaves the file's bytes as they were before apply when the file held no comment
line, existed, and was empty or ended with a line break. A file that was absent stays as an empty
file; a file whose last byte was not a line break keeps the line break apply added; a file that
held a comment line before apply loses its whole block.

Every write goes to a temp file in the project root, then a rename over .gitignore; the file's
mode is kept. Every refusal is decided before the first write, prints one stderr line and nothing on
stdout, and writes nothing. When two hold, the first in this list wins: usage, the list file,
.gitignore.

Limits:
  - Only <project root>/.gitignore is read and written; a .gitignore in another folder, the
    repository's info/exclude and a global excludes file are not read.
  - A broader pattern on another line, one whose wildcard covers the same files, holds nothing; so
    does a line with trailing blanks or a carriage return.
  - Two list lines that give the same pattern add it once.

Exit | Meaning
  $EX_OK    done; the lines are the result
  $EX_USAGE    usage: no subcommand, an unknown subcommand or option, an extra argument, an option
       given twice or without its value, --project-root missing, not a directory, or not enterable;
       the project root, as resolved, or the list path holds a line break
  $EX_LIST    the list file is missing, not a regular file, or unreadable; or it is empty, or one of
       its non-empty lines does not have exactly four tab-separated non-empty fields (five included)
  $EX_FILE    .gitignore exists and is not a regular file (a symbolic link included) or cannot be
       read; or (apply, remove) a write is due and the file or the project root cannot be written,
       or the write failed
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }

# ── Arguments ────────────────────────────────────────────────────────────────────────────
subcommand=""
root_arg=""
root_given=0

while [ $# -gt 0 ]; do
	case "$1" in
		--help|-h) usage; exit $EX_OK ;;
		--project-root)
			[ "$root_given" -eq 0 ] || { err "--project-root given twice"; exit $EX_USAGE; }
			[ $# -ge 2 ] || { err "--project-root needs a value"; exit $EX_USAGE; }
			root_arg=$2; root_given=1; shift 2 ;;
		-*) err "unknown option: $1"; exit $EX_USAGE ;;
		*)
			[ -z "$subcommand" ] || { err "unexpected argument: $1"; exit $EX_USAGE; }
			subcommand=$1; shift ;;
	esac
done

case "$subcommand" in
	inspect|apply|remove) ;;
	"") err "no subcommand; use inspect, apply or remove"; exit $EX_USAGE ;;
	*) err "unknown subcommand: $subcommand"; exit $EX_USAGE ;;
esac
[ "$root_given" -eq 1 ] || { err "--project-root is required"; exit $EX_USAGE; }
NL='
'
# no_break <what> <path> — a path with a line break is never printed: one stderr line, exit 2.
no_break() {
	case "$2" in
		*"$NL"*) err "$1 holds a line break and cannot be reported"; exit $EX_USAGE ;;
	esac
}
no_break "--project-root" "$root_arg"
[ -d "$root_arg" ] || { err "--project-root is not a directory: $root_arg"; exit $EX_USAGE; }
# A relative root is entered as ./<value>, so a directory named - is not the previous directory.
case "$root_arg" in
	/*) root_enter=$root_arg ;;
	*) root_enter=./$root_arg ;;
esac
root=$(cd -P -- "$root_enter" && pwd) || { err "cannot enter --project-root: $root_arg"; exit $EX_USAGE; }
no_break "the project root" "$root"

# ── The patterns ─────────────────────────────────────────────────────────────────────────
TAB='	'
list="${PDEX_SCOPE_FILES:-$HERE/scope-files.tsv}"
no_break "the list path" "$list"
[ -f "$list" ] && [ -r "$list" ] || { err "cannot read the list file: $list"; exit $EX_LIST; }

# patterns: one per line, list order, no repeat. owns: each kind's own pattern that the collector
# replaces, one per line, no repeat.
patterns=""
owns=""
lineno=0
while IFS= read -r l || [ -n "$l" ]; do
	lineno=$((lineno + 1))
	[ -n "$l" ] || continue
	tabs=0
	rest=$l
	while :; do
		case "$rest" in
			*"$TAB"*) rest=${rest#*"$TAB"}; tabs=$((tabs + 1)) ;;
			*) break ;;
		esac
	done
	f1=${l%%"$TAB"*}; rest=${l#*"$TAB"}
	f2=${rest%%"$TAB"*}; rest=${rest#*"$TAB"}
	f3=${rest%%"$TAB"*}; f4=${rest#*"$TAB"}
	if [ "$tabs" -ne 3 ] || [ -z "$f1" ] || [ -z "$f2" ] || [ -z "$f3" ] || [ -z "$f4" ]; then
		err "line $lineno of the list file does not have four tab-separated fields: $list"
		exit $EX_LIST
	fi
	own=""
	rest=$f3
	while :; do
		case "$rest" in
			*"<name>"*) own=$own${rest%%"<name>"*}*; rest=${rest#*"<name>"} ;;
			*) own=$own$rest; break ;;
		esac
	done
	pattern=$own
	case "$own" in
		"${COLLECTOR%%/*}/"*)
			segment=${own%/}
			segment=${segment##*/}
			# The collector's last segment is a glob, so it is left unquoted here.
			case "$segment" in
				${COLLECTOR##*/})
					pattern=$COLLECTOR
					case "$NL$owns" in
						*"$NL$own$NL"*) ;;
						*) owns=$owns$own$NL ;;
					esac
					;;
			esac
			;;
	esac
	case "$NL$patterns" in
		*"$NL$pattern$NL"*) ;;
		*) patterns=$patterns$pattern$NL ;;
	esac
done <"$list"
[ -n "$patterns" ] || { err "the list file has no line: $list"; exit $EX_LIST; }

# retired: each kind's own pattern that is not itself a pattern, one per line.
retired=""
rest=$owns
while [ -n "$rest" ]; do
	own=${rest%%"$NL"*}; rest=${rest#*"$NL"}
	case "$NL$patterns" in
		*"$NL$own$NL"*) ;;
		*) retired=$retired$own$NL ;;
	esac
done

# ── The file ─────────────────────────────────────────────────────────────────────────────
FILE="$root/.gitignore"
present=0
if [ -L "$FILE" ]; then
	err "not a regular file: $FILE"; exit $EX_FILE
elif [ -e "$FILE" ]; then
	[ -f "$FILE" ] || { err "not a regular file: $FILE"; exit $EX_FILE; }
	[ -r "$FILE" ] || { err "cannot read: $FILE"; exit $EX_FILE; }
	present=1
fi

# One pass: which patterns are held, where the blocks are, and their lines.
held=""          # patterns held by any line, one per line
held_first=""    # patterns held by a line of the first block, one per line
first_start=0    # first line of the first block; 0 when the file has no comment line
ranges=""        # "start end" of every block, one per line
removed=""       # "removed: <line>" for every block line
cuts=""          # "start end" apply cuts: the first block, then each retired line of a later block
dropped=""       # "removed: <line>" for every retired line of a block
total=0
if [ "$present" -eq 1 ]; then
	in_block=0
	block_start=0
	block_end=0
	blocks=0
	# close_block — records the block that ends at block_end.
	close_block() {
		ranges="$ranges$block_start $block_end$NL"
		if [ "$blocks" -eq 1 ]; then
			first_start=$block_start
			cuts="$cuts$block_start $block_end$NL"
		fi
		in_block=0
	}
	while IFS= read -r line || [ -n "$line" ]; do
		total=$((total + 1))
		is_pattern=0
		case "$NL$patterns" in
			*"$NL$line$NL"*)
				is_pattern=1
				case "$NL$held" in
					*"$NL$line$NL"*) ;;
					*) held=$held$line$NL ;;
				esac
				;;
		esac
		is_retired=0
		case "$NL$retired" in
			*"$NL$line$NL"*) is_retired=1 ;;
		esac
		if [ "$line" = "$COMMENT" ]; then
			[ "$in_block" -eq 0 ] || close_block
			blocks=$((blocks + 1))
			in_block=1; block_start=$total; block_end=$total
			removed="${removed}removed: $line$NL"
		elif [ "$in_block" -eq 1 ] && [ $((is_pattern + is_retired)) -gt 0 ]; then
			block_end=$total
			removed="${removed}removed: $line$NL"
			if [ "$is_retired" -eq 1 ]; then
				dropped="${dropped}removed: $line$NL"
				[ "$blocks" -eq 1 ] || cuts="$cuts$total $total$NL"
			elif [ "$blocks" -eq 1 ]; then
				case "$NL$held_first" in
					*"$NL$line$NL"*) ;;
					*) held_first=$held_first$line$NL ;;
				esac
			fi
		elif [ "$in_block" -eq 1 ]; then
			close_block
		fi
	done <"$FILE"
	[ "$in_block" -eq 0 ] || close_block
fi

# missing: the patterns no line holds. first_block: the patterns apply writes in the first block.
missing=""
first_block=""
rest=$patterns
while [ -n "$rest" ]; do
	p=${rest%%"$NL"*}; rest=${rest#*"$NL"}
	case "$NL$held" in
		*"$NL$p$NL"*)
			case "$NL$held_first" in
				*"$NL$p$NL"*) first_block=$first_block$p$NL ;;
			esac
			;;
		*) missing=$missing$p$NL; first_block=$first_block$p$NL ;;
	esac
done

# ends_open — the file is non-empty and its last byte is not a line break.
ends_open() {
	[ "$present" -eq 1 ] && [ -n "$(tail -c 1 "$FILE")" ]
}

# ── inspect ──────────────────────────────────────────────────────────────────────────────
if [ "$subcommand" = "inspect" ]; then
	if [ -z "$missing" ] && [ -z "$dropped" ]; then
		printf '%s\n' "block: complete"
	elif [ -n "$ranges" ]; then
		printf '%s\n' "block: partial"
	else
		printf '%s\n' "block: absent"
	fi
	committed=no
	if [ "$present" -eq 1 ] && command -v git >/dev/null 2>&1 \
		&& [ "$(GIT_OPTIONAL_LOCKS=0 git -C "$root" rev-parse --is-inside-work-tree 2>/dev/null)" = "true" ] \
		&& GIT_OPTIONAL_LOCKS=0 git -C "$root" ls-files --error-unmatch -- .gitignore >/dev/null 2>&1; then
		head_blob=$(GIT_OPTIONAL_LOCKS=0 git -C "$root" rev-parse -q --verify HEAD:./.gitignore 2>/dev/null)
		work_blob=$(GIT_OPTIONAL_LOCKS=0 git -C "$root" hash-object -- .gitignore 2>/dev/null)
		[ -n "$head_blob" ] && [ "$head_blob" = "$work_blob" ] && committed=yes
	fi
	printf '%s\n' "committed: $committed"
	exit $EX_OK
fi

# ── The write ────────────────────────────────────────────────────────────────────────────
tmp=""
trap '[ -z "$tmp" ] || rm -f "$tmp"' EXIT

# write_with <function> — the function's stdout replaces the file, through a temp file and a rename.
write_with() {
	if [ "$present" -eq 1 ]; then
		[ -w "$FILE" ] || { err "cannot write: $FILE"; exit $EX_FILE; }
	fi
	[ -w "$root" ] || { err "cannot write in the project root: $root"; exit $EX_FILE; }
	tmp="$root/.gitignore.personal-ignore.$$"
	{ [ ! -e "$tmp" ] && [ ! -L "$tmp" ] && (set -C; : >"$tmp") 2>/dev/null; } || { tmp=""; err "cannot create a temp file in: $root"; exit $EX_FILE; }
	if [ "$present" -eq 1 ]; then
		cp -p "$FILE" "$tmp" 2>/dev/null || { err "cannot copy the mode of: $FILE"; exit $EX_FILE; }
	fi
	"$1" >"$tmp" || { err "cannot write the temp file for: $FILE"; exit $EX_FILE; }
	mv -f "$tmp" "$FILE" 2>/dev/null || { err "cannot replace: $FILE"; exit $EX_FILE; }
	tmp=""
}

# ── apply ────────────────────────────────────────────────────────────────────────────────
append_text() {
	[ "$present" -eq 0 ] || cat "$FILE" || return 1
	! ends_open || printf '\n'
	printf '%s\n' "$COMMENT"
	printf '%s' "$missing"
}

# cut_text — the file without the "start end" line ranges in $cuts, which are in file order; the
# comment line and $first_block take the place of the range that starts at line $insert_at.
insert_at=0
cut_text() {
	next=1
	rest=$cuts
	while [ -n "$rest" ]; do
		r=${rest%%"$NL"*}; rest=${rest#*"$NL"}
		s=${r% *}; e=${r#* }
		if [ "$s" -gt "$next" ]; then
			tail -n "+$next" "$FILE" | head -n "$((s - next))" || return 1
		fi
		if [ "$s" -eq "$insert_at" ]; then
			printf '%s\n' "$COMMENT"
			printf '%s' "$first_block"
		fi
		next=$((e + 1))
	done
	[ "$next" -gt "$total" ] || tail -n "+$next" "$FILE" || return 1
}

if [ "$subcommand" = "apply" ]; then
	if [ -z "$missing" ] && [ -z "$dropped" ]; then
		printf '%s\n' "written: no"
		exit $EX_OK
	fi
	if [ "$first_start" -eq 0 ]; then
		write_with append_text
	else
		insert_at=$first_start
		write_with cut_text
	fi
	rest=$missing
	while [ -n "$rest" ]; do
		printf '%s\n' "added: ${rest%%"$NL"*}"
		rest=${rest#*"$NL"}
	done
	printf '%s' "$dropped"
	printf '%s\n' "written: yes"
	exit $EX_OK
fi

# ── remove ───────────────────────────────────────────────────────────────────────────────
if [ -n "$ranges" ]; then
	cuts=$ranges
	write_with cut_text
	printf '%s' "$removed"
	printf '%s\n' "written: yes"
else
	printf '%s\n' "written: no"
fi
exit $EX_OK
