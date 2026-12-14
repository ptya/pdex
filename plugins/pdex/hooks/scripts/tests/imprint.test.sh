#!/bin/sh
# Regression tests for ../../../skills/personal-setup/scripts/imprint.sh — the marker-span
# copy of a template into a personal CLAUDE.md.
# Run directly: sh hooks/scripts/tests/imprint.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

SCRIPT="$(cd ../../../skills/personal-setup/scripts && pwd)/imprint.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/imprint-test.XXXXXX") || exit 1
trap 'rm -r -f "$T"' EXIT
# A run without --file resolves the default path; both roots point into the temp dir so no
# assertion can reach the real personal CLAUDE.md.
CLAUDE_CONFIG_DIR="$T/config" HOME="$T/home"
export CLAUDE_CONFIG_DIR HOME

BEGIN='<!-- pdex personal-setup begin v{{VERSION}}: managed, overwritten on every run; put your own text outside the markers -->'
END='<!-- pdex personal-setup end -->'
printf '%s\nmanaged line one\nmanaged line two\n%s\n' "$BEGIN" "$END" >"$T/tpl.md"
# What a run with --version 1.2.3 must write.
printf '%s\nmanaged line one\nmanaged line two\n%s\n' \
	'<!-- pdex personal-setup begin v1.2.3: managed, overwritten on every run; put your own text outside the markers -->' "$END" >"$T/block"
OLDBEGIN='<!-- pdex personal-setup begin v0.9.0 -->'

# run <args...> — sets OUT (stdout) and RC.
run() {
	OUT=$(sh "$SCRIPT" --template "$T/tpl.md" --version 1.2.3 "$@" 2>/dev/null)
	RC=$?
}
span() { sed -n '/^<!-- pdex personal-setup begin/,/^<!-- pdex personal-setup end -->$/p' "$1"; }
same() { cmp -s "$1" "$2" && echo same || echo different; }

# ─── file absent ───
F="$T/new/dir/CLAUDE.md"
run --file "$F"
check 0 "$RC" "absent: exit 0"
check "created $F" "$OUT" "absent: prints created <path>"
check same "$(same "$F" "$T/block")" "absent: file holds exactly the block"

