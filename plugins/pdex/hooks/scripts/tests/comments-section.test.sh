#!/bin/sh
# Regression tests for skills/comment-audit/scripts/comments-section.sh — tells a text file's
# comments section (default, agentic, edited, absent, multiple) against the plugin's text of each
# mode read from review/references/comment-style.md, and replaces it under --write.
# Run directly: sh hooks/scripts/tests/comments-section.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

PLUGIN="$(cd ../../.. && pwd)"
SCRIPT="$PLUGIN/skills/comment-audit/scripts/comments-section.sh"
RULE="$PLUGIN/skills/review/references/comment-style.md"
T=$(mktemp -d "${TMPDIR:-/tmp}/comments-section-test.XXXXXX") || exit 1
trap 'rm -rf "$T"' EXIT
CR=$(printf '\r')

# run_script <arg>… — from the scratch folder, with TMPDIR pointed into it.
run_script() {
	OUT=$(cd "$T/p" && TMPDIR="$T/tmp" sh "$SCRIPT" "$@" 2>"$T/.err")
	RC=$?
	ERR=$(cat "$T/.err")
	rm -f "$T/.err"
}
mkdir "$T/p" "$T/tmp"

# slice <heading> <out> — what init appends: the heading's line up to, not including, the next
# line that starts with "## ", trailing blank line included.
slice() {
	H="$1" awk 'on && /^## / { exit } $0 == ENVIRON["H"] { on = 1 } on' "$RULE" >"$2"
}
slice "## Comments" "$T/def.slice"
slice "## Agentic comments" "$T/age.slice"
# The same without its trailing empty lines.
sed -e :a -e '/^\n*$/{$d;N;ba' -e '}' "$T/def.slice" >"$T/def.core"
sed -e :a -e '/^\n*$/{$d;N;ba' -e '}' "$T/age.slice" >"$T/age.core"
check 1 "$(tail -n 1 "$T/def.slice" | grep -c '^$')" "fixture: the default slice ends with an empty line"
check 0 "$(tail -n 1 "$T/def.core" | grep -c '^$')" "fixture: the default core does not"
check 1 "$(grep -c '^## ' "$T/age.core")" "fixture: the agentic core holds one heading"

printf '# Project\n\nOwn text.\n\n' >"$T/head.txt"
printf '## Next\n\nMore own text.\n' >"$T/next.txt"

# compose <out> <part>… — the parts' bytes in order.
compose() { o=$1; shift; cat "$@" >"$o"; }

# check_state <expected> <file name in p> <label>
check_state() {
	run_script --check "$2"
	check 0 "$RC" "$3: exits 0"
	check "section: $1" "$OUT" "$3: section: $1"
	check "" "$ERR" "$3: stderr is empty"
}

