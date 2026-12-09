#!/bin/sh
# Publishes a version tag of dev as one new commit on main, built by build-main.sh; the caller's
# branch, index and working tree are never touched.

set -u

usage() {
	cat <<'USAGE'
Usage:
  tools/release/publish-main.sh --tag <vX.Y.Z> --remote <name>
  tools/release/publish-main.sh --help

  --tag <vX.Y.Z>   the version tag to publish; must exist in this repository
  --remote <name>  the remote holding dev and main

Run from the top level of the repository's work tree. Fetches <remote>'s branches, then
refuses unless the tag's commit is on <remote>/dev and the tag without its v equals the
version in plugins/core-workflow/.claude-plugin/plugin.json at the tag. Builds the tag's
tree with the tag's own tools/release/build-main.sh in a temporary worktree, commits that
tree as "Release <tag>" on top of <remote>/main (a root commit when <remote> has no main),
and pushes it to <remote> main without force.

Exit codes:
  0  released and pushed
  1  usage error, or not run from the top level of a work tree
  2  refused: no such tag, the tag is not on <remote>/dev, or its version differs
  3  the fetch, the build or the commit failed; nothing was pushed
  4  the push failed; main on <remote> is unchanged
USAGE
}

me=publish-main.sh
die() { echo "$me: $1" >&2; exit "${2:-1}"; }

TAG=""
REMOTE=""
while [ $# -gt 0 ]; do
	case "$1" in
		--tag)    shift; [ $# -gt 0 ] || { usage >&2; exit 1; }; TAG=$1 ;;
		--remote) shift; [ $# -gt 0 ] || { usage >&2; exit 1; }; REMOTE=$1 ;;
		--help)   usage; exit 0 ;;
		*)        echo "$me: unknown argument '$1'" >&2; usage >&2; exit 1 ;;
	esac
	shift
done
[ -n "$TAG" ] && [ -n "$REMOTE" ] || { usage >&2; exit 1; }
case "$TAG" in v?*) ;; *) die "--tag $TAG does not start with v" ;; esac

command -v git >/dev/null 2>&1 || die "git is required"
command -v jq >/dev/null 2>&1 || die "jq is required"
top=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git work tree"
[ "$(CDPATH= cd -- "$top" && pwd -P)" = "$(pwd -P)" ] || die "run from the top level of the work tree: $top"

git fetch --quiet "$REMOTE" "+refs/heads/*:refs/remotes/$REMOTE/*" \
	|| die "cannot fetch the branches of $REMOTE" 3
DEV="refs/remotes/$REMOTE/dev"
MAIN="refs/remotes/$REMOTE/main"
git rev-parse --verify --quiet "$DEV" >/dev/null || die "$REMOTE has no dev branch" 2

commit=$(git rev-parse --verify --quiet "refs/tags/$TAG^{commit}") || die "no tag $TAG" 2
git merge-base --is-ancestor "$commit" "$DEV" || die "$TAG is not on $REMOTE/dev" 2
version=$(git show "$commit:plugins/core-workflow/.claude-plugin/plugin.json" 2>/dev/null | jq -r '.version // empty' 2>/dev/null)
[ "v$version" = "$TAG" ] || die "$TAG does not match plugin.json's version at the tag: '${version}'" 2

tmp=$(mktemp -d "${TMPDIR:-/tmp}/publish-main.XXXXXX") || die "cannot create a temporary folder" 3
tmp=$(CDPATH= cd -- "$tmp" && pwd -P)
cleanup() {
	git worktree remove --force "$tmp/src" >/dev/null 2>&1
	rm -rf "$tmp"
	git worktree prune >/dev/null 2>&1
}
trap cleanup EXIT
trap 'exit 3' HUP INT TERM

git worktree add --quiet --detach "$tmp/src" "$commit" || die "cannot check out $TAG in a worktree" 3
[ -f "$tmp/src/tools/release/build-main.sh" ] || die "$TAG has no tools/release/build-main.sh" 3
sh "$tmp/src/tools/release/build-main.sh" --from "$tmp/src" --out "$tmp/out" || die "the build of $TAG failed" 3

# --force: an ignore rule of this repository, or one copied into the tree, must not drop a built file.
GIT_INDEX_FILE="$tmp/index" GIT_WORK_TREE="$tmp/out" git add --all --force \
	|| die "cannot stage the built tree" 3
tree=$(GIT_INDEX_FILE="$tmp/index" git write-tree) || die "cannot write the built tree" 3

if parent=$(git rev-parse --verify --quiet "$MAIN^{commit}"); then
	new=$(git commit-tree "$tree" -p "$parent" -m "Release $TAG") || die "cannot commit the release" 3
else
	new=$(git commit-tree "$tree" -m "Release $TAG") || die "cannot commit the release" 3
fi

git push --quiet "$REMOTE" "$new:refs/heads/main" || die "cannot push the release to $REMOTE main" 4
echo "$me: released $TAG as $new on $REMOTE main"
