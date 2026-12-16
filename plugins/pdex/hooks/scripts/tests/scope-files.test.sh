#!/bin/sh
# skills/init/scripts/scope-files.tsv — the one list of the files of each scope, and its readers.
#
# What this file pins:
#   * THE LIST'S SHAPE: four tab-separated non-empty fields per line, copy or keep last, unique kinds.
#   * NO PERSONAL FILE NAME OUTSIDE THE LIST: no file under skills/, agents/, commands/ or hooks/,
#     outside the list and this folder, holds ".local.", Claude Code's own settings.local.json and
#     personal-ignore.sh's collector pattern .claude/**/*.local.* aside; the pattern names no file.
#   * EVERY KIND IS ASKED FOR, AND ONLY KINDS: the kinds of the list equal the words named after
#     --path in a resolve-config.sh call or a code span in those files.
#   * THE THREE READERS READ THE LIST: personal-ignore.sh, resolve-config.sh and
#     worktree-personal-files.sh each change what they do when PDEX_SCOPE_FILES names
#     another list.
# Run directly: sh hooks/scripts/tests/scope-files.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

PLUGIN=$(cd ../../.. && pwd -P)
SCRIPTS="$PLUGIN/skills/init/scripts"
HOOK="$PLUGIN/hooks/scripts/worktree-personal-files.sh"
LIST_REL=skills/init/scripts/scope-files.tsv
LIST="$PLUGIN/$LIST_REL"