# ── --check: the plugin's text of each mode ─────────────────────────────────────────────
for m in def age; do
	[ $m = def ] && state=default || state=agentic
	compose "$T/p/a.md" "$T/head.txt" "$T/$m.slice"
	check_state $state a.md "$state, at end of file as init appends it"
	compose "$T/p/a.md" "$T/head.txt" "$T/$m.core"
	check_state $state a.md "$state, at end of file with no trailing blank line"
	{ cat "$T/head.txt" "$T/$m.core"; printf '\n\n\n'; } >"$T/p/a.md"
	check_state $state a.md "$state, at end of file with three trailing blank lines"
	compose "$T/p/a.md" "$T/head.txt" "$T/$m.slice" "$T/next.txt"
	check_state $state a.md "$state, before another heading"
	compose "$T/p/a.md" "$T/head.txt" "$T/$m.core" "$T/next.txt"
	check_state $state a.md "$state, directly before another heading"
	{ cat "$T/head.txt" "$T/$m.slice"; printf '# Top\n'; } >"$T/p/a.md"
	check_state $state a.md "$state, before a top-level heading"
	compose "$T/p/a.md" "$T/$m.slice"
	check_state $state a.md "$state, as the whole file"

	# One changed byte inside: the first " the " below the heading becomes " thE ".
	awk 'NR > 1 && !done && / the / { sub(/ the /, " thE "); done = 1 } 1' "$T/$m.slice" >"$T/$m.byte"
	check 1 "$(cmp "$T/$m.slice" "$T/$m.byte" 2>/dev/null | grep -c differ)" "fixture: $state with one changed byte differs"
	check "$(wc -c <"$T/$m.slice")" "$(wc -c <"$T/$m.byte")" "fixture: $state with one changed byte keeps its length"
	compose "$T/p/a.md" "$T/head.txt" "$T/$m.byte"
	check_state edited a.md "$state with one changed byte inside"
	compose "$T/p/a.md" "$T/head.txt" "$T/$m.byte" "$T/next.txt"
	check_state edited a.md "$state with one changed byte inside, before another heading"
	{ cat "$T/head.txt" "$T/$m.byte"; printf '\n\n'; } >"$T/p/a.md"
	check_state edited a.md "$state with one changed byte inside, trailing blank lines"

	# CRLF is never equal.
	sed "2,\$s/\$/$CR/" "$T/$m.slice" >"$T/$m.crlf-body"
	compose "$T/p/a.md" "$T/head.txt" "$T/$m.crlf-body"
	check_state edited a.md "$state with CRLF line ends below the heading"
	sed "2,\$s/\$/$CR/" "$T/$m.core" >"$T/$m.crlf-core"
	compose "$T/p/a.md" "$T/head.txt" "$T/$m.crlf-core"
	check_state edited a.md "$state with CRLF line ends below the heading, at end of file with no blank line"
	sed "s/\$/$CR/" "$T/$m.slice" >"$T/p/a.md"
	check_state absent a.md "$state with CRLF on every line, the heading included"
	{ cat "$T/head.txt" "$T/$m.core"; printf '%s\n' "$CR"; } >"$T/p/a.md"
	check_state edited a.md "$state followed by a line holding only a carriage return"
	{ cat "$T/head.txt"; head -c "$(($(wc -c <"$T/$m.core") - 1))" "$T/$m.core"; } >"$T/p/a.md"
	check_state edited a.md "$state whose last line has no newline at end of file"
done

# ── --check: absent, multiple, fences ───────────────────────────────────────────────────
cp "$T/head.txt" "$T/p/a.md"
check_state absent a.md "a file with no section"
# No file prints the same line as a file without a section; one stderr line tells the two apart.
run_script --check missing.md
check 0 "$RC" "no file: exits 0"
check "section: absent" "$OUT" "no file: section: absent"
check "comments-section.sh: the file does not exist: ./missing.md" "$ERR" "no file: one stderr line says the file does not exist"
printf '### Comments\n\n## Comments \n\n## comments\n' >"$T/p/a.md"
check_state absent a.md "headings that are not exactly a section's"
compose "$T/p/a.md" "$T/head.txt" "$T/def.slice" "$T/age.slice"
check_state multiple a.md "both sections"
compose "$T/p/a.md" "$T/def.slice" "$T/next.txt" "$T/def.slice"
check_state multiple a.md "the default section twice"
compose "$T/p/a.md" "$T/head.txt" "$T/def.slice" "$T/next.txt"
printf '## Comments\n' >>"$T/p/a.md"
check_state multiple a.md "a second heading with no body"

# A plugin copy whose default text holds a fenced "# " line: the section runs through the fence.
FORK="$T/fork"
mkdir -p "$FORK/skills/comment-audit/scripts" "$FORK/skills/review/references"
cp "$SCRIPT" "$FORK/skills/comment-audit/scripts/"
FSCRIPT="$FORK/skills/comment-audit/scripts/comments-section.sh"
printf '# Comment style\n\n## Comments\n\nRule.\n\n```\n# not a heading\n```\n\n~~~~\n# nor this\n~~~\n# nor this\n~~~~\n\nEnd.\n\n## Agentic comments\n\nwhy rule.\n\n## Reviewing against it\n' \
	>"$FORK/skills/review/references/comment-style.md"
run_fork() {
	OUT=$(cd "$T/p" && TMPDIR="$T/tmp" sh "$FSCRIPT" "$@" 2>"$T/.err")
	RC=$?
	ERR=$(cat "$T/.err")
	rm -f "$T/.err"
}
printf '## Comments\n\nRule.\n\n```\n# not a heading\n```\n\n~~~~\n# nor this\n~~~\n# nor this\n~~~~\n\nEnd.\n\n# Next\n' >"$T/p/f.md"
run_fork --check f.md
check "section: default" "$OUT" "a heading inside a fenced block is no section end"

