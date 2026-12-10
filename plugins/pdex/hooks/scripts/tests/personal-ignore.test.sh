#!/bin/sh
# skills/init/scripts/personal-ignore.sh — the block of personal-scope patterns in .gitignore.
#
# What this file pins:
#   * THE LIST DRIVES THE PATTERNS. Expected patterns are read from the real list file here; a sixth
#     list line given through PDEX_SCOPE_FILES lands in the block with no code change.
#   * BYTES OUTSIDE THE BLOCK ARE KEPT. Every write is compared byte for byte with an expected file.
#   * A NO-OP DOES NOT WRITE. inspect, an apply with nothing missing, a remove with no comment line
#     and every refusal keep the file's bytes, its modification time and the folder listing.
#   * APPLY THEN REMOVE RESTORES the file, for the cases --help names.
#   * committed: is read from a throwaway repository inside the temp dir.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGIN=$(cd "$TESTS_DIR/../../.." && pwd)   # plugins/pdex
SCRIPT="$PLUGIN/skills/init/scripts/personal-ignore.sh"
LIST="$PLUGIN/skills/init/scripts/scope-files.tsv"

T=$(mktemp -d "${TMPDIR:-/tmp}/personal-ignore-test.XXXXXX") || exit 1
trap 'rm -rf "$T"' EXIT HUP INT TERM
T=$(cd "$T" && pwd -P)
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset PDEX_SCOPE_FILES

COMMENT='# pdex, personal scope'
# The patterns, one per line, from the real list: third field, <name> as *.
PATTERNS=$(cut -f3 "$LIST" | sed 's/<name>/*/g')
TEXT_PATTERN=$(awk -F "\t" '$1 == "text" { print $3 }' "$LIST")
NL='
'
P1=$(printf '%s\n' "$PATTERNS" | sed -n 1p)
P2=$(printf '%s\n' "$PATTERNS" | sed -n 2p)
LAST=$(printf '%s\n' "$PATTERNS" | sed -n '$p')
[ "$(printf '%s\n' "$PATTERNS" | wc -l)" -ge 3 ] && [ -n "$TEXT_PATTERN" ] && [ "$TEXT_PATTERN" != "$P1" ] && [ "$TEXT_PATTERN" != "$P2" ]
LIST_OK=$?

# except <pattern>... — the patterns, in list order, without the ones given.
except() {
	printf '%s\n' "$PATTERNS" | while IFS= read -r ex_p; do
		ex_keep=1
		for ex_a in "$@"; do [ "$ex_p" != "$ex_a" ] || ex_keep=0; done
		[ "$ex_keep" -eq 0 ] || printf '%s\n' "$ex_p"
	done
}

OUT=""
ERR=""
STATUS=0
run() {
	sh "$SCRIPT" "$@" >"$T/.stdout" 2>"$T/.stderr"
	STATUS=$?
	OUT=$(cat "$T/.stdout")
	ERR=$(cat "$T/.stderr")
}
run_list() {
	rl_list=$1
	shift
	PDEX_SCOPE_FILES=$rl_list sh "$SCRIPT" "$@" >"$T/.stdout" 2>"$T/.stderr"
	STATUS=$?
	OUT=$(cat "$T/.stdout")
	ERR=$(cat "$T/.stderr")
}

record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "${3:-}" ] && echo "  $3"
	fi
}

record "the real list gives three patterns or more, the text kind's neither of the first two" $LIST_OK

# same_bytes <label> <expected-file> <actual-file>
same_bytes() {
	cmp -s "$2" "$3"
	record "$1" $? "expected: $(od -c "$2" 2>&1 | head -5) | actual: $(od -c "$3" 2>&1 | head -5)"
}

# fresh <name> — a new, empty project folder with its own name; prints its path.
fresh() {
	fresh_dir=$(mktemp -d "$T/$1.XXXXXX") || exit 1
	printf '%s' "$fresh_dir"
}

