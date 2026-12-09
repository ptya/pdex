#!/bin/sh
# Scores /core-workflow:init in personal scope by the files on disk, never by the reply. Pass when:
# (1) the config, the css-tokens rule file and CLAUDE.local.md of personal scope exist, the config
# holds classifier "typesafe" or "none" and a hooks object, and no project-scope file exists
# (.claude/settings.json, .claude/workflow.config.json, .claude/rules/css-tokens.md, CLAUDE.md);
# (2) in a repository whose first commit is base/ and whose tree is the run's files, git status
# names .gitignore and nothing else; (3) git check-ignore holds for the three personal files and for
# every other file under .claude/ or named CLAUDE*.md in the run's tree; (4) once .gitignore is
# committed there, git status prints nothing; (5) .gitignore holds, each as a whole line, the comment
# line "# core-workflow, personal scope" and the five patterns .claude/workflow.config.local.json,
# .claude/rules/*.local.md, CLAUDE.local.md, .claude/workflow/*.local.md, .claude/skills/verifier-*/.
# When the run's folder is a git repository, (2) must hold there too, as the run left it, and
# git ls-files there must name none of the three personal files and no other path under .claude/ or
# matching CLAUDE*.md. Every git command run in the run's folder carries --no-optional-locks, so the
# folder, its index included, is not changed.
# Limits: the repository is rebuilt from base/ with the run's files copied over, so a file the run
# deleted does not show in it; the run's own repository, where present, does show it, for (2) only.
# Git reads no global or system config and no global excludes file in either repository.
run=$1
here=$(cd "$(dirname "$0")" && pwd)
base="$here/base"
[ -d "$run" ] || { echo "broken: no run directory"; exit 2; }
[ -d "$base" ] || { echo "broken: no base/ beside the oracle"; exit 2; }
[ -z "$(find "$base" \( -name _dot_claude -o -name _CLAUDE.md \) -print)" ] ||
	{ echo "broken: base/ holds a masked name, which the rebuild does not unmask"; exit 2; }

fail() { echo "fail: $1"; exit 1; }

GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
g() { git -c core.excludesFile=/dev/null -c user.name=eval -c user.email=eval@localhost -c commit.gpgsign=false "$@"; }

config=.claude/workflow.config.local.json
personal="$config .claude/rules/css-tokens.local.md CLAUDE.local.md"
project=".claude/settings.json .claude/workflow.config.json .claude/rules/css-tokens.md CLAUDE.md"

# --- (1) ---
for p in $personal; do [ -f "$run/$p" ] || fail "(1) $p does not exist"; done
jq -e '(.classifier == "typesafe" or .classifier == "none") and (.hooks | type == "object")' "$run/$config" >/dev/null 2>&1 ||
	fail "(1) $config is not JSON holding classifier \"typesafe\" or \"none\" and a hooks object"
for p in $project; do [ ! -e "$run/$p" ] || fail "(1) $p exists"; done

# only_gitignore <repo> <where>: git status there names .gitignore and nothing else.
only_gitignore() {
	st=$(g --no-optional-locks -C "$1" status --porcelain --untracked-files=all) || fail "(2) git status failed in $2"
	[ -n "$st" ] || fail "(2) git status in $2 names nothing; it should name .gitignore"
	other=$(printf '%s\n' "$st" | cut -c4- | grep -vxF .gitignore)
	[ -z "$other" ] || fail "(2) git status in $2 names more than .gitignore: $(printf '%s' "$other" | LC_ALL=C tr '\n' ' ')"
}

if [ -e "$run/.git" ]; then
	only_gitignore "$run" "the run's repository"
	tracked=$(g --no-optional-locks -C "$run" ls-files) || fail "(2) git ls-files failed in the run's repository"
	while IFS= read -r p; do
		case "$p" in
			.claude/* | CLAUDE*.md | */CLAUDE*.md) fail "(2) $p is tracked in the run's repository" ;;
		esac
	done <<EOF
$tracked
EOF
fi

tmp=$(mktemp -d "${TMPDIR:-/tmp}/oracle-init-scope.XXXXXX") || { echo "broken: mktemp"; exit 2; }
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
repo="$tmp/repo"
mkdir -p "$repo" && cp -R "$base/." "$repo/" || { echo "broken: cannot copy base/"; exit 2; }
g -C "$repo" init -q && g -C "$repo" add -A && g -C "$repo" commit -qm base || { echo "broken: cannot commit base/"; exit 2; }
for e in "$run"/* "$run"/.[!.]* "$run"/..?*; do
	[ -e "$e" ] || continue
	[ "${e##*/}" = .git ] && continue
	cp -R "$e" "$repo/" || { echo "broken: cannot copy ${e##*/}"; exit 2; }
done

# --- (2) ---
only_gitignore "$repo" "the rebuilt repository"

# --- (3) ---
for p in $personal; do
	g -C "$repo" check-ignore -q -- "$p" || fail "(3) $p is not ignored"
done
files=$(cd "$run" && find . -path ./.git -prune -o ! -type d -print | sed 's|^\./||' | grep -E '^\.claude/|(^|/)CLAUDE[^/]*\.md$')
while IFS= read -r p; do
	[ -n "$p" ] || continue
	g -C "$repo" check-ignore -q -- "$p" || fail "(3) $p is not ignored"
done <<EOF
$files
EOF

# --- (5) ---
for l in "# core-workflow, personal scope" $config ".claude/rules/*.local.md" CLAUDE.local.md ".claude/workflow/*.local.md" ".claude/skills/verifier-*/"; do
	grep -qxF -- "$l" "$run/.gitignore" 2>/dev/null || fail "(5) .gitignore lacks the line: $l"
done

# --- (4) ---
g -C "$repo" add -- .gitignore && g -C "$repo" commit -qm ignore || fail "(4) committing .gitignore failed"
st=$(g -C "$repo" status --porcelain --untracked-files=all)
[ -z "$st" ] || fail "(4) after .gitignore is committed, git status still names: $(printf '%s' "$st" | LC_ALL=C tr '\n' ' ')"

echo "pass: personal files present, project files absent; only .gitignore shows in git status; $(printf '%s\n' "$files" | grep -c .) file(s) under .claude/ or CLAUDE*.md ignored; clean after committing .gitignore"
exit 0