# A section heading inside a fenced block starts no section.
printf 'intro\n\n```\n## Comments\nexample text\n```\n\nafter fence\n\n## Next\nkeep\n' >"$T/p/fx.md"
cp "$T/p/fx.md" "$T/before"
check_state absent fx.md "a section heading only inside a fenced block"
run_script --write default fx.md --force
check 3 "$RC" "a section heading only inside a fenced block, --write --force: exits 3"
check "refused: absent" "$OUT" "a section heading only inside a fenced block, --write --force: refused: absent"
cmp -s "$T/before" "$T/p/fx.md"
check 0 $? "a section heading only inside a fenced block, --write --force: the file is unchanged"
{ cat "$T/head.txt"; printf '~~~\n## Agentic comments\n~~~\n\n'; cat "$T/def.slice"; } >"$T/p/fx.md"
check_state default fx.md "a fenced agentic heading before the default section"
# Fence lines that end in a carriage return open and close a fenced block.
{ cat "$T/head.txt"; printf '```%s\n## Comments\n```%s\n\n' "$CR" "$CR"; cat "$T/def.slice"; } >"$T/p/fx.md"
check_state default fx.md "a fenced default heading between fence lines ending in a carriage return"
{ cat "$T/head.txt"; printf '```npm test``` runs tests.\n\n'; cat "$T/def.slice"; } >"$T/p/fx.md"
check_state default fx.md "a line holding a backtick after its opening backticks opens no fenced block"
{ cat "$T/head.txt"; printf '```npm test``` runs tests.\n\n```\n## Comments\n```\n\n'; cat "$T/def.slice"; } >"$T/p/fx.md"
check_state default fx.md "a fenced block after an inline-backtick line still hides its heading"

# ── the rule file ───────────────────────────────────────────────────────────────────────
compose "$T/p/a.md" "$T/def.slice"
printf '# Comment style\n\n## Comments\n\nRule.\n' >"$FORK/skills/review/references/comment-style.md"
run_fork --check a.md
check 4 "$RC" "a rule file with no agentic heading: exits 4"
check "" "$OUT" "a rule file with no agentic heading: stdout is empty"
check_contains "## Agentic comments" "$ERR" "a rule file with no agentic heading: stderr names it"
printf '# Comment style\n\n## Agentic comments\n\nwhy.\n' >"$FORK/skills/review/references/comment-style.md"
run_fork --write default a.md
check 4 "$RC" "a rule file with no default heading: --write exits 4"
check_contains "## Comments" "$ERR" "a rule file with no default heading: stderr names it"
rm "$FORK/skills/review/references/comment-style.md"
run_fork --check a.md
check 4 "$RC" "a missing rule file: exits 4"
check "" "$OUT" "a missing rule file: stdout is empty"
check_contains "comment-style.md" "$ERR" "a missing rule file: stderr names it"
cmp -s "$T/def.slice" "$T/p/a.md"
check 0 $? "a missing rule file: the target is unchanged"

# ── --write ─────────────────────────────────────────────────────────────────────────────
# Bytes outside the section: a CRLF line before it, a fenced block and a last line with no newline after it.
printf 'Intro\r\n\n' >"$T/pre.txt"
printf '\n\n## Next\n\n```\n## inside\n```\ntail with no newline' >"$T/post.txt"

for pair in "def age default agentic" "age def agentic default"; do
	set -- $pair
	compose "$T/p/w.md" "$T/pre.txt" "$T/$1.core" "$T/post.txt"
	run_script --write "$4" w.md
	check 0 "$RC" "$3 to $4: exits 0"
	check "written: $4" "$OUT" "$3 to $4: written: $4"
	compose "$T/want" "$T/pre.txt" "$T/$2.core" "$T/post.txt"
	cmp -s "$T/want" "$T/p/w.md"
	check 0 $? "$3 to $4: the section is replaced and every other byte is unchanged"
	check_state "$4" w.md "$3 to $4: the result"
	run_script --write "$4" w.md
	check 0 "$RC" "$3 to $4, again: exits 0"
	check "unchanged: $4" "$OUT" "$3 to $4, again: unchanged: $4"
	cmp -s "$T/want" "$T/p/w.md"
	check 0 $? "$3 to $4, again: nothing is written"
	run_script --write "$4" w.md --force
	check "unchanged: $4" "$OUT" "$3 to $4, again with --force: unchanged: $4"