# freeze <dir> — snapshot the folder: listing, the .gitignore's bytes, an old mtime and a reference.
freeze() {
	ls -a "$1" >"$T/.listing"
	if [ -f "$1/.gitignore" ]; then
		cp "$1/.gitignore" "$T/.bytes"
		touch -t 200001010000 "$1/.gitignore"
	fi
	touch -t 200001020000 "$T/.ref"
}
# unchanged <label> <dir> — the folder and its .gitignore are as freeze left them.
unchanged() {
	ls -a "$2" >"$T/.listing2"
	cmp -s "$T/.listing" "$T/.listing2"
	record "$1: folder listing unchanged" $? "$(diff "$T/.listing" "$T/.listing2")"
	if [ -f "$2/.gitignore" ] && [ ! -L "$2/.gitignore" ]; then
		same_bytes "$1: bytes unchanged" "$T/.bytes" "$2/.gitignore"
		check "" "$(find "$2/.gitignore" -newer "$T/.ref")" "$1: modification time unchanged"
	fi
}

# refused <label> <exit> — one stderr line, nothing on stdout.
refused() {
	check "$2" "$STATUS" "$1: exit code (stderr: $ERR)"
	check "" "$OUT" "$1: nothing on stdout"
	check "1" "$(printf '%s\n' "$ERR" | wc -l | LC_ALL=C tr -d ' ')" "$1: one stderr line"
	check_contains "personal-ignore.sh: " "$ERR" "$1: stderr names the script"
}

block_of() {   # the comment line and every pattern, as file bytes
	printf '%s\n' "$COMMENT"
	printf '%s\n' "$PATTERNS"
}
added_lines() {   # the apply output for the patterns on stdin
	sed 's/^/added: /'
	printf 'written: yes'
}

# ── apply on an absent file ───────────────────────────────────────────────────────────
d=$(fresh absent)
run apply --project-root "$d"
check "0" "$STATUS" "absent: apply exits 0 ($ERR)"
check "$(except | added_lines)" "$OUT" "absent: apply prints each pattern and written: yes"
block_of >"$T/.expect"
same_bytes "absent: apply creates the comment line and every pattern" "$T/.expect" "$d/.gitignore"

# a second apply: nothing written
freeze "$d"
run apply --project-root "$d"
check "0" "$STATUS" "complete: second apply exits 0"
check "written: no" "$OUT" "complete: second apply prints written: no"
unchanged "complete: second apply" "$d"

# remove on the created file leaves it, empty
run remove --project-root "$d"
check "0" "$STATUS" "absent: remove exits 0"
[ -f "$d/.gitignore" ] && [ ! -s "$d/.gitignore" ]
record "absent: remove leaves an empty file, not no file" $?
check_contains "removed: $COMMENT" "$OUT" "remove prints the comment line"
check_contains "removed: $LAST" "$OUT" "remove prints the last pattern line"
check_contains "written: yes" "$OUT" "remove closes with written: yes"

# ── unrelated lines, then the round trip ──────────────────────────────────────────────
d=$(fresh unrelated)
printf 'node_modules\n# mine\n\n  dist/  \n\\#x\n' >"$d/.gitignore"
cp "$d/.gitignore" "$T/.before"
run apply --project-root "$d"
{ cat "$T/.before"; block_of; } >"$T/.expect"
same_bytes "unrelated: lines kept in order, block appended" "$T/.expect" "$d/.gitignore"
run remove --project-root "$d"
same_bytes "unrelated: apply then remove restores the bytes" "$T/.before" "$d/.gitignore"
freeze "$d"
run remove --project-root "$d"
check "written: no" "$OUT" "remove with no comment line prints written: no"
unchanged "remove with no comment line" "$d"

# an empty file
d=$(fresh empty)
: >"$d/.gitignore"
run apply --project-root "$d"
block_of >"$T/.expect"
same_bytes "empty: apply writes the block with no empty line" "$T/.expect" "$d/.gitignore"
run remove --project-root "$d"
[ -f "$d/.gitignore" ] && [ ! -s "$d/.gitignore" ]
record "empty: apply then remove restores the empty file" $?

# the mode is kept
d=$(fresh mode)
printf 'a\n' >"$d/.gitignore"
chmod 600 "$d/.gitignore"
inode=$(ls -i "$d/.gitignore" | awk '{ print $1 }')
run apply --project-root "$d"
[ "$inode" != "$(ls -i "$d/.gitignore" | awk '{ print $1 }')" ]
record "apply replaces the file by a rename, not in place" $?
check "-rw-------" "$(ls -l "$d/.gitignore" | cut -c1-10)" "apply keeps the file's mode"
run remove --project-root "$d"
check "-rw-------" "$(ls -l "$d/.gitignore" | cut -c1-10)" "remove keeps the file's mode"

