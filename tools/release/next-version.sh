#!/bin/sh
# Computes the next plugin version from the committed changes since the last release tag and,
# with --write, stamps it into the files that carry it. It commits and tags nothing.

set -eu

plugin=plugins/pdex
manifest=$plugin/.claude-plugin/plugin.json
schema=$plugin/skills/init/references/config-schema.md
own_config=.claude/workflow.config.json
rule=$plugin/tools/eslint/agentic-comments.mjs

# The files --write stamps, one per line: the path, the ERE whose first match it replaces, and the
# replacement, where @V@ stands for the new version. The rule's line applies only when its copy
# changed (rule_moves below).
stamps="$manifest|\"version\"[[:space:]]*:[[:space:]]*\"[^\"]*\"|\"version\": \"@V@\"
$schema|\"configVersion\"[[:space:]]*:[[:space:]]*\"[^\"]*\"|\"configVersion\": \"@V@\"
$own_config|\"configVersion\"[[:space:]]*:[[:space:]]*\"[^\"]*\"|\"configVersion\": \"@V@\"
CHANGELOG.md|^## Unreleased\$|## @V@
$rule|^const VERSION = '[^']*';\$|const VERSION = '@V@';"

usage() {
	cat <<'USAGE'
Usage:
  tools/release/next-version.sh [--since <ref>] [--minor] [--major] [--version <x.y.z>] [--write]
  tools/release/next-version.sh --help

  --since <ref>      compare HEAD with <ref>; default: the latest v* tag reachable from HEAD,
                     or the whole history when there is none
  --minor            at least the next minor version: for a change the digit rule cannot see,
                     such as a new skill folder, a new command or the settings wiring
  --major            the next major version; refused before 1.0.0
  --version <x.y.z>  this version, such as 1.0.0; refused when it is not greater than the
                     current one; excludes --minor and --major
  --write            write the version; without it, only print it

Run from inside the repository. The digit is minor when a file init renders into a
project changed between <ref> and HEAD (the rendered= list in this script), else patch.

--write refuses a work tree whose tracked files differ from HEAD, then writes the new
version into each of these files (the stamps= list in this script):
USAGE
	printf '%s\n' "$stamps" | cut -d'|' -f1 | sed 's/^/  /'
	cat <<'USAGE'
The last one, the ESLint rule, only when its copy as install-rule.sh writes it, without
comments and without its VERSION line, differs between <ref> and HEAD.

Prints the version on the first line, then the reason and the next commands, with the
commit message lines the release commit needs.

Exit codes:
  0  version printed (and written with --write)
  1  usage error, a malformed --version, or --version with --minor or --major
  2  refused: not a git work tree, unreadable version, unknown <ref>, a tag whose version
     differs from plugin.json, --major before 1.0.0, a --version not greater than the
     current one, a first CHANGELOG.md heading other than "## Unreleased" or an empty one,
     or --write on a changed work tree
  3  a write failed; the files may be partly written
USAGE
}

die() { echo "next-version.sh: $1" >&2; exit "${2:-2}"; }
usage_error() { echo "next-version.sh: $1" >&2; usage >&2; exit 1; }

SINCE=""
WRITE=0
MAJOR=0
MINOR=0
SET=""
while [ $# -gt 0 ]; do
	case "$1" in
		--since) shift; [ $# -gt 0 ] || usage_error "--since needs a ref"; SINCE=$1 ;;
		--version) shift; [ $# -gt 0 ] || usage_error "--version needs x.y.z"; SET=$1 ;;
		--write) WRITE=1 ;;
		--minor) MINOR=1 ;;
		--major) MAJOR=1 ;;
		--help)  usage; exit 0 ;;
		*)       usage_error "unknown argument '$1'" ;;
	esac
	shift