done

# As init appends it, at end of file: the trailing blank line stays.
compose "$T/p/w.md" "$T/head.txt" "$T/def.slice"
run_script --write agentic w.md
check "written: agentic" "$OUT" "an appended default section: written: agentic"
{ cat "$T/head.txt" "$T/age.core"; printf '\n'; } >"$T/want"
cmp -s "$T/want" "$T/p/w.md"
check 0 $? "an appended default section: only its text changes"

# Edited: refused without --force, replaced with it.
compose "$T/p/w.md" "$T/pre.txt" "$T/def.byte" "$T/post.txt"
cp "$T/p/w.md" "$T/before"
for m in default agentic; do
	run_script --write $m w.md
	check 3 "$RC" "edited, --write $m: exits 3"
	check "refused: edited" "$OUT" "edited, --write $m: refused: edited"
	cmp -s "$T/before" "$T/p/w.md"
	check 0 $? "edited, --write $m: the file is unchanged byte for byte"
done
run_script --write agentic w.md --force
check 0 "$RC" "edited, --force: exits 0"
check "written: agentic" "$OUT" "edited, --force: written: agentic"
{ cat "$T/pre.txt" "$T/age.core"; printf '\n'; cat "$T/post.txt"; } >"$T/want"
cmp -s "$T/want" "$T/p/w.md"
check 0 $? "edited, --force: the section is replaced, its trailing blank line and every other byte kept"

# Edited by a missing newline at end of file: --force writes the newline.
{ cat "$T/head.txt"; head -c "$(($(wc -c <"$T/def.core") - 1))" "$T/def.core"; } >"$T/p/w.md"
run_script --write default w.md --force
check "written: default" "$OUT" "no newline at end of file, --force: written: default"
compose "$T/want" "$T/head.txt" "$T/def.core"
cmp -s "$T/want" "$T/p/w.md"
check 0 $? "no newline at end of file, --force: the section ends with its newline"

# Absent and multiple: refused, with or without --force.
cp "$T/head.txt" "$T/p/w.md"
for f in "" --force; do
	# shellcheck disable=SC2086
	run_script --write agentic w.md $f
	check 3 "$RC" "absent $f: exits 3"
	check "refused: absent" "$OUT" "absent $f: refused: absent"
	cmp -s "$T/head.txt" "$T/p/w.md"
	check 0 $? "absent $f: the file is unchanged"
	# shellcheck disable=SC2086
	run_script --write default none.md $f
	check 3 "$RC" "no file $f: exits 3"
	check "refused: absent" "$OUT" "no file $f: refused: absent"
	check "comments-section.sh: the file does not exist: ./none.md" "$ERR" "no file $f: one stderr line says the file does not exist"
	check 1 "$([ -e "$T/p/none.md" ]; echo $?)" "no file $f: no file is created"
done
compose "$T/p/w.md" "$T/def.slice" "$T/age.slice"
cp "$T/p/w.md" "$T/before"
for f in "" --force; do
	# shellcheck disable=SC2086
	run_script --write default w.md $f
	check 3 "$RC" "multiple $f: exits 3"
	check "refused: multiple" "$OUT" "multiple $f: refused: multiple"
	cmp -s "$T/before" "$T/p/w.md"
	check 0 $? "multiple $f: the file is unchanged"
done

