#!/bin/sh
# SessionStart and SubagentStart, in a linked git worktree of a repository adopted in personal scope —
# copies the personal files from the main checkout into the worktree, since a new worktree holds only
# tracked files. The files are those named by the third field of every line of the list file whose
# fourth field is copy, <name> standing for any name, a path ending in / naming every regular file
# below that folder. Never copied: a file git does not ignore in the main checkout, a file it cannot
# read, a file reached through a symbolic link, a path git tracks in the worktree, and a file whose
# destination folder lies through a symbolic link or outside the worktree. When any file is missing
# in the worktree or differs, every one is copied through a temp file and a rename; a file that
# exists only in the worktree stays. On SessionStart, the copied instruction files reach the session
# as additionalContext, since it loaded its instructions before they were there.
# Limits: the main checkout's version wins, so an edit made to a copy inside a worktree lasts until
# the next session start or subagent start there. A session whose cwd is a subfolder of the worktree
# that is no project root copies nothing. A run killed by a signal it cannot catch may leave one temp
# file, named .worktree-personal-files.<pid>, in a destination folder.
# Always exits 0. Without jq or git it does nothing.

case $0 in
	*/*) here=${0%/*} ;;
	*) here=. ;;
esac
. "$here/lib-hook-config.sh"
_hook_installed jq || exit 0
_hook_installed git || exit 0

NL='
'
TAB='	'
PROG=worktree-personal-files
scripts="$here/../../skills/init/scripts"

input=$(cat)
dir=$(printf '%s' "$input" | jq -r '.cwd // empty | strings' 2>/dev/null)
event=$(printf '%s' "$input" | jq -r '.hook_event_name // empty | strings' 2>/dev/null)
[ -n "$dir" ] || dir=${CLAUDE_PROJECT_DIR:-}
case $dir in
	'' | *"$NL"*) exit 0 ;;
esac
# hook_config finds the switch through CLAUDE_PROJECT_DIR; without it, the payload's folder stands
# in, unexported, so no child process sees it.
if [ -z "${CLAUDE_PROJECT_DIR:-}" ]; then
	unset CLAUDE_PROJECT_DIR
	CLAUDE_PROJECT_DIR=$dir
fi
hook_config || exit 0

hook_main "$dir" || exit 0
main=$HOOK_MAIN
wt=$(cd -P -- "$dir" 2>/dev/null && pwd) || exit 0
[ -n "$main" ] && [ -d "$main" ] && [ "$main" != "$wt" ] || exit 0

list=${CORE_WORKFLOW_SCOPE_FILES:-$scripts/scope-files.tsv}
[ -f "$list" ] && [ -r "$list" ] || exit 0

# folders_clear <root> <relative file path> [make] — 0 when every folder on the way from <root> to the
# file is a folder and no symbolic link. A missing folder passes; with make, it is created, one level
# at a time.
folders_clear() {
	fc_p=$1
	fc_rest=$2
	while :; do
		case $fc_rest in
			*/*) ;;
			*) return 0 ;;
		esac
		fc_p=$fc_p/${fc_rest%%/*}
		fc_rest=${fc_rest#*/}
		if [ -L "$fc_p" ]; then
			return 1
		elif [ -d "$fc_p" ]; then
			:
		elif [ -e "$fc_p" ]; then
			return 1
		elif [ "${3:-}" = make ]; then
			mkdir -- "$fc_p" 2>/dev/null || return 1
		else
			return 0
		fi
	done
}

# keep_listed <list> <kept> — the lines of <list> that are also lines of <kept>.
keep_listed() {
	kl_out=""
	kl_rest=$1
	while [ -n "$kl_rest" ]; do
		kl_rel=${kl_rest%%"$NL"*}; kl_rest=${kl_rest#*"$NL"}
		case "$NL$2" in
			*"$NL$kl_rel$NL"*) kl_out=$kl_out$kl_rel$NL ;;
		esac
	done
	printf '%s' "$kl_out"
}

# git_ignored <checkout> <list> — sets IGNORED to the lines of <list> git ignores in <checkout>, each
# ending in a line break, in one git call; a tracked path is not ignored.
git_ignored() {
	gi_out=$(printf '%s' "$2" | LC_ALL=C tr '\n' '\0' \
		| git -C "$1" check-ignore --stdin -z 2>/dev/null | LC_ALL=C tr '\0' '\n')
	[ -z "$gi_out" ] || gi_out=$gi_out$NL
	IGNORED=$(keep_listed "$2" "$gi_out")
	[ -z "$IGNORED" ] || IGNORED=$IGNORED$NL
}

# add_candidate <relative path> <kind> — a readable regular file of the main checkout, reached through
# no symbolic link.
cands=""
ctx_cands=""
add_candidate() {
	case $1 in
		*"$NL"*) return 0 ;;
	esac
	case "$NL$cands" in
		*"$NL$1$NL"*) return 0 ;;
	esac
	[ -f "$main/$1" ] && [ ! -L "$main/$1" ] && [ -r "$main/$1" ] || return 0
	folders_clear "$main" "$1" || return 0
	cands=$cands$1$NL
	case $2 in
		text | rule) ctx_cands=$ctx_cands$1$NL ;;
	esac
}