T=$(mktemp -d "${TMPDIR:-/tmp}/scope-files-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT HUP INT TERM
HOME="$T/home" TMPDIR="$T/tmp"
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@localhost GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@localhost
export HOME TMPDIR GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
export GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
unset PDEX_SCOPE_FILES
mkdir -p "$HOME" "$TMPDIR"

field() { awk -F'\t' -v k="$1" -v n="$2" '$1 == k { print $n; exit }' "$LIST"; }

# ── 1. The list's shape ─────────────────────────────────────────────────────────────────────────
bad=$(awk -F'\t' '
	$0 == "" { next }
	NF != 4 || $1 == "" || $2 == "" || $3 == "" || $4 == "" || ($4 != "copy" && $4 != "keep") {
		print "  line " NR ": " $0; next
	}
	seen[$1]++ { print "  line " NR ": kind " $1 " given twice" }' "$LIST")
check "" "$bad" "every line of $LIST_REL has four non-empty tab-separated fields, copy or keep last, and a kind of its own"
KINDS=$(awk -F'\t' '$0 != "" { print $1 }' "$LIST" | sort -u)
[ -n "$KINDS" ]
check 0 $? "the list names at least one kind"

# scan <awk program> — runs the program over every scanned file; FILENAME is relative to the plugin.
# A hook's or the mod's spec document (hooks/scripts/*.md, hooks/mods/*.md) is read by people, not
# run, so it may name a personal file as the rest of the documentation does.
scan() {
	set -- "$1" skills agents hooks
	[ -d "$PLUGIN/commands" ] && set -- "$@" commands
	(cd "$PLUGIN" && find "$2" "$3" "$4" ${5:+"$5"} -path hooks/scripts/tests -prune \
		-o -type f ! -path "$LIST_REL" ! -path 'hooks/scripts/*.md' ! -path 'hooks/mods/*.md' \
		-exec awk "$1" {} +)
}

# ── 2. No personal file name outside the list ───────────────────────────────────────────────────
named=$(scan '{
	l = $0; gsub(/settings\.local\.json/, "", l); gsub(/\.claude\/\*\*\/\*\.local\.\*/, "", l)
	if (index(l, ".local.")) print "  " FILENAME ":" FNR ": " $0
}')
check "" "$named" "no scanned file spells a personal file name (.local.) outside $LIST_REL"

# ── 3. The kinds of the list are the kinds asked for ────────────────────────────────────────────
# A name: --path, blanks, then lowercase letters and dashes, ended by no letter, digit, _ < > or $;
# counted when the line holds resolve-config.sh before it, or an odd number of backticks precedes it
# and one follows it (an inline code span).
asked=$(scan '{
	line = $0; pos = 0
	while ((i = index(substr(line, pos + 1), "--path")) > 0) {
		start = pos + i; pos = start + 5
		after = substr(line, start + 6)
		if (!match(after, /^[ \t]+[a-z][a-z-]*/)) continue
		word = substr(after, RSTART, RLENGTH); sub(/^[ \t]+/, "", word)
		if (substr(after, RLENGTH + 1, 1) ~ /[A-Za-z0-9_<>$]/) continue
		before = substr(line, 1, start - 1); b = before
		ticks = gsub(/`/, "", b)
		if (index(before, "resolve-config.sh") || (ticks % 2 == 1 && index(after, "`")))
			print FILENAME ":" FNR ":" word
	}
}')
ASKED=$(printf '%s\n' "$asked" | awk -F: 'NF { print $NF }' | sort -u)
unasked=$(printf '%s\n' "$KINDS" | while IFS= read -r k; do
	printf '%s\n' "$ASKED" | grep -qxF -- "$k" || printf '  %s\n' "$k"
done)
check "" "$unasked" "every kind of the list is named after --path in a scanned file"
unlisted=$(printf '%s\n' "$asked" | while IFS= read -r a; do
	[ -n "$a" ] || continue
	printf '%s\n' "$KINDS" | grep -qxF -- "${a##*:}" || printf '  %s\n' "$a"
done)
check "" "$unlisted" "every kind named after --path in a scanned file is a kind of the list"

# ── A personal-scope main checkout with a linked worktree ───────────────────────────────────────
MAIN="$T/main"
WT="$T/wt"
CONF_REL=$(field config 3)
TEXT_REL=$(field text 3)
mkdir -p "$MAIN/${CONF_REL%/*}"
git -C "$MAIN" init -q
git -C "$MAIN" commit -q --allow-empty -m init
printf '{}\n' >"$MAIN/$CONF_REL"
printf 'personal text\n' >"$MAIN/$TEXT_REL"
sh "$SCRIPTS/personal-ignore.sh" apply --project-root "$MAIN" >/dev/null
git -C "$MAIN" add .gitignore && git -C "$MAIN" commit -q -m ignore
git -C "$MAIN" worktree add -q --detach "$WT"
EMPTY="$T/empty.tsv"
: >"$EMPTY"
CONFIG_ONLY="$T/config-only.tsv"
awk -F'\t' '$1 == "config"' "$LIST" >"$CONFIG_ONLY"

# ── 4. personal-ignore.sh reads the list ────────────────────────────────────────────────────────
sh "$SCRIPTS/personal-ignore.sh" inspect --project-root "$MAIN" >/dev/null 2>&1
check 0 $? "personal-ignore.sh inspect exits 0 with the shipped list"
PDEX_SCOPE_FILES="$EMPTY" sh "$SCRIPTS/personal-ignore.sh" inspect --project-root "$MAIN" >/dev/null 2>&1
check 3 $? "personal-ignore.sh inspect exits 3 when PDEX_SCOPE_FILES names an empty list"

# ── 5. The worktree copy reads the list ─────────────────────────────────────────────────────────
HOOK_IN=$(jq -n --arg c "$WT" '{cwd: $c, hook_event_name: "SubagentStart"}')
printf '%s' "$HOOK_IN" | CLAUDE_PROJECT_DIR="$WT" PDEX_SCOPE_FILES="$EMPTY" sh "$HOOK" >/dev/null 2>&1
[ ! -e "$WT/$TEXT_REL" ]
check 0 $? "the worktree hook copies nothing when PDEX_SCOPE_FILES names an empty list"
# The config row alone lets the config lookup succeed, so the hook itself reads a list without a copy line.
printf '%s' "$HOOK_IN" | CLAUDE_PROJECT_DIR="$WT" PDEX_SCOPE_FILES="$CONFIG_ONLY" sh "$HOOK" >/dev/null 2>&1
[ ! -e "$WT/$TEXT_REL" ]
check 0 $? "the worktree hook copies nothing when the list holds the config line alone"
printf '%s' "$HOOK_IN" | CLAUDE_PROJECT_DIR="$WT" sh "$HOOK" >/dev/null 2>&1
cmp -s "$MAIN/$TEXT_REL" "$WT/$TEXT_REL"
check 0 $? "the worktree hook copies the personal text file with the shipped list"

# ── 6. resolve-config.sh reads the list ─────────────────────────────────────────────────────────
for k in $KINDS; do
	set -- --project-root "$MAIN" --path "$k" --scope project
	case $(field "$k" 2) in
		*"<name>"*) set -- "$@" --name x ;;
	esac
	sh "$SCRIPTS/resolve-config.sh" "$@" >/dev/null 2>&1
	check 0 $? "resolve-config.sh --path $k exits 0 with the shipped list"
	LACKS="$T/lacks-$k.tsv"
	awk -F'\t' -v k="$k" '$1 != k' "$LIST" >"$LACKS"
	PDEX_SCOPE_FILES="$LACKS" sh "$SCRIPTS/resolve-config.sh" "$@" >/dev/null 2>&1
	check 2 $? "resolve-config.sh --path $k exits 2 with a list that lacks $k"
	rm -f "$LACKS"
done

require_min_assertions 18
report_and_exit