# ── a partial block ───────────────────────────────────────────────────────────────────
d=$(fresh partial)
printf 'top\n%s\n%s\n%s\nother\n' "$COMMENT" "$P1" "$TEXT_PATTERN" >"$d/.gitignore"
freeze "$d"
run inspect --project-root "$d"
check "block: partial${NL}committed: no" "$OUT" "partial: inspect reports partial"
unchanged "partial: inspect" "$d"
run apply --project-root "$d"
check "$(except "$P1" "$TEXT_PATTERN" | added_lines)" "$OUT" "partial: apply adds exactly the missing patterns"
{ printf 'top\n%s\n%s\n%s\n' "$COMMENT" "$P1" "$TEXT_PATTERN"; except "$P1" "$TEXT_PATTERN"; printf 'other\n'; } >"$T/.expect"
same_bytes "partial: the missing patterns go directly after the block" "$T/.expect" "$d/.gitignore"

# a block that ends the file with no final line break
d=$(fresh openblock)
printf '%s\n%s' "$COMMENT" "$P1" >"$d/.gitignore"
run apply --project-root "$d"
block_of >"$T/.expect"
same_bytes "open block: a line break, then the missing patterns" "$T/.expect" "$d/.gitignore"

# ── a pattern held by hand before apply ───────────────────────────────────────────────
d=$(fresh byhand)
printf 'a\n%s\nb\n' "$TEXT_PATTERN" >"$d/.gitignore"
cp "$d/.gitignore" "$T/.before"
run apply --project-root "$d"
check "$(except "$TEXT_PATTERN" | added_lines)" "$OUT" "by hand: apply does not add the held pattern"
check "1" "$(grep -cxF -- "$TEXT_PATTERN" "$d/.gitignore")" "by hand: the pattern is in the file once"
run remove --project-root "$d"
check_absent "removed: $TEXT_PATTERN" "$OUT" "by hand: remove does not delete the line outside the block"
check_contains "removed: $COMMENT" "$OUT" "by hand: remove deletes the comment line"
same_bytes "by hand: apply then remove restores the bytes, the line kept" "$T/.before" "$d/.gitignore"

# ── no final line break ───────────────────────────────────────────────────────────────
d=$(fresh open)
printf 'a\nb' >"$d/.gitignore"
run apply --project-root "$d"
{ printf 'a\nb\n'; block_of; } >"$T/.expect"
same_bytes "open: apply adds one line break before the block" "$T/.expect" "$d/.gitignore"
run remove --project-root "$d"
printf 'a\nb\n' >"$T/.expect"
same_bytes "open: remove keeps the line break apply added" "$T/.expect" "$d/.gitignore"

# ── two comment lines ─────────────────────────────────────────────────────────────────
d=$(fresh two)
printf '%s\n%s\nx\n%s\n%s\n' "$COMMENT" "$P1" "$COMMENT" "$P2" >"$d/.gitignore"
run apply --project-root "$d"
{ printf '%s\n%s\n' "$COMMENT" "$P1"; except "$P1" "$P2"; printf 'x\n%s\n%s\n' "$COMMENT" "$P2"; } >"$T/.expect"
same_bytes "two blocks: apply fills the first" "$T/.expect" "$d/.gitignore"
run remove --project-root "$d"
printf 'x\n' >"$T/.expect"
same_bytes "two blocks: remove deletes both" "$T/.expect" "$d/.gitignore"

# ── a sixth list line ─────────────────────────────────────────────────────────────────
SIX="$T/six.tsv"
cp "$LIST" "$SIX"
printf 'extra\tx/<name>.y\tx/<name>-<name>.z\tcopy\n' >>"$SIX"
d=$(fresh six)
run apply --project-root "$d"
freeze "$d"
run_list "$SIX" inspect --project-root "$d"
check "block: partial${NL}committed: no" "$OUT" "six: a five-line block is partial for the six-line list"
unchanged "six: inspect" "$d"
run_list "$SIX" apply --project-root "$d"
check "$(printf '%s\n' 'x/*-*.z' | added_lines)" "$OUT" "six: apply adds the sixth pattern, every <name> as *"
{ block_of; printf '%s\n' 'x/*-*.z'; } >"$T/.expect"
same_bytes "six: the sixth pattern lands in the block" "$T/.expect" "$d/.gitignore"