# A heading inside a fenced block, through --write --force.
compose "$T/p/w.md" "$T/def.byte"
printf '```\n# fenced\n```\n\n## Next\n' >>"$T/p/w.md"
run_script --write agentic w.md --force
check "written: agentic" "$OUT" "a fenced heading inside an edited section: written"
{ cat "$T/age.core"; printf '\n## Next\n'; } >"$T/want"
cmp -s "$T/want" "$T/p/w.md"
check 0 $? "a fenced heading inside an edited section: replaced through the fence"
compose "$T/p/w.md" "$T/def.byte"
printf '```%s\n# fenced\n```%s\n\n## Next\n' "$CR" "$CR" >>"$T/p/w.md"
run_script --write agentic w.md --force
check "written: agentic" "$OUT" "a fence ending in a carriage return inside an edited section: written"
{ cat "$T/age.core"; printf '\n## Next\n'; } >"$T/want"
cmp -s "$T/want" "$T/p/w.md"
check 0 $? "a fence ending in a carriage return inside an edited section: the section ends at the next heading"
# A fenced example before the section stays as it is.
{ cat "$T/head.txt"; printf '```\n## Comments\n```\n\n'; } >"$T/fpre.txt"
compose "$T/p/w.md" "$T/fpre.txt" "$T/def.core" "$T/next.txt"
run_script --write agentic w.md
check "written: agentic" "$OUT" "a fenced heading before the section: written: agentic"
compose "$T/want" "$T/fpre.txt" "$T/age.core" "$T/next.txt"
cmp -s "$T/want" "$T/p/w.md"
check 0 $? "a fenced heading before the section: only the section changes"

# A byte that is no UTF-8, under a UTF-8 locale: checked and written like any other.
U8=$(locale -a 2>/dev/null | grep -i -m 1 -E '^(C|en_US)\.utf-?8$')
[ -n "$U8" ] || U8=C.UTF-8
printf 'caf\351 preamble\n\n' >"$T/lat.txt"
printf '\n## Tail\nend \351\n' >"$T/lattail.txt"
compose "$T/p/l.md" "$T/lat.txt" "$T/def.slice" "$T/lattail.txt"
OUT=$(cd "$T/p" && LC_ALL=$U8 TMPDIR="$T/tmp" sh "$SCRIPT" --check l.md 2>"$T/.err"); RC=$?
check 0 "$RC" "a byte that is no UTF-8, $U8: --check exits 0"
check "section: default" "$OUT" "a byte that is no UTF-8, $U8: section: default"
check "" "$(cat "$T/.err")" "a byte that is no UTF-8, $U8: stderr is empty"
OUT=$(cd "$T/p" && LC_ALL=$U8 TMPDIR="$T/tmp" sh "$SCRIPT" --write agentic l.md 2>"$T/.err"); RC=$?
rm -f "$T/.err"
check 0 "$RC" "a byte that is no UTF-8, $U8: --write exits 0"
check "written: agentic" "$OUT" "a byte that is no UTF-8, $U8: written: agentic"
{ cat "$T/lat.txt" "$T/age.core"; printf '\n'; cat "$T/lattail.txt"; } >"$T/want"
cmp -s "$T/want" "$T/p/l.md"
check 0 $? "a byte that is no UTF-8, $U8: the section is replaced and every other byte is unchanged"

# A symbolic link is written through: the link stays, its target changes and keeps its mode.
mkdir "$T/p/real"
compose "$T/p/real/text.md" "$T/head.txt" "$T/def.slice"
chmod 640 "$T/p/real/text.md"
mode_before=$(ls -l "$T/p/real/text.md" | cut -c1-10)
ln -s real/text.md "$T/p/link.md"
ln -s link.md "$T/p/link2.md"
run_script --write agentic link2.md
check 0 "$RC" "a chain of symbolic links: exits 0"
check "written: agentic" "$OUT" "a chain of symbolic links: written: agentic"
check 0 "$([ -L "$T/p/link2.md" ] && [ -L "$T/p/link.md" ]; echo $?)" "a chain of symbolic links: both links stay links"
check "real/text.md" "$(readlink "$T/p/link.md")" "a chain of symbolic links: the link is not replaced"
{ cat "$T/head.txt" "$T/age.core"; printf '\n'; } >"$T/want"
cmp -s "$T/want" "$T/p/real/text.md"
check 0 $? "a chain of symbolic links: the target holds the agentic text"
check "$mode_before" "$(ls -l "$T/p/real/text.md" | cut -c1-10)" "a chain of symbolic links: the target keeps its mode"
check "text.md" "$(ls -A "$T/p/real")" "a chain of symbolic links: no temp file is left beside the target"
check_state agentic link.md "a symbolic link: read through"
ln -s nowhere.md "$T/p/dangling.md"
run_script --check dangling.md
check "0 section: absent" "$RC $OUT" "a dangling symbolic link: exits 0, section: absent"
check "comments-section.sh: the file does not exist: ./dangling.md" "$ERR" "a dangling symbolic link: one stderr line says the file does not exist"
ln -s loop-b.md "$T/p/loop-a.md"
ln -s loop-a.md "$T/p/loop-b.md"
run_script --check loop-a.md
check 5 "$RC" "a loop of symbolic links: exits 5"
check "" "$OUT" "a loop of symbolic links: stdout is empty"