# ─── no markers: append ───
F="$T/plain.md"
printf 'my notes\nsecond\n' >"$F"
run --file "$F"
check 0 "$RC" "no markers: exit 0"
check appended "$OUT" "no markers: prints appended"
{ printf 'my notes\nsecond\n\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$F" "$T/want")" "no markers: original, one blank line, block"

F="$T/blank.md"
printf 'my notes\n\n' >"$F"
run --file "$F"
{ printf 'my notes\n\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$F" "$T/want")" "no markers: no second blank line when one ends the file"

F="$T/nonl.md"
printf 'no newline at end' >"$F"
run --file "$F"
{ printf 'no newline at end\n\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$F" "$T/want")" "no markers: file without final newline gets newline and blank line"

# ─── one marker pair: replace ───
F="$T/pair.md"
printf 'before\n%s\nstale body\n%s\nafter\n' "$OLDBEGIN" "$END" >"$F"
run --file "$F"
check 0 "$RC" "pair: exit 0"
check "updated from v0.9.0" "$OUT" "pair: prints updated from the old version"
{ printf 'before\n'; cat "$T/block"; printf 'after\n'; } >"$T/want"
check same "$(same "$F" "$T/want")" "pair: span replaced, outside bytes untouched"

run --file "$F"
check unchanged "$OUT" "pair: identical bytes print unchanged"
cp "$F" "$T/once"
run --file "$F"
check same "$(same "$F" "$T/once")" "pair: running twice gives cmp-equal files"

# ─── span identical whatever surrounds it ───
printf 'alpha\nbeta\n' >"$T/s1.md"
printf '# Heading\n\nlots\nof\ntext\n\n%s\nold\n%s\ntrailing\n' "$OLDBEGIN" "$END" >"$T/s2.md"
run --file "$T/s1.md"
run --file "$T/s2.md"
span "$T/s1.md" >"$T/span1"
span "$T/s2.md" >"$T/span2"
check same "$(same "$T/span1" "$T/span2")" "two different files carry identical spans"
check same "$(same "$T/span1" "$T/block")" "the extracted span is the block"

# ─── CRLF: outside bytes keep \r, span has none ───
F="$T/crlf.md"
printf 'one\r\ntwo\r\n%s\r\nold\r\n%s\r\nthree\r\n' "$OLDBEGIN" "$END" >"$F"
run --file "$F"
check "updated from v0.9.0" "$OUT" "CRLF: markers with trailing CR are matched"
check 3 "$(sed -n '1,2p;$p' "$F" | tr -cd '\r' | wc -c | tr -d ' ')" "CRLF: lines outside the span keep their CR"
check 0 "$(span "$F" | tr -cd '\r' | wc -c | tr -d ' ')" "CRLF: the written span has no CR"

# ─── lookalike lines are not markers ───
F="$T/note.md"
printf 'note: %s\n' "$END" >"$F"
run --file "$F"
check appended "$OUT" "text before the end marker on its line: not a marker"
F="$T/note2.md"
printf '%s\nbody\nnote: %s\n' "$OLDBEGIN" "$END" >"$F"
run --file "$F"
check 3 "$RC" "begin plus lookalike end: one marker only, exit 3"

F="$T/note3.md"
printf 'note: %s\n' "$OLDBEGIN" >"$F"
run --file "$F"
check appended "$OUT" "text before the begin marker on its line: not a marker"

# ─── a CRLF template is written with LF ───
sed 's/$/\r/' "$T/tpl.md" >"$T/tpl-crlf.md"
OUT=$(sh "$SCRIPT" --template "$T/tpl-crlf.md" --version 1.2.3 --file "$T/fromcrlf.md" 2>/dev/null)
check same "$(same "$T/fromcrlf.md" "$T/block")" "CRLF template: block has LF endings"

# ─── broken markers: exit 3, first offending line, file untouched ───
F="$T/b1.md"
printf 'x\n%s\ny\n' "$OLDBEGIN" >"$F"
cp "$F" "$T/b1.orig"
run --file "$F"
check 3 "$RC" "only a begin: exit 3"
check "broken markers at line 2" "$OUT" "only a begin: names its line"
check same "$(same "$F" "$T/b1.orig")" "only a begin: file unchanged"

F="$T/b2.md"
printf 'x\ny\n%s\n' "$END" >"$F"
run --file "$F"
check "broken markers at line 3" "$OUT" "only an end: names its line"

F="$T/b3.md"
printf '%s\na\n%s\nb\n%s\nc\n%s\n' "$OLDBEGIN" "$END" "$OLDBEGIN" "$END" >"$F"
run --file "$F"
check "broken markers at line 5" "$OUT" "two pairs: names the second begin"

F="$T/b4.md"
printf '%s\n%s\n' "$END" "$OLDBEGIN" >"$F"
run --file "$F"
check "broken markers at line 1" "$OUT" "end before begin: names the end"

# ─── check mode ───
F="$T/c.md"
run --file "$F"
run --check --file "$F"
check 0 "$RC" "--check equal: exit 0"
printf 'p\n%s\nold\n%s\n' "$OLDBEGIN" "$END" >"$F"
cp "$F" "$T/c.orig"
run --check --file "$F"
check 1 "$RC" "--check differs: exit 1"
check "differs: v0.9.0" "$OUT" "--check differs: prints the old version"
check same "$(same "$F" "$T/c.orig")" "--check never writes"
printf 'p\n' >"$F"
run --check --file "$F"
check 2 "$RC" "--check no markers: exit 2"
printf '%s\n' "$OLDBEGIN" >"$F"
run --check --file "$F"
check 3 "$RC" "--check broken: exit 3"

# ─── default version from plugin.json ───
mkdir -p "$T/p/skills/ps/scripts" "$T/p/.claude-plugin"
cp "$SCRIPT" "$T/p/skills/ps/scripts/imprint.sh"
printf '{"name":"x","version":"7.8.9"}\n' >"$T/p/.claude-plugin/plugin.json"
sh "$T/p/skills/ps/scripts/imprint.sh" --template "$T/tpl.md" --file "$T/v.md" >/dev/null 2>&1
check_contains "begin v7.8.9:" "$(cat "$T/v.md")" "default version comes from plugin.json"

# ─── failures ───
OUT=$(sh "$SCRIPT" --template "$T/tpl.md" --version 1.2.3 --bogus 2>/dev/null)
check 2 "$?" "unknown option: exit 2"
: >"$T/notadir"
run --file "$T/notadir/sub/CLAUDE.md"
check 4 "$RC" "uncreatable directory: exit 4"
F="$T/ro.md"
printf 'keep\n' >"$F"
chmod 444 "$F"
run --file "$F"
check 4 "$RC" "unwritable file: exit 4"
check_contains "$F" "$(sh "$SCRIPT" --template "$T/tpl.md" --version 1.2.3 --file "$F" 2>&1)" "exit 4 names the path"
chmod 644 "$F"

# ─── a real begin marker carries the suffix; the report names only its version ───
F="$T/suffix.md"
printf 'p\n<!-- pdex personal-setup begin v0.26.9: managed, overwritten on every run; put your own text outside the markers -->\nold\n%s\n' "$END" >"$F"
run --file "$F"
check "updated from v0.26.9" "$OUT" "suffixed marker: the message carries the version only"

# ─── no --file: the default path stays inside CLAUDE_CONFIG_DIR ───
run
check 0 "$RC" "default path: exit 0"
check "created $T/config/CLAUDE.md" "$OUT" "default path: resolved under CLAUDE_CONFIG_DIR"

# ─── a link at the target: the file at the end of the links takes the block, every link stays ───
mkdir -p "$T/dot" "$T/la"
printf 'dot notes\n' >"$T/dot/abs.md"
ln -s "$T/dot/abs.md" "$T/la/CLAUDE.md"
run --file "$T/la/CLAUDE.md"
check 0 "$RC" "absolute link: exit 0"
check yes "$([ -L "$T/la/CLAUDE.md" ] && echo yes || echo no)" "absolute link: stays a link"
{ printf 'dot notes\n\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$T/dot/abs.md" "$T/want")" "absolute link: its target holds the block"

mkdir -p "$T/rel/home/.claude" "$T/rel/home/dotfiles"
printf 'rel notes\n' >"$T/rel/home/dotfiles/CLAUDE.md"
ln -s ../dotfiles/CLAUDE.md "$T/rel/home/.claude/CLAUDE.md"
run --file "$T/rel/home/.claude/CLAUDE.md"
check 0 "$RC" "relative link: exit 0"
check yes "$([ -L "$T/rel/home/.claude/CLAUDE.md" ] && echo yes || echo no)" "relative link: stays a link"
{ printf 'rel notes\n\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$T/rel/home/dotfiles/CLAUDE.md" "$T/want")" "relative link: its target holds the block"

mkdir -p "$T/chain/a" "$T/chain/b"
printf 'chain notes\n' >"$T/chain/b/end.md"
ln -s "$T/chain/b/end.md" "$T/chain/a/mid.md"
ln -s mid.md "$T/chain/a/CLAUDE.md"
run --file "$T/chain/a/CLAUDE.md"
check 0 "$RC" "two-link chain: exit 0"
check yes "$([ -L "$T/chain/a/CLAUDE.md" ] && [ -L "$T/chain/a/mid.md" ] && echo yes || echo no)" \
	"two-link chain: both links stay links"
{ printf 'chain notes\n\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$T/chain/b/end.md" "$T/want")" "two-link chain: the last target holds the block"

mkdir -p "$T/dang/home" "$T/dang/dot"
ln -s "$T/dang/dot/CLAUDE.md" "$T/dang/home/CLAUDE.md"
run --file "$T/dang/home/CLAUDE.md"
check 0 "$RC" "dangling link, folder exists: exit 0"
check yes "$([ -L "$T/dang/home/CLAUDE.md" ] && echo yes || echo no)" "dangling link: stays a link"
check same "$(same "$T/dang/dot/CLAUDE.md" "$T/block")" "dangling link: the target is created with the block"

ln -s "$T/dang/gone/CLAUDE.md" "$T/dang/home/other.md"
run --file "$T/dang/home/other.md"
check 4 "$RC" "dangling link, folder missing: exit 4"
check no "$([ -e "$T/dang/gone" ] && echo yes || echo no)" "dangling link, folder missing: no folder created"
check yes "$([ -L "$T/dang/home/other.md" ] && echo yes || echo no)" "dangling link, folder missing: stays a link"

require_min_assertions 30
report_and_exit