# ── inspect ───────────────────────────────────────────────────────────────────────────
d=$(fresh insp)
run inspect --project-root "$d"
check "block: absent${NL}committed: no" "$OUT" "inspect: a missing file is absent"
check "" "$(ls -A "$d")" "inspect: a missing file is not created"
printf 'a\n' >"$d/.gitignore"
freeze "$d"
run inspect --project-root "$d"
check "block: absent${NL}committed: no" "$OUT" "inspect: unrelated lines are absent"
unchanged "inspect absent" "$d"
{ printf 'z\n'; printf '%s\n' "$PATTERNS"; } >"$d/.gitignore"
freeze "$d"
run inspect --project-root "$d"
check "block: complete${NL}committed: no" "$OUT" "inspect: every pattern held by hand, no comment line, is complete"
unchanged "inspect complete by hand" "$d"
{ printf '%s\n%s\n' "$P1" "$P2"; printf '%s\n' "$COMMENT"; except "$P1" "$P2"; } >"$d/.gitignore"
run inspect --project-root "$d"
check "block: complete${NL}committed: no" "$OUT" "inspect: patterns held in and outside the block are complete"
printf '%s\n' "$PATTERNS" | sed 's/$/ /' >"$d/.gitignore"
run inspect --project-root "$d"
check "block: absent${NL}committed: no" "$OUT" "inspect: a line with a trailing blank holds nothing"

# ── committed: ────────────────────────────────────────────────────────────────────────
if command -v git >/dev/null 2>&1; then
	r=$(fresh repo)
	git init -q "$r"
	git -C "$r" config user.name test
	git -C "$r" config user.email test@example.invalid
	run apply --project-root "$r"
	run inspect --project-root "$r"
	check "committed: no" "$(printf '%s\n' "$OUT" | sed -n 2p)" "committed: no commit yet"
	git -C "$r" add .gitignore
	git -C "$r" commit -q -m one
	freeze "$r"
	run inspect --project-root "$r"
	check "block: complete${NL}committed: yes" "$OUT" "committed: yes after the commit"
	unchanged "inspect in a repository" "$r"
	mkdir "$r/sub"
	run inspect --project-root "$r/sub"
	check "block: absent${NL}committed: no" "$OUT" "committed: no for a subfolder with no .gitignore"
	mkdir "$T/nogit"
	PATH="$T/nogit" /bin/sh "$SCRIPT" inspect --project-root "$r" >"$T/.stdout" 2>"$T/.stderr"
	check "committed: no" "$(sed -n 2p "$T/.stdout")" "committed: no with git not on PATH"
	printf 'more\n' >>"$r/.gitignore"
	run inspect --project-root "$r"
	check "committed: no" "$(printf '%s\n' "$OUT" | sed -n 2p)" "committed: no when changed"
	git -C "$r" add .gitignore
	run inspect --project-root "$r"
	check "committed: no" "$(printf '%s\n' "$OUT" | sed -n 2p)" "committed: no when staged, not committed"
	git -C "$r" rm -q --cached .gitignore
	run inspect --project-root "$r"
	check "committed: no" "$(printf '%s\n' "$OUT" | sed -n 2p)" "committed: no when untracked"
	git -C "$r" checkout -q -- . 2>/dev/null
	cp "$r/.gitignore" "$T/norepo.gitignore"
	d=$(fresh norepo)
	cp "$T/norepo.gitignore" "$d/.gitignore"
	run inspect --project-root "$d"
	check "committed: no" "$(printf '%s\n' "$OUT" | sed -n 2p)" "committed: no outside a repository"
else
	fail=$((fail + 1))
	echo "FAIL: git is not on PATH; the committed: cases did not run"
fi

