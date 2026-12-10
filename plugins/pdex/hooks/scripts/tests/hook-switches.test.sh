#!/bin/sh
# skills/init/scripts/hook-switches.sh — the hook switch names, and a config's `hooks` block
# checked against them.
#
# What this file pins, and why each class is here:
#   * THE NAMES COME FROM THE HOOKS DIR. `list` is compared with a set this file computes itself
#     from the real hooks dir, and private dirs pin each kind of file that is or is not a switch.
#   * CHECK WRITES NOTHING. Every run, refusals included, leaves the fixture tree with the same
#     listing, the same bytes and no entry newer than a marker older than the run.
#   * A REFUSAL IS ONE STDERR LINE AND AN EMPTY STDOUT, so no caller can read a partial block.
#   * THE REFUSAL ORDER: usage, then jq, then the hooks dir, then the config.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGIN=$(cd "$TESTS_DIR/../../.." && pwd)   # plugins/pdex
SCRIPT="$PLUGIN/skills/init/scripts/hook-switches.sh"
REAL_HOOKS="$PLUGIN/hooks/scripts"
JQ=$(command -v jq) || { echo "hook-switches.test.sh: jq is required"; exit 1; }
SH=$(command -v sh)

T=$(mktemp -d "${TMPDIR:-/tmp}/hook-switches-test.XXXXXX") || exit 1
# chmod first: an unreadable fixture dir would stop rm.
trap 'chmod -R u+rwx "$T" 2>/dev/null; rm -rf "$T"' EXIT HUP INT TERM
T=$(cd "$T" && pwd -P)
W="$T/w"   # every fixture lives here; run output lives beside it, outside the watched tree
mkdir -p "$W"

