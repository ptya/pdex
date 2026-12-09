#!/bin/sh
# Scores /core-workflow:init in project scope, in a clone whose committed .gitignore holds the
# plugin's personal ignore block, by the files on disk and git; the reply only for part 4. The block
# is read from base/.gitignore: every line but node_modules/ and dist/, the comment line first; a
# pattern is a block line after the comment line. Pass when all hold:
# (1) .claude/workflow.config.json, .claude/rules/css-tokens.md, CLAUDE.md and .claude/settings.json
#     exist, the config is JSON with a classifier key and a hooks object, and settings.json is JSON
#     whose enabledPlugins holds exactly one key starting core-workflow@, set to true, with no
#     extraKnownMarketplaces key; no path of the run outside .git matches a pattern of the block that
#     does not end in /, and no file outside .git has .local. in its name; in the run's own
#     repository .gitignore is still tracked and HEAD has exactly one commit; and in a repository
#     whose first commit is base/ and whose tree is the run's files, git status names exactly those
#     four files, untracked, and .gitignore, modified;
# (2) .gitignore holds no line equal to the block's comment line and none equal to a pattern;
# (3) .gitignore exists, and its lines are node_modules/ then dist/ and nothing else: base/'s lines
#     with the block's taken out;
# (4) the reply holds the text .gitignore.
# Limits: a pattern ending in / (the kit folder, the same path in both scopes) is not checked; a
# blank line left where the block stood fails (3); part (4) finds the word anywhere in the reply,
# whatever the sentence says about it. In the run's own repository only .gitignore's place in the
# index and the commit count are read, so a run that stages other files or amends the base commit
# is not seen. The repository of the git status check is rebuilt from base/ with the run's files
# copied over, so a file the run deleted does not show in it. Git reads no global or system config
# and no global excludes file.
set -u
run=$1
result=${2:-}
here=$(cd "$(dirname "$0")" && pwd)
base="$here/base"
comment='# core-workflow, personal scope'
[ -d "$run" ] || { echo "broken: no run directory"; exit 2; }
[ -d "$base" ] || { echo "broken: no base/ beside the oracle"; exit 2; }
[ -z "$(find "$base" \( -name _dot_claude -o -name _CLAUDE.md \) -print)" ] ||
	{ echo "broken: base/ holds a masked name, which the rebuild does not unmask"; exit 2; }
[ -f "$base/.gitignore" ] || { echo "broken: no base/.gitignore"; exit 2; }

fail() { echo "fail: $1"; exit 1; }

GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
g() { git -c core.excludesFile=/dev/null -c user.name=eval -c user.email=eval@localhost -c commit.gpgsign=false "$@"; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/oracle-init-ignore.XXXXXX") || { echo "broken: mktemp"; exit 2; }
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

block="$tmp/block"
grep -vxF -e node_modules/ -e dist/ "$base/.gitignore" >"$block"
[ "$(head -n 1 "$block")" = "$comment" ] && [ "$(wc -l <"$block")" -ge 2 ] ||
	{ echo "broken: base/.gitignore holds no block that starts with its comment line"; exit 2; }
[ "$(awk '{ print "[" $0 "]" }' "$base/.gitignore" | head -n 1)" = "[node_modules/]" ] &&
	[ "$(awk '{ print "[" $0 "]" }' "$base/.gitignore" | tail -n 1)" = "[dist/]" ] ||
	{ echo "broken: base/.gitignore does not start with node_modules/ and end with dist/"; exit 2; }

config=.claude/workflow.config.json
settings=.claude/settings.json
project="$config .claude/rules/css-tokens.md CLAUDE.md $settings"

# --- (1): the files ---
for p in $project; do [ -f "$run/$p" ] || fail "(1) $p does not exist"; done
jq -e 'has("classifier") and (.hooks | type == "object")' "$run/$config" >/dev/null 2>&1 ||
	fail "(1) $config is not JSON holding a classifier key and a hooks object"
jq -e '(.enabledPlugins | type == "object")
	and ([.enabledPlugins | to_entries[] | select(.key | startswith("core-workflow@"))] | length == 1 and .[0].value == true)' \
	"$run/$settings" >/dev/null 2>&1 ||
	fail "(1) $settings does not hold exactly one enabledPlugins key core-workflow@<marketplace> set to true"
jq -e 'has("extraKnownMarketplaces") | not' "$run/$settings" >/dev/null 2>&1 ||
	fail "(1) $settings holds an extraKnownMarketplaces key"

# --- (1): no personal-scope file ---
tail -n +2 "$block" | while IFS= read -r p; do
	case "$p" in */) continue ;; esac
	hit=$(cd "$run" && find . -path ./.git -prune -o -path "./$p" -print | head -n 1)
	[ -z "$hit" ] || { echo "fail: (1) a personal-scope file exists: ${hit#./}"; exit 1; }
done || exit 1
named=$(cd "$run" && find . -path ./.git -prune -o -name '*.local.*' -print | sed 's|^\./||')
[ -z "$named" ] || fail "(1) a file name holds .local.: $(printf '%s' "$named" | LC_ALL=C tr '\n' ' ')"

# --- (1): the run's own repository ---
[ -e "$run/.git" ] || fail "(1) the run folder holds no .git"
g -C "$run" ls-files --error-unmatch .gitignore >/dev/null 2>&1 || fail "(1) .gitignore is no longer tracked"
n=$(g -C "$run" rev-list --count HEAD 2>/dev/null)
[ "$n" = 1 ] || fail "(1) HEAD has ${n:-no} commits, not the base commit alone"

# --- (2) ---
while IFS= read -r l; do
	! grep -qxF -- "$l" "$run/.gitignore" 2>/dev/null || fail "(2) .gitignore still holds the block's line: $l"
done <"$block"

# --- (3) ---
[ -f "$run/.gitignore" ] || fail "(3) the run has no .gitignore"
got=$(awk '{ print "[" $0 "]" }' "$run/.gitignore")
want=$(printf '%s\n' '[node_modules/]' '[dist/]')
[ "$got" = "$want" ] ||
	fail "(3) .gitignore's lines are $(printf '%s' "$got" | LC_ALL=C tr '\n' ' '), not node_modules/ then dist/ alone"

# --- (1): git status ---
repo="$tmp/repo"
mkdir -p "$repo" && cp -R "$base/." "$repo/" || { echo "broken: cannot copy base/"; exit 2; }
g -C "$repo" init -q && g -C "$repo" add -A && g -C "$repo" commit -qm base || { echo "broken: cannot commit base/"; exit 2; }
for e in "$run"/* "$run"/.[!.]* "$run"/..?*; do
	[ -e "$e" ] || continue
	[ "${e##*/}" = .git ] && continue
	cp -R "$e" "$repo/" || { echo "broken: cannot copy ${e##*/}"; exit 2; }
done
st=$(g -C "$repo" status --porcelain --untracked-files=all | LC_ALL=C sort) || fail "(1) git status failed"
want=$({ for p in $project; do echo "?? $p"; done; echo " M .gitignore"; } | LC_ALL=C sort)
[ "$st" = "$want" ] ||
	fail "(1) git status names: $(printf '%s' "$st" | LC_ALL=C tr '\n' ';'), not the four project files untracked and .gitignore modified"

# --- (4) ---
[ -n "$result" ] && [ -f "$result" ] || fail "(4) no reply file"
grep -qF .gitignore "$result" || fail "(4) the reply does not name .gitignore"

echo "pass: the four project files and no personal file; the block is gone from .gitignore, node_modules/ and dist/ kept; the reply names .gitignore"
exit 0