# A file with a second hard link goes through the temp file and the rename too: the named file
# holds the new text, the other name keeps the old text.
mkdir "$T/p/hard"
compose "$T/p/hard/text.md" "$T/head.txt" "$T/def.slice"
cp "$T/p/hard/text.md" "$T/before"
chmod 640 "$T/p/hard/text.md"
ln "$T/p/hard/text.md" "$T/p/hard/other.md"
run_script --write agentic hard/text.md
check 0 "$RC" "a hard-linked file: exits 0"
check "written: agentic" "$OUT" "a hard-linked file: written: agentic"
check "" "$ERR" "a hard-linked file: stderr is empty"
{ cat "$T/head.txt" "$T/age.core"; printf '\n'; } >"$T/want"
cmp -s "$T/want" "$T/p/hard/text.md"
check 0 $? "a hard-linked file: the named file holds the agentic text"
cmp -s "$T/before" "$T/p/hard/other.md"
check 0 $? "a hard-linked file: the other name keeps the old text"
check "-rw-r-----" "$(ls -l "$T/p/hard/text.md" | cut -c1-10)" "a hard-linked file: it keeps its mode"
check "other.md
text.md" "$(ls -A "$T/p/hard")" "a hard-linked file: no temp file is left"

# macOS cp -p copies extended attributes to the temp file, so the written file keeps them; GNU cp -p
# copies none, and Linux has no xattr command.
skipped=0
mkdir "$T/p/xa"
compose "$T/p/xa/text.md" "$T/head.txt" "$T/def.slice"
if command -v xattr >/dev/null 2>&1 && xattr -w com.example.probe kept "$T/p/xa/text.md" 2>/dev/null; then
	run_script --write agentic xa/text.md
	check "written: agentic" "$OUT" "a file with an extended attribute: written: agentic"
	check "kept" "$(xattr -p com.example.probe "$T/p/xa/text.md" 2>/dev/null)" "a file with an extended attribute: it keeps the attribute"
else
	echo "SKIP: a file with an extended attribute — xattr cannot set one on this system; 2 assertions did not run"
	skipped=$((skipped + 2))
fi

# An unclosed fence in the section: the section runs to the end of the file, so a write is refused.
{ cat "$T/head.txt" "$T/def.slice"; printf '```\ncode\n\n## Other\nkeep me\n'; } >"$T/p/u.md"
cp "$T/p/u.md" "$T/before"
check_state edited u.md "an unclosed fence in the section"
for f in "" --force; do
	# shellcheck disable=SC2086
	run_script --write agentic u.md $f
	check 3 "$RC" "an unclosed fence in the section $f: exits 3"
	check "refused: edited" "$OUT" "an unclosed fence in the section $f: refused: edited"
	check_contains "not closed" "$ERR" "an unclosed fence in the section $f: stderr names the fence"
	cmp -s "$T/before" "$T/p/u.md"
	check 0 $? "an unclosed fence in the section $f: the file is unchanged"