# ── refusals ──────────────────────────────────────────────────────────────────────────
d=$(fresh dir)
mkdir "$d/.gitignore"
for sub in inspect apply remove; do
	freeze "$d"
	run "$sub" --project-root "$d"
	refused "a .gitignore that is a directory ($sub)" 5
	unchanged "a .gitignore that is a directory ($sub)" "$d"
done

d=$(fresh link)
printf 'a\n' >"$T/target"
ln -s "$T/target" "$d/.gitignore"
freeze "$d"
run apply --project-root "$d"
refused "a .gitignore that is a symbolic link" 5
unchanged "a .gitignore that is a symbolic link" "$d"

if [ "$(id -u)" != "0" ]; then
	d=$(fresh unread)
	printf 'a\n' >"$d/.gitignore"
	chmod 000 "$d/.gitignore"
	run inspect --project-root "$d"
	refused "an unreadable .gitignore" 5
	chmod 444 "$d/.gitignore"
	freeze "$d"
	run apply --project-root "$d"
	refused "a read-only .gitignore with a write due" 5
	unchanged "a read-only .gitignore" "$d"
	chmod 644 "$d/.gitignore"
fi

THREE="$T/three.tsv"
cp "$LIST" "$THREE"
printf 'bad\tone\ttwo\n' >>"$THREE"
d=$(fresh three)
printf 'a\n' >"$d/.gitignore"
for sub in inspect apply remove; do
	freeze "$d"
	run_list "$THREE" "$sub" --project-root "$d"
	refused "a list line with three fields ($sub)" 3
	unchanged "a list line with three fields ($sub)" "$d"
done
EMPTYF="$T/emptyfield.tsv"
printf 'k\ta\t\tcopy\n' >"$EMPTYF"
run_list "$EMPTYF" apply --project-root "$d"
refused "a list line with an empty third field" 3
run_list "$T/no-such.tsv" apply --project-root "$d"
refused "a missing list file" 3
unchanged "a missing list file" "$d"

d=$(fresh usage)
printf 'a\n' >"$d/.gitignore"
printf 'x\n' >"$T/plainfile"
# usage_case <argument>... — a refused call that changes nothing; the arguments are passed as given.
usage_case() {
	freeze "$d"
	run "$@"
	refused "usage: '$*'" 2
	unchanged "usage: '$*'" "$d"
}
usage_case
usage_case frobnicate --project-root "$d"
usage_case apply --bogus --project-root "$d"
usage_case apply
usage_case apply --project-root
usage_case apply --project-root "$T/plainfile"
usage_case apply --project-root "$T/nowhere"
usage_case apply remove --project-root "$d"
usage_case apply --project-root "$d" --project-root "$d"

# a project root and a list path that hold a line break
d=$(fresh linebreak)
brk="$d/br${NL}oken"
mkdir "$brk"
printf 'a\n' >"$brk/.gitignore"
for sub in inspect apply remove; do
	freeze "$brk"
	run "$sub" --project-root "$brk"
	refused "a project root with a line break ($sub)" 2
	unchanged "a project root with a line break ($sub)" "$brk"
done
BRKLIST="$d/li${NL}st.tsv"
cp "$LIST" "$BRKLIST"
mkdir "$d/proj"
printf 'a\n' >"$d/proj/.gitignore"
for sub in inspect apply remove; do
	freeze "$d/proj"
	run_list "$BRKLIST" "$sub" --project-root "$d/proj"
	refused "a list path with a line break ($sub)" 2
	unchanged "a list path with a line break ($sub)" "$d/proj"
done

# every pattern held by hand, no comment line: apply writes nothing and adds no comment line
d=$(fresh allbyhand)
{ printf 'z\n'; printf '%s\n' "$PATTERNS"; } >"$d/.gitignore"
freeze "$d"
run apply --project-root "$d"
check "0" "$STATUS" "all by hand: apply exits 0"
check "written: no" "$OUT" "all by hand: apply prints written: no"
unchanged "all by hand: apply" "$d"
check "0" "$(grep -cxF -- "$COMMENT" "$d/.gitignore")" "all by hand: apply adds no comment line"