while IFS= read -r l || [ -n "$l" ]; do
	case $l in
		*"$TAB"*"$TAB"*"$TAB"*) ;;
		*) continue ;;
	esac
	kind=${l%%"$TAB"*}; rest=${l#*"$TAB"}
	rest=${rest#*"$TAB"}
	path=${rest%%"$TAB"*}; mode=${rest#*"$TAB"}
	[ "$mode" = copy ] && [ -n "$path" ] || continue
	pattern=""
	rest=$path
	while :; do
		case $rest in
			*"<name>"*) pattern=$pattern${rest%%"<name>"*}*; rest=${rest#*"<name>"} ;;
			*) pattern=$pattern$rest; break ;;
		esac
	done
	# The main folder is quoted, so only the list's own wildcards expand; IFS empty, so no blank splits.
	old_ifs=$IFS
	IFS=
	for match in "$main"/$pattern; do
		IFS=$old_ifs
		case $pattern in
			*/)
				folder=${match%/}
				[ -d "$folder" ] && [ ! -L "$folder" ] || continue
				files=$(find "$folder" -type f ! -path "*$NL*" 2>/dev/null)
				while IFS= read -r f; do
					[ -n "$f" ] && add_candidate "${f#"$main"/}" "$kind"
				done <<EOF
$files
EOF
				;;
			*) add_candidate "${match#"$main"/}" "$kind" ;;
		esac
	done
	IFS=$old_ifs
done <"$list"

[ -n "$cands" ] || exit 0
git_ignored "$main" "$cands"
cands=$IGNORED

# A destination that is a folder, or whose folder lies through a link, is no candidate: a rename
# onto it would land inside it or outside the worktree.
kept=""
rest=$cands
while [ -n "$rest" ]; do
	rel=${rest%%"$NL"*}; rest=${rest#*"$NL"}
	[ ! -d "$wt/$rel" ] && folders_clear "$wt" "$rel" && kept=$kept$rel$NL
done
cands=$kept
[ -n "$cands" ] || exit 0

# A path git tracks in the worktree is no candidate. Literal pathspecs: a name's wildcard is a name.
set --
rest=$cands
while [ -n "$rest" ]; do
	set -- "$@" "${rest%%"$NL"*}"
	rest=${rest#*"$NL"}
done
tracked=$(git --literal-pathspecs -C "$wt" ls-files -z -- "$@" 2>/dev/null | LC_ALL=C tr '\0' '\n')
set --
kept=""
rest=$cands
while [ -n "$rest" ]; do
	rel=${rest%%"$NL"*}; rest=${rest#*"$NL"}
	case "$NL$tracked$NL" in
		*"$NL$rel$NL"*) ;;
		*) kept=$kept$rel$NL ;;
	esac
done
cands=$kept
[ -n "$cands" ] || exit 0

due=0
rest=$cands
while [ -n "$rest" ]; do
	rel=${rest%%"$NL"*}; rest=${rest#*"$NL"}
	d="$wt/$rel"
	if [ ! -e "$d" ] && [ ! -L "$d" ]; then
		due=1
	elif ! cmp -s "$main/$rel" "$d"; then
		due=1
	fi
done
[ "$due" -eq 1 ] || exit 0

git_ignored "$wt" "$cands"
wt_ignored=$IGNORED
tmp=""
remove_tmp() {
	[ -z "$tmp" ] || rm -f "$tmp"
	tmp=""
}
trap remove_tmp EXIT
trap 'remove_tmp; exit 0' HUP INT TERM
changed=""
notice=0
rest=$cands
while [ -n "$rest" ]; do
	rel=${rest%%"$NL"*}; rest=${rest#*"$NL"}
	s="$main/$rel"
	d="$wt/$rel"
	existed=0
	same=0
	if [ -e "$d" ] || [ -L "$d" ]; then
		existed=1
		! cmp -s "$s" "$d" || same=1
	fi
	case $rel in
		*/*) ddir="$wt/${rel%/*}" ;;
		*) ddir=$wt ;;
	esac
	folders_clear "$wt" "$rel" make || continue
	phys=$(cd -P -- "$ddir" 2>/dev/null && pwd) || continue
	case "$phys/" in
		"$wt"/*) ;;
		*) continue ;;
	esac
	t="$ddir/.$PROG.$$"
	(set -C; : >"$t") 2>/dev/null || continue
	tmp=$t
	if cp -p "$s" "$tmp" 2>/dev/null && mv -f "$tmp" "$d" 2>/dev/null; then
		tmp=""
	else
		remove_tmp
		continue
	fi
	[ "$existed" -eq 0 ] || [ "$same" -eq 1 ] \
		|| printf '%s: replaced %s with the main checkout'"'"'s version\n' "$PROG" "$d" >&2
	[ "$same" -eq 1 ] || changed=$changed$rel$NL
	case "$NL$wt_ignored" in
		*"$NL$rel$NL"*) ;;
		*)
			if [ "$notice" -eq 0 ]; then
				notice=1
				printf '%s: this worktree'"'"'s branch has no committed .gitignore with the personal ignore block, so the copied personal files show as untracked\n' "$PROG" >&2
			fi
			;;
	esac
done

[ "$event" = SessionStart ] || exit 0
ctx=""
rest=$ctx_cands
while [ -n "$rest" ]; do
	rel=${rest%%"$NL"*}; rest=${rest#*"$NL"}
	case "$NL$changed" in
		*"$NL$rel$NL"*) ;;
		*) continue ;;
	esac
	ctx="$ctx

$rel:
$(cat "$wt/$rel" 2>/dev/null)"
done
[ -n "$ctx" ] || exit 0
ctx="These personal instructions come from the main checkout and were not in this worktree, in this version, when the session started.$ctx"
# The content goes through stdin: an argument this long would exceed the system's argument limit.
printf '%s' "$ctx" | jq -Rs '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: .}}' 2>/dev/null
exit 0