done
# An unclosed fence after the heading that ends a section holding no fence does not stop the write:
# that heading ends the section under any pairing of the fence lines.
{ cat "$T/head.txt"; printf '## Comments\nmine\n\n## Other\n\n```\nkeep me\n'; } >"$T/p/u.md"
run_script --write agentic u.md --force
check "written: agentic" "$OUT" "an unclosed fence after the edited section, --force: written: agentic"
{ cat "$T/head.txt" "$T/age.core"; printf '\n## Other\n\n```\nkeep me\n'; } >"$T/want"
cmp -s "$T/want" "$T/p/u.md"
check 0 $? "an unclosed fence after the section: only the section changes"
# A fence line with an info string closes no fence: the section's fence stays unclosed, so a later
# block's closing fence does not make the section run over the text after it.
printf '# P\n\n## Comments\nmine\n```\n\n## Other\nkeep me\n\n```sh\necho hi\n```\n\n## Third\nmore\n' >"$T/p/u.md"
cp "$T/p/u.md" "$T/before"
run_script --write agentic u.md --force
check 3 "$RC" "an unclosed fence before a block with an info string, --force: exits 3"
check "refused: edited" "$OUT" "an unclosed fence before a block with an info string, --force: refused: edited"
check_contains "not closed" "$ERR" "an unclosed fence before a block with an info string, --force: stderr names the fence"
cmp -s "$T/before" "$T/p/u.md"
check 0 $? "an unclosed fence before a block with an info string, --force: the file is unchanged"
# The same lines after the heading that ends the section do not stop the write.
{ cat "$T/head.txt" "$T/def.byte"; printf '## Other\n\n```\n```sh\n```\n'; } >"$T/p/u.md"
run_script --write agentic u.md --force
check "written: agentic" "$OUT" "a fence line with an info string after the edited section, --force: written: agentic"
{ cat "$T/head.txt" "$T/age.core"; printf '\n## Other\n\n```\n```sh\n```\n'; } >"$T/want"
cmp -s "$T/want" "$T/p/u.md"
check 0 $? "a fence line with an info string after the section: only the section changes"
# A closed fence in the section, its opener with and without an info string, is written over.
for pair in '```|```' '```sh|```' '~~~~ text|~~~~' '````|```sh\n```\n````'; do
	{ cat "$T/head.txt" "$T/def.byte"; printf "${pair%%|*}"'\necho hi\n'"${pair#*|}"'\n\n## Other\nkeep me\n'; } >"$T/p/u.md"
	run_script --write agentic u.md --force
	check "written: agentic" "$OUT" "a closed fence opened by ${pair%%|*} in the section, --force: written: agentic"
	{ cat "$T/head.txt" "$T/age.core"; printf '\n## Other\nkeep me\n'; } >"$T/want"
	cmp -s "$T/want" "$T/p/u.md"
	check 0 $? "a closed fence opened by ${pair%%|*} in the section: only the section changes"
done
# An unclosed fence in the section before later closed blocks: a later block's opening line reads as
# its closing line, so the file ends inside a fenced block and a write is refused.
# refused_open <label> — with and without --force: exit 3, refused: edited, one stderr line, no change.
refused_open() {
	cp "$T/p/u.md" "$T/before"
	for f in "" --force; do
		# shellcheck disable=SC2086
		run_script --write agentic u.md $f
		check 3 "$RC" "$1 $f: exits 3"
		check "refused: edited" "$OUT" "$1 $f: refused: edited"
		check 1 "$(printf '%s\n' "$ERR" | grep -c .)" "$1 $f: one stderr line"
		check_contains "not closed" "$ERR" "$1 $f: stderr names the fence"
		cmp -s "$T/before" "$T/p/u.md"
		check 0 $? "$1 $f: the file is unchanged"
	done
}
for c in '`' '~'; do
	q="$c$c$c"
	printf '# P\n\n## Comments\nmine\n%s\n\n## Other\nkeep me\n\n%s\n# a shell comment\necho hi\n%s\n' "$q" "$q" "$q" >"$T/p/u.md"
	refused_open "an unclosed $q fence in the section before a closed block holding a # line"
	for n in 1 2 3; do
		for info in "" sh; do
			printf '# P\n\n## Comments\nmine\n%s\n\n## Other\nkeep me\n' "$q" >"$T/p/u.md"
			i=0
			while [ $i -lt $n ]; do
				i=$((i + 1))
				printf '\n%s%s\n# comment %s\necho hi\n%s\n\n## Part %s\nkeep %s\n' "$q" "$info" $i "$q" $i $i >>"$T/p/u.md"
			done
			refused_open "an unclosed $q fence in the section before $n closed blocks opened by $q$info"
		done
	done
