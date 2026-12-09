#!/bin/sh
# Dev-only script for THIS repo, never shipped, like check-workspace-review.sh beside it. The last
# step of /workspace-review runs it to record the content the review read; the commit check compares
# each staged skill file with that record, by content, never by file time.
#
# `git hash-object` applies the filters `git add` applies, so a file's hash here equals the blob a
# later `git add` stages. A symbolic link is hashed as git stores it: its link text, no newline added.

usage() {
	cat <<'USAGE'
Usage:
  sh review-stamp.sh write
  sh review-stamp.sh --help

  write   Writes .claude/.workspace-review-stamp under $CLAUDE_PROJECT_DIR (else the current
          folder): the line "workspace-review 1", then "<blob hash><TAB><path>" for every file
          under plugins/core-workflow/skills in the working tree that git does not ignore,
          tracked or not, sorted by path. A symbolic link is hashed by its link text, as git
          stages it, whether or not its target exists. Writes nothing else.
          Exit 0  written
          Exit 1  no skills folder, not a git checkout, or git failed; nothing written

  Exit 64: usage.
USAGE
}

case "${1:-}" in
	--help|-h) usage; exit 0 ;;
	write) ;;
	*) usage >&2; exit 64 ;;
esac

root=${CLAUDE_PROJECT_DIR:-$(pwd)}
skills=plugins/core-workflow/skills
stamp=$root/.claude/.workspace-review-stamp

listed="" paths="" hashes="" links="" next=""
fail() {
	echo "review-stamp: $1; nothing written" >&2
	for tmp in "$listed" "$paths" "$hashes" "$links" "$next"; do [ -n "$tmp" ] && rm -f "$tmp"; done
	exit 1
}

[ -d "$root/$skills" ] || fail "no $skills under $root"
# -e, not -d: in a worktree `.git` is a file.
[ -e "$root/.git" ] || fail "$root is not a git checkout"
mkdir -p "$root/.claude" || fail "cannot create $root/.claude"
listed=$(mktemp) && paths=$(mktemp) && hashes=$(mktemp) && links=$(mktemp) &&
	next=$(mktemp "$stamp.XXXXXX") || fail "cannot create a temporary file"

# -z keeps a path with a space or a quote intact. --cached also lists a tracked file the working
# tree has deleted, which the review never read: neither test below holds for it.
git -C "$root" ls-files -z --cached --others --exclude-standard -- "$skills" > "$listed" ||
	fail "git ls-files failed"
# `hash-object --stdin-paths` reads through a link and fails on a dangling one, so a link gets its
# stamp line here. The `x` keeps a link text's own final newlines from the command substitution.
tr '\0' '\n' < "$listed" | LC_ALL=C sort -u | while IFS= read -r path; do
	if [ -L "$root/$path" ]; then
		text=$(readlink -- "$root/$path" && echo x) || exit 1
		hash=$(printf '%s' "${text%?x}" | git -C "$root" hash-object --stdin) || exit 1
		printf '%s\t%s\n' "$hash" "$path" >> "$links"
	elif [ -f "$root/$path" ]; then
		printf '%s\n' "$path"
	fi
done > "$paths" || fail "cannot hash a symbolic link"

(cd "$root" && git hash-object --stdin-paths) < "$paths" > "$hashes" || fail "git hash-object failed"
[ "$(wc -l < "$paths")" -eq "$(wc -l < "$hashes")" ] || fail "git hash-object returned too few hashes"

# -k2 with a tab separator keys on the whole path, a path holding a tab included.
tab=$(printf '\t')
{
	echo "workspace-review 1"
	{ paste -d '\t' "$hashes" "$paths" && cat "$links"; } | LC_ALL=C sort -t "$tab" -k2
} > "$next" || fail "cannot write $next"

# Renamed into place, so the commit check never reads a half-written stamp.
mv "$next" "$stamp" || fail "cannot write $stamp"
rm -f "$listed" "$paths" "$hashes" "$links"
exit 0