done
if [ -n "$SET" ]; then
	[ "$MAJOR" -eq 0 ] && [ "$MINOR" -eq 0 ] || usage_error "--version excludes --minor and --major"
	printf '%s\n' "$SET" | grep -Eqx '(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)' ||
		usage_error "--version $SET is not x.y.z"
fi

root=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git work tree"
cd "$root"
git rev-parse --verify -q HEAD >/dev/null 2>&1 || die "no commit yet"

# The files init renders into a consuming project (plus the personal-setup template copied into a
# personal CLAUDE.md), one per line: a path prefix, then optionally a pattern a changed line must
# match to count, or with a leading `!` must not match: moving the configVersion stamp is no schema
# change, and slot template wording is a patch while its formatVersion is not.
rendered="$plugin/skills/init/stacks/|
$plugin/skills/init/references/config-schema.md|!configVersion
$plugin/skills/init/references/claude-md-sections.md|
$plugin/skills/init/references/workflow-block.md|
$plugin/hooks/hooks.json|
$plugin/skills/personal-setup/references/imprint.md|
$plugin/skills/init/references/slots/|formatVersion"

version_at() {
	git show "$1:$manifest" 2>/dev/null |
		sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)".*/\1/p' | head -1
}

current=$(version_at HEAD)
[ -n "$current" ] || die "no x.y.z version in $manifest at HEAD"

if [ -n "$SINCE" ]; then
	base=$(git rev-parse --verify -q "$SINCE^{commit}") || die "--since $SINCE is not a commit"
	label=$SINCE
elif tag=$(git describe --tags --abbrev=0 --match 'v*' HEAD 2>/dev/null); then
	base=$(git rev-parse --verify -q "$tag^{commit}")
	label=$tag
	[ "$tag" = "v$current" ] ||
		die "$manifest says $current but the last release tag is $tag; the version moves only here"
else
	# No release yet: every committed file counts, compared with the empty tree.
	base=$(git hash-object -t tree /dev/null)
	label="the first commit (no v* tag)"
fi

changelog=$(git show HEAD:CHANGELOG.md 2>/dev/null) || die "no CHANGELOG.md at HEAD"
first=$(printf '%s\n' "$changelog" | sed -n '/^## /{p;q;}')
[ "$first" = "## Unreleased" ] || die "CHANGELOG.md's first heading is '${first:-<none>}', not '## Unreleased'"
printf '%s\n' "$changelog" | awk '/^## /{ n++; next } n == 1 && NF { found = 1 } END { exit !found }' ||
	die "CHANGELOG.md's ## Unreleased section is empty"

hits=""
changed=$(git diff --name-only "$base" HEAD)
IFS='
'
for entry in $rendered; do
	prefix=${entry%%|*}
	pattern=${entry#*|}
	for path in $changed; do
		case "$path" in
			"$prefix"*) ;;
			*) continue ;;
		esac
		if [ -n "$pattern" ]; then
			# A markdown bullet (`+- item`) is content: drop the file headers by name, not by second character.
			lines=$(git diff "$base" HEAD -- "$path" | grep -E '^[-+]' | grep -Ev '^(\+\+\+|---) ' || true)
			[ -n "$lines" ] || continue
			case "$pattern" in
				!*) printf '%s\n' "$lines" | grep -qv "${pattern#!}" || continue ;;
				*)  printf '%s\n' "$lines" | grep -q "$pattern" || continue ;;
			esac
		fi
		hits="$hits
  $path"
	done
done
unset IFS