done
# A closed fence in the section and an unclosed fence after it read the same as the cases above.
{ cat "$T/head.txt" "$T/def.byte"; printf '```\necho hi\n```\n\n## Other\nkeep me\n\n```\nopen\n'; } >"$T/p/u.md"
refused_open "a closed fence in the section and an unclosed fence after it"

# A file that cannot be written is refused before the temp file is made.
mkdir "$T/p/ro"
compose "$T/p/ro/text.md" "$T/head.txt" "$T/def.slice"
cp "$T/p/ro/text.md" "$T/before"
chmod 444 "$T/p/ro/text.md"
if [ ! -w "$T/p/ro/text.md" ]; then
	run_script --write agentic ro/text.md
	check 5 "$RC" "a read-only file: exits 5"
	check "" "$OUT" "a read-only file: stdout is empty"
	check 1 "$(printf '%s\n' "$ERR" | grep -c .)" "a read-only file: one stderr line"
	check "comments-section.sh: cannot write: ./ro/text.md" "$ERR" "a read-only file: stderr says the file cannot be written"
	check "text.md" "$(ls -A "$T/p/ro")" "a read-only file: no temp file is left"
	cmp -s "$T/before" "$T/p/ro/text.md"
	check 0 $? "a read-only file: the file is unchanged"
fi
chmod 644 "$T/p/ro/text.md"

# A file with the user-immutable flag: the same refusal. Linux has no chflags, and its chattr +i
# needs root.
mkdir "$T/p/imm"
compose "$T/p/imm/text.md" "$T/head.txt" "$T/def.slice"
cp "$T/p/imm/text.md" "$T/before"
if command -v chflags >/dev/null 2>&1 && chflags uchg "$T/p/imm/text.md" 2>/dev/null; then
	run_script --write agentic imm/text.md
	chflags nouchg "$T/p/imm/text.md" "$T/p/imm/".comments-section.* 2>/dev/null
	check 5 "$RC" "an immutable file: exits 5"
	check "" "$OUT" "an immutable file: stdout is empty"
	check 1 "$(printf '%s\n' "$ERR" | grep -c .)" "an immutable file: one stderr line"
	check "comments-section.sh: cannot write: ./imm/text.md" "$ERR" "an immutable file: stderr says the file cannot be written"
	check "text.md" "$(ls -A "$T/p/imm")" "an immutable file: no temp file is left"
	cmp -s "$T/before" "$T/p/imm/text.md"
	check 0 $? "an immutable file: the file is unchanged"
else
	echo "SKIP: an immutable file — chflags cannot set the flag on this system; 6 assertions did not run"
	skipped=$((skipped + 6))
fi

# ── exits 2 and 5, --help ───────────────────────────────────────────────────────────────
USAGE='usage: comments-section.sh --check <file> | --write default|agentic <file> [--force] | --help'
for args in "" "--check" "--check a b" "--write default" "--write Default w.md" "--write w.md" \
	"--write default w.md -f" "--write default w.md --force x" "--force --write default w.md" \
	"-h" "--help x" "check a.md"; do
	# shellcheck disable=SC2086
	run_script $args
	check 2 "$RC" "\"$args\": exits 2"
	check "" "$OUT" "\"$args\": stdout is empty"
	check "$USAGE" "$ERR" "\"$args\": stderr is the usage line"
done
run_script --check ""
check 2 "$RC" "an empty file argument: exits 2"
run_script --write "" w.md
check 2 "$RC" "an empty mode: exits 2"

run_script --check real
check 5 "$RC" "a directory: exits 5"
check "" "$OUT" "a directory: stdout is empty"
check_contains "not a regular file" "$ERR" "a directory: stderr says so"

run_script --help
check 0 "$RC" "--help: exits 0"
check_contains "Usage:" "$OUT" "--help prints the usage"
check_contains "comment-style.md" "$OUT" "--help names the rule file"
check "" "$ERR" "--help: stderr is empty"

check "" "$(ls -A "$T/tmp")" "no run leaves a temp file behind"

require_min_assertions $((466 - skipped))
report_and_exit
