#!/bin/sh
# Dev-only Stop hook for THIS repo, never shipped, like check-workspace-review.sh beside it. When the
# index stages skill files that the commit check would refuse, it asks once for a /workspace-review
# round, before `git commit` refuses.
#
# Once per staged content, never once per turn: a lead session's turn ends on every agent
# notification, and an ask on each is answered without a review and costs a model call each time.
# The key of the staged content (path and blob hash of each staged skill change) goes to
# .claude/.workspace-review-asked, one line per key asked for; a key in that file never asks again,
# whatever the turn. Past 200 lines the file keeps its newest 100.
#
# Silent (exit 0, no output) unless stop_hook_active is not true, the index changes a path under
# the skills against HEAD, check-workspace-review.sh refuses that index, the key is not in the file,
# and the key can be written to it. Then it records the key and asks: stderr, exit 2.

# Without jq the input cannot be read, and an unread stop_hook_active would let a forced
# continuation ask again. No jq, no ask.
command -v jq >/dev/null 2>&1 || exit 0

input=$(cat)
printf '%s' "$input" | jq -e 'type == "object"' >/dev/null 2>&1 || exit 0
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false')" = "true" ] && exit 0

root=${CLAUDE_PROJECT_DIR:-$(pwd)}
skills=plugins/core-workflow/skills
here=$(cd "$(dirname "$0")" && pwd)
check=$here/check-workspace-review.sh

[ -d "$root/$skills" ] || exit 0
# -e, not -d: in a worktree `.git` is a file.
[ -e "$root/.git" ] || exit 0
[ -f "$check" ] || exit 0

# The same listing as the check: on an unborn branch `diff --cached` compares against the empty tree.
raw=$(git -C "$root" diff --cached --raw --no-abbrev --no-renames -z -- "$skills" 2>/dev/null | tr '\0' '\n')
[ -n "$raw" ] || exit 0

CLAUDE_PROJECT_DIR=$root sh "$check" >/dev/null 2>&1 && exit 0

# Each entry is a `:<modes> <old> <new> <status>` line and a path line: the key hashes `<new> <path>`.
key=$(printf '%s\n' "$raw" | awk 'NR % 2 == 1 { n = split($0, f, " "); blob = f[4]; next } { print blob " " $0 }' |
	git hash-object --stdin) || exit 0
[ -n "$key" ] || exit 0

asked=$root/.claude/.workspace-review-asked
[ -f "$asked" ] && grep -q -x -F -e "$key" "$asked" 2>/dev/null && exit 0
# A key that cannot be recorded would ask on every turn: stay silent instead. The braces take the
# shell's own message for a failed redirect, which a `2>` on the command itself does not.
{ mkdir -p "$root/.claude" && printf '%s\n' "$key" >> "$asked"; } 2>/dev/null || exit 0
if [ "$(wc -l < "$asked")" -gt 200 ]; then
	if kept=$(mktemp "$asked.XXXXXX" 2>/dev/null); then
		{ tail -n 100 "$asked" > "$kept" && mv "$kept" "$asked"; } 2>/dev/null || rm -f "$kept"
	fi
fi

{
	echo "Skill files are staged under $skills that no /workspace-review has read."
	echo "When the change is complete, run /workspace-review, whose last step writes the stamp the commit check reads."
	echo "If the change is not complete, carry on: this is not asked again for the same staged content."
} >&2
exit 2