# version_gt <a> <b>: a is greater than b, both x.y.z, compared number by number.
version_gt() {
	_a=$1 _b=$2
	for _ in 1 2 3; do
		[ "${_a%%.*}" -gt "${_b%%.*}" ] && return 0
		[ "${_a%%.*}" -lt "${_b%%.*}" ] && return 1
		_a=${_a#*.} _b=${_b#*.}
	done
	return 1
}

# copy_sum <commit>: the checksum of the rule as install-rule.sh writes it (comments dropped with the
# same expression), without its VERSION line; the empty input's checksum when the commit has no rule.
copy_sum() { git show "$1:$rule" 2>/dev/null | sed '/^[ 	]*\/\//d' | grep -v '^const VERSION = ' | cksum; }
rule_moves=0
if git cat-file -e "HEAD:$rule" 2>/dev/null && [ "$(copy_sum "$base")" != "$(copy_sum HEAD)" ]; then
	rule_moves=1
fi

major=${current%%.*}
rest=${current#*.}
minor=${rest%%.*}
patch=${rest#*.}
if [ -n "$SET" ]; then
	version_gt "$SET" "$current" || die "--version $SET is not greater than $current"
	next=$SET
	reason="set with --version"
elif [ "$MAJOR" -eq 1 ]; then
	[ "$major" -ge 1 ] || die "--major is refused before 1.0.0; $current would ship as a minor"
	next="$((major + 1)).0.0"
	reason="major: asked with --major"
elif [ -n "$hits" ]; then
	next="$major.$((minor + 1)).0"
	reason="minor: files init renders into a project changed since $label:$hits"
elif [ "$MINOR" -eq 1 ]; then
	next="$major.$((minor + 1)).0"
	reason="minor: asked with --minor; no file init renders into a project changed since $label"
else
	next="$major.$minor.$((patch + 1))"
	reason="patch: no file init renders into a project changed since $label"
fi

# stamped: the lines of $stamps that --write applies.
stamped() { printf '%s\n' "$stamps" | awk -F'|' -v skip="$rule" -v moves="$rule_moves" 'moves == 1 || $1 != skip'; }

if [ "$WRITE" -eq 1 ]; then
	[ -z "$(git status --porcelain --untracked-files=no)" ] ||
		die "tracked files differ from HEAD; commit or stash them first"
	# stamp <file> <ERE> <replacement>: replaces the first match in the file, refusing a file without one.
	stamp() {
		awk -v re="$2" -v to="$3" '!done && match($0, re) { $0 = substr($0, 1, RSTART - 1) to substr($0, RSTART + RLENGTH); done = 1 } { print } END { exit !done }' \
			"$1" >"$1.next-version" || { rm -f "$1.next-version"; return 1; }
		mv "$1.next-version" "$1"
	}
	# Every file is checked before the first is written, so a refusal leaves them all as they were.
	while IFS='|' read -r file re to; do
		[ -f "$file" ] || die "no $file"
		grep -Eq -- "$re" "$file" || die "nothing in $file matches $re"
	done <<STAMPS
$(stamped)
STAMPS
	while IFS='|' read -r file re to; do
		stamp "$file" "$re" "${to%%@V@*}$next${to#*@V@}" || die "cannot write $file" 3
	done <<STAMPS
$(stamped)
STAMPS
fi

flags="${SINCE:+ --since $SINCE}${SET:+ --version $SET}"
[ "$MINOR" -eq 0 ] || flags="$flags --minor"
[ "$MAJOR" -eq 0 ] || flags="$flags --major"

echo "$next"
echo "$reason"
[ "$rule_moves" -eq 0 ] ||
	echo "the ESLint rule's copy changed since $label: --write sets its VERSION to $next"
echo ""
echo "Next:"
[ "$WRITE" -eq 1 ] || echo "  tools/release/next-version.sh$flags --write"
echo "  git switch -c release/v$next"
# The release commit stages config-schema.md, a skill file, for its configVersion alone: the review
# check takes any staged skill file, so the message carries both waiver lines the commit checks read.
echo "  git commit -a -m 'pdex $next' -m 'review: not run, release stamp: config-schema.md changes only its configVersion' -m 'eval: not run, release stamp: no skill instruction changes'"
echo "  open a pull request to dev and merge it"
echo "  git tag v$next <merge commit> && git push origin v$next"
echo "  open a pull request to dev that adds an empty ## Unreleased above ## $next"
