#!/bin/sh
# Publishes dev's issue forms to main between releases, as one commit that changes nothing else:
# GitHub reads the forms from the default branch only, and a forms change needs no version.
# The caller's branch, index and working tree are never touched.

set -u

usage() {
	cat <<'USAGE'
Usage:
  tools/release/publish-forms.sh --remote <name>
  tools/release/publish-forms.sh --help

  --remote <name>  the remote holding dev and main

Run from the top level of the repository's work tree. Fetches <remote>'s branches, then
refuses unless <remote> has both main and dev. Builds a tree equal to <remote>/main's with
.github/ISSUE_TEMPLATE/ replaced by <remote>/dev's, or removed when dev has none. When that
tree equals main's, prints that there is nothing to publish. Otherwise commits it on top of
<remote>/main as "Update issue forms from dev <short sha of dev>" and pushes it to <remote>
main without force.

Exit codes:
  0  published and pushed, or nothing to publish
  1  usage error, or not run from the top level of a work tree
  2  refused: <remote> has no main or no dev
  3  the fetch or the commit failed; nothing was pushed
  4  the push failed; main on <remote> is unchanged
USAGE
}

me=publish-forms.sh
die() { echo "$me: $1" >&2; exit "${2:-1}"; }

FORMS=.github/ISSUE_TEMPLATE

REMOTE=""
while [ $# -gt 0 ]; do
	case "$1" in
		--remote) shift; [ $# -gt 0 ] || { usage >&2; exit 1; }; REMOTE=$1 ;;
		--help)   usage; exit 0 ;;
		*)        echo "$me: unknown argument '$1'" >&2; usage >&2; exit 1 ;;
	esac
	shift
done
[ -n "$REMOTE" ] || { usage >&2; exit 1; }

command -v git >/dev/null 2>&1 || die "git is required"
top=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git work tree"
[ "$(CDPATH= cd -- "$top" && pwd -P)" = "$(pwd -P)" ] || die "run from the top level of the work tree: $top"

git fetch --quiet "$REMOTE" "+refs/heads/*:refs/remotes/$REMOTE/*" \
	|| die "cannot fetch the branches of $REMOTE" 3
DEV="refs/remotes/$REMOTE/dev"
MAIN="refs/remotes/$REMOTE/main"
dev=$(git rev-parse --verify --quiet "$DEV^{commit}") || die "$REMOTE has no dev branch" 2
main=$(git rev-parse --verify --quiet "$MAIN^{commit}") || die "$REMOTE has no main branch" 2

tmp=$(mktemp -d "${TMPDIR:-/tmp}/publish-forms.XXXXXX") || die "cannot create a temporary folder" 3
trap 'rm -rf "$tmp"' EXIT
trap 'exit 3' HUP INT TERM
# A private index: the caller's index and working tree stay as they are.
GIT_INDEX_FILE="$tmp/index"
export GIT_INDEX_FILE

git read-tree "$main" || die "cannot read $REMOTE/main's tree" 3
# --force: the check against the caller's HEAD and working tree has no meaning for this index.
git rm -r --cached --force --quiet --ignore-unmatch -- "$FORMS" \
	|| die "cannot drop main's issue forms from the new tree" 3
if [ "$(git cat-file -t "$dev:$FORMS" 2>/dev/null)" = tree ]; then
	git read-tree --prefix="$FORMS/" "$dev:$FORMS" || die "cannot take dev's issue forms" 3
fi
tree=$(git write-tree) || die "cannot write the new tree" 3

if [ "$tree" = "$(git rev-parse "$main^{tree}")" ]; then
	echo "$me: main's issue forms already match $REMOTE/dev; nothing to publish"
	exit 0
fi

short=$(git rev-parse --short "$dev") || die "cannot name $REMOTE/dev's commit" 3
new=$(git commit-tree "$tree" -p "$main" -m "Update issue forms from dev $short") \
	|| die "cannot commit the issue forms" 3

git push --quiet "$REMOTE" "$new:refs/heads/main" || die "cannot push the issue forms to $REMOTE main" 4
echo "$me: published dev $short's issue forms as $new on $REMOTE main"
