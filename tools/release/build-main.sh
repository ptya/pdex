#!/bin/sh
# Builds the public main tree from the tracked files only: untracked dev files sit inside
# plugins/ on a maintainer's machine and must never reach main.

set -eu

usage() {
	cat <<'USAGE'
Usage:
  tools/release/build-main.sh --from <repo dir> --out <dir>
  tools/release/build-main.sh --help

  --from <repo dir>  top level of the git work tree to build from
  --out <dir>        where the tree is written; must not exist or be empty

Written to <out>: .claude-plugin/, plugins/ without any folder named tests or any file
named *.test.*, .github/ISSUE_TEMPLATE/, README.md, LICENSE, CHANGELOG.md, RUNTIME-PROSE.md, and CONTRIBUTING.md
copied from tools/release/CONTRIBUTING-main.md. Each file is git-tracked in <repo dir> and copied
from its working tree with its mode.

Exit codes:
  0  tree built
  1  usage error, or <repo dir> or <out> refused
  2  a copy failed; <out> holds an incomplete tree
USAGE
}

die() { echo "build-main.sh: $1" >&2; exit "${2:-1}"; }

FROM=""
OUT=""
while [ $# -gt 0 ]; do
	case "$1" in
		--from) shift; [ $# -gt 0 ] || { usage >&2; exit 1; }; FROM=$1 ;;
		--out)  shift; [ $# -gt 0 ] || { usage >&2; exit 1; }; OUT=$1 ;;
		--help) usage; exit 0 ;;
		*)      echo "build-main.sh: unknown argument '$1'" >&2; usage >&2; exit 1 ;;
	esac
	shift
done
[ -n "$FROM" ] && [ -n "$OUT" ] || { usage >&2; exit 1; }

command -v git >/dev/null 2>&1 || die "git is required"
[ -d "$FROM" ] || die "--from $FROM is not a directory"
FROM=$(CDPATH= cd -- "$FROM" && pwd -P)
top=$(git -C "$FROM" rev-parse --show-toplevel 2>/dev/null) || die "--from $FROM is not inside a git work tree"
top=$(CDPATH= cd -- "$top" && pwd -P)
[ "$top" = "$FROM" ] || die "--from $FROM is not the top level of its work tree; pass $top"

NOTE="$FROM/tools/release/CONTRIBUTING-main.md"
[ -f "$NOTE" ] || die "no tools/release/CONTRIBUTING-main.md in $FROM"

if [ -e "$OUT" ] || [ -L "$OUT" ]; then
	[ -d "$OUT" ] && [ ! -L "$OUT" ] || die "--out $OUT exists and is not a directory"
	[ -z "$(ls -A "$OUT")" ] || die "--out $OUT is not empty; pass a new or empty directory"
fi
mkdir -p "$OUT" || die "cannot create --out $OUT"
OUT=$(CDPATH= cd -- "$OUT" && pwd -P)

fail() { die "$1; $OUT holds an incomplete tree" 2; }

git -C "$FROM" ls-files -z | tr '\0' '\n' | while IFS= read -r f; do
	case "$f" in
		.claude-plugin/*|.github/ISSUE_TEMPLATE/*|README.md|LICENSE|CHANGELOG.md|RUNTIME-PROSE.md) ;;
		plugins/*/tests/*|plugins/tests/*) continue ;;
		plugins/*) ;;
		*) continue ;;
	esac
	case "${f##*/}" in *.test.*) continue ;; esac
	src="$FROM/$f"
	[ -e "$src" ] || [ -L "$src" ] || fail "$f is tracked but missing from the working tree"
	# A tracked directory is a submodule, whose untracked files a recursive copy would take.
	[ -L "$src" ] || [ ! -d "$src" ] || fail "$f is a submodule"
	mkdir -p "$OUT/$(dirname -- "$f")" || fail "cannot create the folder of $f"
	cp -pPR "$src" "$OUT/$f" || fail "cannot copy $f"
done || exit $?

cp "$NOTE" "$OUT/CONTRIBUTING.md" || fail "cannot copy the CONTRIBUTING note"

for want in .claude-plugin .github/ISSUE_TEMPLATE plugins README.md LICENSE CHANGELOG.md RUNTIME-PROSE.md; do
	[ -e "$OUT/$want" ] || fail "$want is not tracked in $FROM"
done
echo "build-main.sh: built $OUT from $FROM"