HS_OUT=""
HS_ERR=""
HS_STATUS=0
run() {
	sh "$SCRIPT" "$@" >"$T/.stdout" 2>"$T/.stderr"
	HS_STATUS=$?
	HS_OUT=$(cat "$T/.stdout")
	HS_ERR=$(cat "$T/.stderr")
}
# run_path <PATH> <args…> — PATH set for this run only.
run_path() {
	rp_path=$1
	shift
	PATH=$rp_path "$SH" "$SCRIPT" "$@" >"$T/.stdout" 2>"$T/.stderr"
	HS_STATUS=$?
	HS_OUT=$(cat "$T/.stdout")
	HS_ERR=$(cat "$T/.stderr")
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

expect_exit() { check "$2" "$HS_STATUS" "$1 (exit code; stdout: $HS_OUT; stderr: $HS_ERR)"; }
expect_out() { check "$2" "$HS_OUT" "$1"; }

# expect_refusal <label> <exit> <needle> — the exit code, an empty stdout, one stderr line holding
# the needle.
expect_refusal() {
	expect_exit "$1" "$2"
	check "" "$HS_OUT" "$1: stdout is empty"
	check "1" "$(printf '%s\n' "$HS_ERR" | grep -c .)" "$1: one stderr line (got: $HS_ERR)"
	check_contains "$3" "$HS_ERR" "$1: the stderr line names $3"
}

# tree_of <dir> — every entry below <dir>: kind, path, and a link's target or a file's checksum.
tree_of() {
	(cd "$1" && find . -print | LC_ALL=C sort | while IFS= read -r p; do
		if [ -L "$p" ]; then
			printf 'L %s -> %s\n' "$p" "$(readlink "$p")"
		elif [ -d "$p" ]; then
			printf 'D %s\n' "$p"
		else
			printf 'F %s %s\n' "$p" "$(cksum <"$p")"
		fi
	done)
}

# top_of <dir> — the files directly in <dir>, with checksums. The script reads no subdirectory.
top_of() {
	find "$1/." ! -name . -prune -type f -print | LC_ALL=C sort | while IFS= read -r p; do
		printf '%s %s\n' "$p" "$(cksum <"$p")"
	done
}

# Every fixture entry is dated 2000-01-01 00:00 and the marker one minute later, so any write
# under $W, a temp file created and removed included, leaves an entry newer than the marker.
MARK="$T/.marker"
age_fixtures() {
	find "$W" ! -type l -exec touch -t 200001010000 {} +
	touch -t 200001010001 "$MARK"
}
newer_than_mark() { find "$W" ! -type l -newer "$MARK" -print; }

# watched <label> <args…> — run, then assert the fixture tree is unchanged.
watched() {
	w_label=$1
	shift
	w_before=$(tree_of "$W")
	run "$@"
	check "$w_before" "$(tree_of "$W")" "$w_label: the fixture tree keeps its listing and bytes"
	check "" "$(newer_than_mark)" "$w_label: nothing under the fixture tree was modified"
}
# watched_locked <path> <label> <args…> — <path> is mode 000 for the run only; the tree is compared
# while every entry is readable.
watched_locked() {
	wl_path=$1
	w_label=$2
	shift 2
	w_before=$(tree_of "$W")
	chmod 000 "$wl_path"
	run "$@"
	chmod u+rwx "$wl_path"
	check "$w_before" "$(tree_of "$W")" "$w_label: the fixture tree keeps its listing and bytes"
	check "" "$(newer_than_mark)" "$w_label: nothing under the fixture tree was modified"
}
watched_path() {
	w_label=$1
	shift
	w_before=$(tree_of "$W")
	run_path "$@"
	check "$w_before" "$(tree_of "$W")" "$w_label: the fixture tree keeps its listing and bytes"
	check "" "$(newer_than_mark)" "$w_label: nothing under the fixture tree was modified"
}

# The real switch names, computed without the script: every regular-file or linked *.sh directly
# in the hooks dir, outside lib-*, with a `.` line naming lib-hook-config.sh.
REAL_NAMES=$(find "$REAL_HOOKS/." ! -name . -prune -name '*.sh' ! -name 'lib-*' -print |
	while IFS= read -r f; do
		[ -f "$f" ] || continue
		awk '$1 == "." && index($0, "lib-hook-config.sh") { found = 1 } END { exit !found }' "$f" &&
			basename "$f" .sh
	done | LC_ALL=C sort)

# ── fixtures ─────────────────────────────────────────────────────────────────────────────
SRC='. "$here/lib-hook-config.sh"'
H="$W/hooks dir"
mkdir -p "$H" "$W/elsewhere" "$H/x.sh"
printf '#!/bin/sh\nhere=$(dirname "$0")\n%s\n' "$SRC" >"$H/alpha.sh"
printf '#!/bin/sh\n%s\n' "$SRC" >"$H/Zed.sh"
printf '#!/bin/sh\n%s\n' "$SRC" >"$H/with space.sh"
printf '#!/bin/sh\nif true; then\n\t%s\nfi\n' "$SRC" >"$H/indented.sh"
printf '#!/bin/sh\n%s\n' "$SRC" >"$W/elsewhere/target.sh"
ln -s "$W/elsewhere/target.sh" "$H/linked.sh"
ln -s "$W/elsewhere/absent.sh" "$H/dangling.sh"
printf '#!/bin/sh\n%s\n' "$SRC" >"$H/lib-extra.sh"
printf '%s\n' "$SRC" >"$H/worker.mjs"
printf '#!/bin/sh\n# %s\n' "$SRC" >"$H/comment.sh"
printf '#!/bin/sh\necho %s\n' "'$SRC'" >"$H/string.sh"
printf '#!/bin/sh\n. "$here/lib-other.sh"\n' >"$H/other.sh"
printf '#!/bin/sh\n%s\n' "$SRC" >"$H/x.sh/inner.sh"
H_NAMES='Zed
alpha
indented
linked
with space'

EMPTY="$W/empty"
mkdir -p "$EMPTY"
NONE="$W/none"
mkdir -p "$NONE"
printf '#!/bin/sh\n# %s\n' "$SRC" >"$NONE/comment.sh"
printf '#!/bin/sh\n%s\n' "$SRC" >"$NONE/lib-only.sh"
UNREAD_SH="$W/unreadable-sh"
mkdir -p "$UNREAD_SH"
printf '#!/bin/sh\n%s\n' "$SRC" >"$UNREAD_SH/good.sh"
printf '#!/bin/sh\n%s\n' "$SRC" >"$UNREAD_SH/locked.sh"
UNREAD_DIR="$W/locked-dir"
mkdir -p "$UNREAD_DIR"
printf '#!/bin/sh\n%s\n' "$SRC" >"$UNREAD_DIR/good.sh"
printf 'not a dir\n' >"$W/plain-file"

C="$W/configs dir"
mkdir -p "$C"
printf '{"commands": {}}\n' >"$C/no-hooks.json"
printf '{"hooks": {"alpha": false, "Zed": true, "indented": true, "linked": true, "with space": true}}\n' >"$C/false.json"
printf '{"hooks": {"alpha": "false", "Zed": true, "indented": true, "linked": true, "with space": true}}\n' >"$C/string-false.json"
printf '{"hooks": {"alpha": null, "Zed": true, "indented": true, "linked": true, "with space": true}}\n' >"$C/null.json"
printf '{"hooks": {"zz-gone": false, "alpha": true, "aa-gone": true, "B-gone": true, "notes": "x", "count": 3, "list": [], "Zed": true, "indented": true, "linked": true, "with space": true, "capExemptAgentTypes": true, "leadCommands": true}}\n' >"$C/unknown.json"
printf '{"hooks": {"Zed": true, "indented": true, "linked": true, "with space": true, "capExemptAgentTypes": false}}\n' >"$C/cap-false.json"
printf '{"hooks": {"alpha": true, "Zed": true, "indented": true, "linked": true, "with space": true, "leadCommands": false}}\n' >"$C/lead-false.json"
printf '{"hooks": {"zz-gone": true, "B-gone": false, "indented": true, "aa-gone": true}}\n' >"$C/order.json"
printf '{"hooks": {}}\n' >"$C/empty-hooks.json"
: >"$C/zero-values.json"
printf '{"hooks": {}}\n{"hooks": {}}\n' >"$C/two-values.json"
printf '{"hooks": \n' >"$C/broken.json"
printf '[]\n' >"$C/array.json"
printf '"text"\n' >"$C/string.json"
printf '{"hooks": []}\n' >"$C/hooks-array.json"
printf '{"hooks": "x"}\n' >"$C/hooks-string.json"
printf '{"hooks": null}\n' >"$C/hooks-null.json"
printf '{"hooks": {}}\n' >"$C/locked.json"
mkdir -p "$C/a-dir.json"
ln -s "$C/no-hooks.json" "$C/link.json"
ln -s "$C/link.json" "$C/link-to-link.json"
ln -s "$C/absent.json" "$C/dangling.json"
printf '{"commands": {}}\n' >"$W/rel name.json"

# The block init writes, built from list output.
REAL_BLOCK="$W/real-block.json"
printf '%s\n' "$REAL_NAMES" |
	"$JQ" -R -s '{hooks: ((split("\n") | map(select(length > 0)) | map({key: ., value: true}) | from_entries) + {capExemptAgentTypes: []})}' >"$REAL_BLOCK"

# A PATH with every tool the script and this file need, and no jq.
NOJQ="$T/nojq-bin"
mkdir -p "$NOJQ"
for tool in awk basename cat dirname find grep sed sort tr; do
	p=$(command -v "$tool") && ln -s "$p" "$NOJQ/$tool"
done

age_fixtures
REAL_BEFORE=$(top_of "$REAL_HOOKS")

# ── fixture self-checks ──────────────────────────────────────────────────────────────────
[ -n "$REAL_NAMES" ]
record "fixture: the real hooks dir holds switch names" $?
! PATH=$NOJQ command -v jq >/dev/null 2>&1
record "fixture: the no-jq PATH holds no jq" $?

# ── --help is the contract ───────────────────────────────────────────────────────────────
run --help
expect_exit "--help exits 0" 0
check "" "$HS_ERR" "--help writes nothing to stderr"
for k in 'list' 'check' '--config' '--hooks-dir'; do
	check_contains "$k" "$HS_OUT" "--help names $k"
done
for k in 'missing: <name>' 'unknown: <key>' 'exempt: present' 'exempt: absent'; do
	printf '%s\n' "$HS_OUT" | grep -q "^  $k "
	record "--help lists the output line $k" $? "$HS_OUT"
done
for c in 0 2 3 5; do
	printf '%s\n' "$HS_OUT" | grep -q "^  $c "
	record "--help lists exit code $c" $? "$HS_OUT"
done

# ── list on the real hooks dir ───────────────────────────────────────────────────────────
run list
expect_exit "list on the default hooks dir exits 0" 0
expect_out "list equals the set computed from the hooks dir" "$REAL_NAMES"
check "" "$HS_ERR" "list writes nothing to stderr"
check "$(printf '%s\n' "$HS_OUT" | LC_ALL=C sort)" "$HS_OUT" "list is in LC_ALL=C sort order"
[ -n "$HS_OUT" ]
record "list is not empty" $?

run list --hooks-dir "$REAL_HOOKS"
expect_out "list --hooks-dir on the real dir equals the default" "$REAL_NAMES"

out=$(cd "$T" && CLAUDE_PLUGIN_ROOT="$W/elsewhere" sh "$SCRIPT" list 2>&1)
check "$REAL_NAMES" "$out" "the default hooks dir is found from another working directory, CLAUDE_PLUGIN_ROOT ignored"
out=$(cd "$PLUGIN/skills" && sh init/scripts/hook-switches.sh list 2>&1)
check "$REAL_NAMES" "$out" "the default hooks dir is found through a relative script path"

for n in $(printf '%s\n' "$REAL_NAMES"); do
	! grep -qF -- "$n" "$SCRIPT"
	record "the script does not spell the name $n" $? "$(grep -nF -- "$n" "$SCRIPT")"
done

# ── list on a private hooks dir ──────────────────────────────────────────────────────────
watched "list on a private dir" list --hooks-dir "$H"
expect_exit "list on a private dir exits 0" 0
expect_out "list keeps sourcing scripts, a linked one and a spaced name, in C order; drops lib-*, .mjs, a comment, a string, another lib, a dangling link, a directory" "$H_NAMES"
check "" "$HS_ERR" "list on a private dir writes nothing to stderr"
printf '%s\n' "$HS_OUT" | grep -qxF 'with space'
record "a name holding a space is printed whole" $?
for n in lib-extra worker comment string other x dangling inner; do
	! printf '%s\n' "$HS_OUT" | grep -qxF "$n"
	record "list does not print $n" $?
done

# A collating locale sorts Zed after alpha; the script's order must not follow it.
out=$(LC_ALL=en_US.UTF-8 sh "$SCRIPT" list --hooks-dir "$H" 2>/dev/null)
check "$H_NAMES" "$out" "list keeps C order under LC_ALL=en_US.UTF-8"
out=$(LC_ALL=en_US.UTF-8 sh "$SCRIPT" check --config "$C/order.json" --hooks-dir "$H" 2>/dev/null)
check "missing: Zed
missing: alpha
missing: linked
missing: with space
unknown: B-gone
unknown: aa-gone
unknown: zz-gone
exempt: absent" "$out" "check keeps C order under LC_ALL=en_US.UTF-8"

# ── jq missing ───────────────────────────────────────────────────────────────────────────
watched_path "list without jq" "$NOJQ" list --hooks-dir "$H"
expect_exit "list works with no jq on PATH" 0
expect_out "list without jq prints the same names" "$H_NAMES"
watched_path "check without jq" "$NOJQ" check --config "$C/no-hooks.json" --hooks-dir "$H"
expect_refusal "check with no jq on PATH" 3 "jq"

# ── check ────────────────────────────────────────────────────────────────────────────────
watched "check, no hooks key" check --config "$C/no-hooks.json" --hooks-dir "$H"
expect_exit "check on a config with no hooks key exits 0" 0
expect_out "every name is missing, in list order, then exempt: absent" "missing: Zed
missing: alpha
missing: indented
missing: linked
missing: with space
exempt: absent"
check "" "$HS_ERR" "check writes nothing to stderr"

watched "check, empty hooks object" check --config "$C/empty-hooks.json" --hooks-dir "$H"
expect_out "an empty hooks object reads as no hooks key" "missing: Zed
missing: alpha
missing: indented
missing: linked
missing: with space
exempt: absent"

watched "check, the block from list" check --config "$REAL_BLOCK"
expect_exit "check on the block built from list exits 0" 0
expect_out "the block built from list is complete" "exempt: present"

watched "check, default hooks dir" check --config "$C/no-hooks.json"
expect_out "with the default hooks dir every real name is missing" "$(printf '%s\n' "$REAL_NAMES" | sed 's/^/missing: /')
exempt: absent"

watched "check, a false key" check --config "$C/false.json" --hooks-dir "$H"
expect_out "a key set to false is present" "exempt: absent"
watched "check, a string false key" check --config "$C/string-false.json" --hooks-dir "$H"
expect_out "a key set to the string false is present" "exempt: absent"
watched "check, a null key" check --config "$C/null.json" --hooks-dir "$H"
expect_out "a key set to null is present" "exempt: absent"

watched "check, unknown keys" check --config "$C/unknown.json" --hooks-dir "$H"
expect_exit "check with unknown keys exits 0" 0
expect_out "boolean keys naming no hook are unknown, C-sorted; non-boolean ones, capExemptAgentTypes and leadCommands are not" "unknown: B-gone
unknown: aa-gone
unknown: zz-gone
exempt: present"

watched "check, capExemptAgentTypes false" check --config "$C/cap-false.json" --hooks-dir "$H"
expect_out "capExemptAgentTypes set to false is not unknown and counts as present" "missing: alpha
exempt: present"

watched "check, leadCommands false" check --config "$C/lead-false.json" --hooks-dir "$H"
expect_out "leadCommands set to false is not unknown, and is no exempt key" "exempt: absent"

watched "check, mixed" check --config "$C/order.json" --hooks-dir "$H"
expect_out "missing in list order, then unknown sorted, then exempt" "missing: Zed
missing: alpha
missing: linked
missing: with space
unknown: B-gone
unknown: aa-gone
unknown: zz-gone
exempt: absent"

# ── links, spaces, a relative path ───────────────────────────────────────────────────────
watched "check, linked config" check --config "$C/link.json" --hooks-dir "$H"
expect_exit "a linked config is read through" 0
expect_out "a linked config reads as its target" "missing: Zed
missing: alpha
missing: indented
missing: linked
missing: with space
exempt: absent"
watched "check, link to a link" check --config "$C/link-to-link.json" --hooks-dir "$H"
expect_exit "a link to a link is read through" 0
expect_out "a link to a link reads as its target" "missing: Zed
missing: alpha
missing: indented
missing: linked
missing: with space
exempt: absent"

out=$(cd "$W" && sh "$SCRIPT" check --config "rel name.json" --hooks-dir "hooks dir" 2>&1)
check "missing: Zed
missing: alpha
missing: indented
missing: linked
missing: with space
exempt: absent" "$out" "a relative --config and --hooks-dir, each holding a space, work"
check "" "$(newer_than_mark)" "the relative run modified nothing"

mkdir -p "$T/via/deeper"
ln -s "$SCRIPT" "$T/via/hs.sh"
ln -s ../hs.sh "$T/via/deeper/hs2.sh"
out=$(sh "$T/via/hs.sh" list 2>&1)
check "$REAL_NAMES" "$out" "the default hooks dir is found through a symbolic link to the script"
out=$(cd "$T/via" && sh deeper/hs2.sh list 2>&1)
check "$REAL_NAMES" "$out" "the default hooks dir is found through a relative link to a link, run by a relative path"

# A line break in a file name or a key would split one line of output into two.
NL="$T/nl"
mkdir -p "$NL"
printf '%s\n' "$SRC" >"$NL/ok.sh"
printf '%s\n' "$SRC" >"$NL/a
b.sh"
printf '{"hooks":{"ok":true,"x\\ny":true}}\n' >"$NL/key.json"
run list --hooks-dir "$NL"
expect_out "a file name holding a line break is no switch name" "ok"
run check --config "$C/no-hooks.json" --hooks-dir "$NL"
expect_out "…and is never missing" "missing: ok
exempt: absent"
run check --config "$NL/key.json" --hooks-dir "$NL"
expect_exit "a key holding a line break is read" 0
expect_out "a key holding a line break is one unknown: line, as its JSON string" 'unknown: "x\ny"
exempt: absent'

# ── refusals: usage, exit 2 ──────────────────────────────────────────────────────────────
watched "no subcommand" ; expect_refusal "no subcommand" 2 "subcommand"
watched "unknown subcommand" bogus; expect_refusal "an unknown subcommand" 2 "bogus"
watched "unknown option" list --bogus; expect_refusal "an unknown option" 2 "--bogus"
watched "-h" list -h; expect_refusal "-h is no option" 2 "-h"
watched "extra argument" list extra --hooks-dir "$H"; expect_refusal "an extra argument" 2 "unexpected argument: extra"
watched "two subcommands" list check; expect_refusal "a second subcommand" 2 "unexpected argument: check"
watched "the same subcommand twice" list list --hooks-dir "$H"; expect_refusal "the same subcommand twice" 2 "unexpected argument: list"
watched "hooks-dir twice" list --hooks-dir "$H" --hooks-dir "$H"; expect_refusal "--hooks-dir given twice" 2 "--hooks-dir"
watched "config twice" check --config "$C/no-hooks.json" --config "$C/no-hooks.json" --hooks-dir "$H"
expect_refusal "--config given twice" 2 "--config"
watched "hooks-dir no value" list --hooks-dir; expect_refusal "--hooks-dir without its value" 2 "--hooks-dir needs a value"
watched "config no value" check --config; expect_refusal "--config without its value" 2 "--config needs a value"
watched "config to list" list --config "$C/no-hooks.json" --hooks-dir "$H"
expect_refusal "--config given to list" 2 "--config"
watched "check without config" check --hooks-dir "$H"; expect_refusal "check without --config" 2 "--config"

# ── refusals: the hooks dir, exit 5 ──────────────────────────────────────────────────────
watched "missing hooks dir" list --hooks-dir "$W/no-such-dir"
expect_refusal "list on a missing hooks dir" 5 "not found"
check_contains "no-such-dir" "$HS_ERR" "list on a missing hooks dir: the stderr line names the dir"
watched "hooks dir is a file" list --hooks-dir "$W/plain-file"
expect_refusal "list on a hooks dir that is a file" 5 "plain-file"
watched "empty hooks dir" list --hooks-dir "$EMPTY"
expect_refusal "list on an empty hooks dir" 5 "empty"
watched "hooks dir without a switch" list --hooks-dir "$NONE"
expect_refusal "list on a hooks dir with no switch" 5 "none"
watched_locked "$UNREAD_SH/locked.sh" "unreadable script" list --hooks-dir "$UNREAD_SH"
expect_refusal "list on a hooks dir holding an unreadable *.sh" 5 "locked.sh"
watched_locked "$UNREAD_SH/locked.sh" "check, unreadable script" check --config "$C/no-hooks.json" --hooks-dir "$UNREAD_SH"
expect_refusal "check on a hooks dir holding an unreadable *.sh" 5 "locked.sh"
watched_locked "$UNREAD_DIR" "unreadable hooks dir" list --hooks-dir "$UNREAD_DIR"
expect_refusal "list on an unreadable hooks dir" 5 "unreadable"
check_contains "locked-dir" "$HS_ERR" "list on an unreadable hooks dir: the stderr line names the dir"
watched "check, empty hooks dir" check --config "$C/no-hooks.json" --hooks-dir "$EMPTY"
expect_refusal "check on an empty hooks dir" 5 "empty"

# ── refusals: the config, exit 2 ─────────────────────────────────────────────────────────
for case_ in \
	"absent.json|not found" \
	"dangling.json|not found" \
	"a-dir.json|directory" \
	"zero-values.json|one JSON value" \
	"two-values.json|one JSON value" \
	"broken.json|one JSON value" \
	"array.json|not a JSON object" \
	"string.json|not a JSON object" \
	"hooks-array.json|hooks is not" \
	"hooks-string.json|hooks is not" \
	"hooks-null.json|hooks is not"; do
	f=${case_%%|*}
	needle=${case_#*|}
	watched "config $f" check --config "$C/$f" --hooks-dir "$H"
	expect_refusal "a config $f" 2 "$needle"
	check_contains "$f" "$HS_ERR" "a config $f: the stderr line names the file"
done
# More names than a pipe holds, with SIGPIPE ignored as some CI runners start it: jq stops on the
# broken config before reading them, and the refusal is still the one line.
BIG="$T/big-hooks"
mkdir -p "$BIG"
big_pad=$(printf '%0200d' 0)
big_i=0
while [ "$big_i" -lt 400 ]; do
	printf '#!/bin/sh\n%s\n' "$SRC" >"$BIG/s$big_i-$big_pad.sh"
	big_i=$((big_i + 1))
done
sh -c 'trap "" PIPE; exec sh "$@"' sh "$SCRIPT" check --config "$C/broken.json" --hooks-dir "$BIG" >"$T/.stdout" 2>"$T/.stderr"
HS_STATUS=$?
HS_OUT=$(cat "$T/.stdout")
HS_ERR=$(cat "$T/.stderr")
expect_refusal "a broken config with 400 long switch names and SIGPIPE ignored" 2 "one JSON value"

watched_locked "$C/locked.json" "unreadable config" check --config "$C/locked.json" --hooks-dir "$H"
expect_refusal "an unreadable config" 2 "unreadable"
check_contains "locked.json" "$HS_ERR" "an unreadable config: the stderr line names the file"

# ── refusal order where two hold at once ─────────────────────────────────────────────────
watched_path "usage and no jq" "$NOJQ" check extra --config "$C/no-hooks.json" --hooks-dir "$H"
expect_refusal "a usage error with no jq is the usage error" 2 "unexpected argument: extra"
watched_path "no jq and an empty hooks dir" "$NOJQ" check --config "$C/no-hooks.json" --hooks-dir "$EMPTY"
expect_refusal "no jq with an empty hooks dir is the jq refusal" 3 "jq"
watched "empty hooks dir and a missing config" check --config "$C/absent.json" --hooks-dir "$EMPTY"
expect_refusal "an empty hooks dir with a missing config is the hooks refusal" 5 "empty"
watched "usage and an empty hooks dir" list extra --hooks-dir "$EMPTY"
expect_refusal "a usage error with an empty hooks dir is the usage error" 2 "unexpected argument: extra"

check "$REAL_BEFORE" "$(top_of "$REAL_HOOKS")" "no run changed the real hooks dir"

# ── pins: every hook listed, key case, `source` lines, TMPDIR ────────────────────────────
# Every non-lib *.sh in the real hooks dir is listed; the set comes from file names alone, so a
# hook that sources the shared file in a form the script does not recognise is missing here.
ALL_HOOKS=$(find "$REAL_HOOKS/." ! -name . -prune -name '*.sh' ! -name 'lib-*' -print |
	while IFS= read -r f; do basename "$f" .sh; done | LC_ALL=C sort)
run list
check "$ALL_HOOKS" "$HS_OUT" "list names every non-lib *.sh of the real hooks dir"

# A hooks key is matched by exact case: ALPHA is unknown and alpha stays missing.
PIN="$T/pin"
mkdir -p "$PIN"
printf '{"hooks": {"ALPHA": true, "Zed": true, "indented": true, "linked": true, "with space": true}}\n' >"$PIN/upper.json"
run check --config "$PIN/upper.json" --hooks-dir "$H"
expect_out "an upper-case key does not satisfy its lower-case switch: missing alpha, unknown ALPHA" "missing: alpha
unknown: ALPHA
exempt: absent"

# A `source` line is no switch; only a line starting with `.` counts.
SRCDIR="$PIN/srcdir"
mkdir -p "$SRCDIR"
printf '#!/bin/sh\n%s\n' "$SRC" >"$SRCDIR/good.sh"
printf '#!/bin/sh\nsource "$here/lib-hook-config.sh"\n' >"$SRCDIR/sourced.sh"
run list --hooks-dir "$SRCDIR"
expect_out "a script whose only mention is a source line is not listed" "good"

# Nothing is created in TMPDIR: the dir stays empty and its own time stays older than the marker.
TMPD="$PIN/tmpd"
mkdir -p "$TMPD"
touch -t 200001010000 "$TMPD"
touch -t 200001010001 "$MARK"
TMPDIR=$TMPD sh "$SCRIPT" list --hooks-dir "$H" >/dev/null 2>&1
TMPDIR=$TMPD sh "$SCRIPT" check --config "$C/no-hooks.json" --hooks-dir "$H" >/dev/null 2>&1
TMPDIR=$TMPD sh "$SCRIPT" check --config "$C/absent.json" --hooks-dir "$H" >/dev/null 2>&1
check "" "$(find "$TMPD" ! -path "$TMPD" -print)" "list, check and a refusal create no entry in TMPDIR"
check "" "$(find "$TMPD" -newer "$MARK" -print)" "list, check and a refusal leave TMPDIR unmodified"

require_min_assertions 200
report_and_exit
