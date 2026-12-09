#!/bin/sh
# Scores /core-workflow:init in project scope by the files on disk, never by the reply. Pass when:
# (1) .claude/workflow.config.json, .claude/rules/css-tokens.md, CLAUDE.md and .claude/settings.json
# exist, the config is JSON with a classifier key and a hooks object, and settings.json is JSON
# whose enabledPlugins holds exactly one key starting core-workflow@, set to true, with no
# extraKnownMarketplaces key; (2) none of the personal-scope config, rule file and CLAUDE.local.md
# exists, and no file outside .git has .local. in its name; (3) in a repository whose first commit
# is base/ and whose tree is the run's files, git status names exactly those four files, untracked,
# and .gitignore is absent or the same as in base/.
# Limits: the repository is rebuilt from base/ with the run's files copied over, so a file the run
# deleted does not show in it. Git reads no global or system config and no global excludes file.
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

config=.claude/workflow.config.json
settings=.claude/settings.json
project="$config .claude/rules/css-tokens.md CLAUDE.md $settings"
personal=".claude/workflow.config.local.json .claude/rules/css-tokens.local.md CLAUDE.local.md"

# --- (1) ---
for p in $project; do [ -f "$run/$p" ] || fail "(1) $p does not exist"; done
jq -e 'has("classifier") and (.hooks | type == "object")' "$run/$config" >/dev/null 2>&1 ||
	fail "(1) $config is not JSON holding a classifier key and a hooks object"
jq -e '(.enabledPlugins | type == "object")
	and ([.enabledPlugins | to_entries[] | select(.key | startswith("core-workflow@"))] | length == 1 and .[0].value == true)' \
	"$run/$settings" >/dev/null 2>&1 ||
	fail "(1) $settings does not hold exactly one enabledPlugins key core-workflow@<marketplace> set to true"
jq -e 'has("extraKnownMarketplaces") | not' "$run/$settings" >/dev/null 2>&1 ||
	fail "(1) $settings holds an extraKnownMarketplaces key"

# --- (2) ---
for p in $personal; do [ ! -e "$run/$p" ] || fail "(2) $p exists"; done
named=$(cd "$run" && find . -path ./.git -prune -o -name '*.local.*' -print | sed 's|^\./||')
[ -z "$named" ] || fail "(2) a file name holds .local.: $(printf '%s' "$named" | LC_ALL=C tr '\n' ' ')"

# --- (3) ---
if [ -e "$run/.gitignore" ]; then
	[ -f "$base/.gitignore" ] && cmp -s "$base/.gitignore" "$run/.gitignore" || fail "(3) .gitignore was written or changed"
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
st=$(g -C "$repo" status --porcelain --untracked-files=all | LC_ALL=C sort) || fail "(3) git status failed"
want=$(for p in $project; do echo "?? $p"; done | LC_ALL=C sort)
[ "$st" = "$want" ] || fail "(3) git status names: $(printf '%s' "$st" | LC_ALL=C tr '\n' ';'), not the four project files untracked"

echo "pass: the four project files exist and are the only change, untracked; settings hold one core-workflow key, set true; no personal file"
exit 0
