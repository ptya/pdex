#!/bin/sh
# Dev-only check for THIS repo, never shipped, like check-eval-record.sh beside it. It holds CLAUDE.md's
# "Reviewing a skill: the admissibility rule" at the one moment it matters: a commit that stages a file
# under the plugin's skills whose content no /workspace-review read.
#
# Usage: check-workspace-review.sh [--message <file>]   (.githooks/commit-msg)
#   always     HEAD vs the index: the staged paths under plugins/core-workflow/skills
#   --message  a commit message: a line opening with `review: not run <reason>` waives the review
#
# The stamp .claude/.workspace-review-stamp is written by review-stamp.sh, the review's last step: a
# first line `workspace-review 1`, then `<blob hash><TAB><path>` for each skill file the review read.
# An added or changed path passes when the stamp holds its path with the staged blob's hash; a deleted
# path passes when the stamp holds no line for it. A stamp that is missing, empty or without the
# first line passes nothing.
#
# Exit 0: every staged skill path passes, or the waiver holds.
# Exit 1: one does not; the message names up to five.

root=${CLAUDE_PROJECT_DIR:-$(pwd)}
skills=plugins/core-workflow/skills

[ -d "$root/$skills" ] || exit 0
# -e, not -d: in a worktree `.git` is a file.
[ -e "$root/.git" ] || exit 0

message=""
while [ $# -gt 0 ]; do
	case "$1" in
		--message) message=${2:-}; [ $# -gt 1 ] && shift ;;
	esac
	shift
done

# A line opening with the phrase, then a reason that is more than spaces and separators.
waived_by_message() {
	[ -n "$message" ] && [ -f "$message" ] || return 1
	LC_ALL=C grep -E '^review: not run([^[:alnum:]]|$)' "$message" |
		LC_ALL=C sed -e 's/^review: not run//' -e 's/—//g' -e 's/–//g' -e 's/[[:space:]:;,.()-]//g' | grep -q .
}

stamp=$root/.claude/.workspace-review-stamp
valid=0
if [ -f "$stamp" ] && IFS= read -r first < "$stamp" && [ "$first" = "workspace-review 1" ]; then
	valid=1
fi

# No HEAD argument: on an unborn branch `diff --cached` compares against the empty tree. -z keeps a
# path with a space or a quote intact; --no-renames lists a rename as a deletion plus an addition, so
# every entry is one `:<modes> <old> <new> <status>` line followed by one path line.
raw=$(git -C "$root" diff --cached --raw --no-abbrev --no-renames -z -- "$skills" 2>/dev/null | tr '\0' '\n')
[ -n "$raw" ] || exit 0

unreviewed=""
count=0
meta=""
set -f
IFS='
'
for line in $raw; do
	if [ -z "$meta" ]; then meta=$line; continue; fi
	path=$line
	status=${meta##* }
	blob=${meta% *}
	blob=${blob##* }
	meta=""
	reviewed=0
	if [ "$valid" = 1 ]; then
		case "$status" in
			D) LC_ALL=C cut -s -f2- "$stamp" | LC_ALL=C grep -qxF -- "$path" || reviewed=1 ;;
			*) LC_ALL=C grep -qxF -- "$blob	$path" "$stamp" && reviewed=1 ;;
		esac
	fi
	if [ "$reviewed" = 0 ]; then
		count=$((count + 1))
		[ "$count" -le 5 ] && unreviewed="$unreviewed
  $path"
	fi
done
unset IFS
set +f

[ "$count" -gt 0 ] || exit 0
waived_by_message && exit 0

{
	echo "workspace-review: $count staged file(s) under $skills changed since the last /workspace-review:$unreviewed"
	[ "$count" -gt 5 ] && echo "  … and $((count - 5)) more"
	echo "Run /workspace-review, then commit again (CLAUDE.md, \"Reviewing a skill: the admissibility rule\")."
	echo "A commit that skips the review on purpose says why in a message line: review: not run <reason>"
} >&2
exit 1