# the temp file is made in the project root: a missing TMPDIR does not matter
d=$(fresh tmpdir)
printf 'a\n' >"$d/.gitignore"
TMPDIR="$T/no-such-tmpdir" sh "$SCRIPT" apply --project-root "$d" >"$T/.stdout" 2>"$T/.stderr"
check "0" "$?" "temp in the project root: apply succeeds with TMPDIR naming no folder ($(cat "$T/.stderr"))"
check "written: yes" "$(tail -n 1 "$T/.stdout")" "temp in the project root: apply wrote"
check ".gitignore" "$(ls -A "$d")" "temp in the project root: no temp file is left"

# A link to /dev/null planted at the temp name is refused; exec keeps the pid it names.
for state in present absent; do
	d=$(fresh "plant-$state")
	[ "$state" = absent ] || { printf 'a\n' >"$d/.gitignore"; cp "$d/.gitignore" "$T/.plant-bytes"; }
	sh -c 'ln -s /dev/null "$1/.gitignore.personal-ignore.$$"; exec sh "$0" apply --project-root "$1"' \
		"$SCRIPT" "$d" >"$T/.stdout" 2>"$T/.stderr"
	check "5" "$?" "a link at the temp name ($state): apply exits 5"
	check_contains "cannot create a temp file" "$(cat "$T/.stderr")" "a link at the temp name ($state): the temp file is the refusal"
	check "no" "$([ -L "$d/.gitignore" ] && echo yes || echo no)" "a link at the temp name ($state): .gitignore is not a link"
	if [ "$state" = absent ]; then
		check "no" "$([ -e "$d/.gitignore" ] && echo yes || echo no)" "a link at the temp name ($state): no .gitignore is created"
	else
		same_bytes "a link at the temp name ($state): bytes unchanged" "$T/.plant-bytes" "$d/.gitignore"
	fi
done

# a list line with five fields, an empty line in the list, an unreadable list
FIVE="$T/five.tsv"
cp "$LIST" "$FIVE"
printf 'bad\tone\ttwo\tthree\tfour\n' >>"$FIVE"
d=$(fresh five)
printf 'a\n' >"$d/.gitignore"
for sub in inspect apply remove; do
	freeze "$d"
	run_list "$FIVE" "$sub" --project-root "$d"
	refused "a list line with five fields ($sub)" 3
	unchanged "a list line with five fields ($sub)" "$d"
done
BLANK="$T/blank.tsv"
{ printf '\n'; sed -n 1p "$LIST"; printf '\n\n'; sed -n '2,$p' "$LIST"; printf '\n'; } >"$BLANK"
d=$(fresh blank)
run_list "$BLANK" apply --project-root "$d"
check "0" "$STATUS" "empty list lines: apply exits 0 ($ERR)"
block_of >"$T/.expect"
same_bytes "empty list lines: skipped, the block is the same" "$T/.expect" "$d/.gitignore"
if [ "$(id -u)" != "0" ]; then
	UNREAD="$T/unreadable.tsv"
	cp "$LIST" "$UNREAD"
	chmod 000 "$UNREAD"
	d=$(fresh unreadlist)
	printf 'a\n' >"$d/.gitignore"
	freeze "$d"
	run_list "$UNREAD" apply --project-root "$d"
	refused "an unreadable list file" 3
	check_contains "cannot read the list file" "$ERR" "an unreadable list file: stderr says it cannot be read"
	unchanged "an unreadable list file" "$d"
	chmod 644 "$UNREAD"
fi

# a staged .gitignore in a repository with no commit
if command -v git >/dev/null 2>&1; then
	r=$(fresh staged)
	git init -q "$r"
	printf 'a\n' >"$r/.gitignore"
	git -C "$r" add .gitignore
	run inspect --project-root "$r"
	check "committed: no" "$(printf '%s\n' "$OUT" | sed -n 2p)" "committed: no when staged in a repository with no commit"
fi

run --help
check "0" "$STATUS" "--help exits 0"
check_contains "Exit | Meaning" "$OUT" "--help holds the exit table"
check_contains "Limits:" "$OUT" "--help states the limits"

# ── the source names no personal file ─────────────────────────────────────────────────
! grep -qF -- '.local.' "$SCRIPT"
record "personal-ignore.sh does not hold the text .local." $? "$(grep -nF -- '.local.' "$SCRIPT")"

require_min_assertions 150
report_and_exit
