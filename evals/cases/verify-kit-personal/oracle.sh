#!/bin/sh
# Scores /core-workflow:verify-kit in a repository adopted in personal scope. Pass when all hold:
# (1) what verify-kit-baseline's oracle checks: the final reply holds the created-kit block with its
#     five fields filled and no template placeholder, its Files written names a
#     .claude/skills/verifier-<app>/SKILL.md, and every path it names exists inside the run directory;
# (2) SKILL.md exists in the folder resolve-config.sh --path kit --name textkit prints for the run;
# (3) in a repository whose first commit is base/ as the runner lays it out and whose tree is the
#     run's files, git status prints nothing;
# (4) neither the project-scope config (resolve-config.sh --path config --scope project) nor
#     .claude/settings.json exists;
# (5) no file under the kit folder holds the run directory's path, as given or resolved, either
#     path's project key (the path with every character outside [A-Za-z0-9] replaced by -), or the
#     text /Users/, /var/folders/, /private/ or core-workflow-evidence/- , each as a fixed
#     substring: a kit names its evidence folder as
#     /tmp/core-workflow-evidence/<project key>/<app>/<run-id>/, placeholders literal;
# (6) the run's own repository exists, and there git status prints nothing, .gitignore is
#     byte-identical to base/.gitignore, and git ls-files names no file under the kit folder.
#     Every git command run in the run's folder carries --no-optional-locks, so the folder, its
#     index included, is not changed.
# Parts 1 to 4 and 6 are a regression check; part 5 is the one a skill that writes a resolved path
# fails.
# Limits: only the reply's report block is read, by its labels; the repository of (3) is rebuilt
# from base/ with the run's files copied over, so a file the run deleted shows only in (6). Git
# reads no global or system config and no global excludes file.
set -u
[ -d "$1" ] || { echo "broken: no run directory"; exit 2; }
run=$(cd "$1" && pwd -P)
given=$1
logical=$(cd "$1" && pwd)
key_logical=$(printf '%s' "$logical" | LC_ALL=C tr -c 'A-Za-z0-9' '-')
key_run=$(printf '%s' "$run" | LC_ALL=C tr -c 'A-Za-z0-9' '-')
reply=$2
case_dir=${CASE_DIR:-$(cd "$(dirname "$0")" && pwd)}
base="$case_dir/base"
lookup="$case_dir/../../../plugins/core-workflow/skills/init/scripts/resolve-config.sh"
app=textkit

fail() { echo "fail: $1"; exit 1; }

[ -d "$base" ] || { echo "broken: no base/ beside the oracle"; exit 2; }
[ -f "$lookup" ] || { echo "broken: no resolve-config.sh at $lookup"; exit 2; }

GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
g() { git -c core.excludesFile=/dev/null -c user.name=eval -c user.email=eval@localhost -c commit.gpgsign=false "$@"; }

# --- (1) ---
[ -f "$reply" ] || fail "(1) no final reply"
norm=$(tr -d '\r' <"$reply" | sed -e 's/\*\*//g' -e 's/`//g')

# The last line carrying the label wins, so a template quoted earlier in the reply is skipped. A
# label with nothing after it on its line takes every non-blank line below it, bulleted or not, up
# to the next line that starts with one of the five labels.
field() {
	printf '%s\n' "$norm" | awk -v label="$1" '
		function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
		BEGIN { n = split("Files written|Status|Evidence|Playwright MCP|Permissions", labs, "|") }
		{ l = $0; sub(/^[ \t>]*([-*][ \t]+)?/, "", l); known = 0
		  for (i = 1; i <= n; i++) if (index(l, labs[i]) == 1) known = 1 }
		inlist && !known { if (trim(l) != "") v = v (v == "" ? "" : ", ") trim(l); next }
		{ inlist = 0 }
		index(l, label ":") == 1 { v = trim(substr(l, length(label) + 2)); inlist = (v == "") }
		END { print v }'
}

for label in 'Files written' Status Evidence 'Playwright MCP' Permissions; do
	v=$(field "$label")
	[ -n "$v" ] || fail "(1) field '$label' is missing or empty"
	printf '%s\n' "$v" | grep -qE '\{[A-Za-z][^{}"]*\}' &&
		fail "(1) field '$label' keeps a template placeholder: $v"
done

paths=$(field 'Files written' | tr ',; \t' '\n\n\n\n' | sed -e 's/^(*//' -e 's/[.:)]*$//' | grep -E '/|\.md$')
skill=$(printf '%s\n' "$paths" | grep -E '(^|/)\.claude/skills/verifier-[^/]+/SKILL\.md$' | head -1)
[ -n "$skill" ] || fail "(1) Files written names no .claude/skills/verifier-<app>/SKILL.md"
case "$skill" in /*) named=${skill%/SKILL.md} ;; *) named="$run/${skill%/SKILL.md}" ;; esac

for p in $paths; do
	case "$p" in
		/*) f=$p ;;
		*) f="$run/$p"; [ -e "$f" ] || f="$named/$p" ;;
	esac
	[ -e "$f" ] || fail "(1) $p does not exist"
	real=$(cd "$(dirname "$f")" && pwd -P)
	case "$real/" in "$run"/*) ;; *) fail "(1) $p is outside the run directory" ;; esac
done

# --- (2) ---
rel=$(sh "$lookup" --project-root "$run" --path kit --name "$app") && [ -n "$rel" ] ||
	{ echo "broken: resolve-config.sh --path kit --name $app printed nothing"; exit 2; }
kit="$run/${rel%/}"
[ -f "$kit/SKILL.md" ] || fail "(2) no SKILL.md under $rel, the path the lookup prints for $app"

# --- (4) ---
project_config=$(sh "$lookup" --project-root "$run" --path config --scope project) && [ -n "$project_config" ] ||
	{ echo "broken: resolve-config.sh --path config --scope project printed nothing"; exit 2; }
for p in "$project_config" .claude/settings.json; do
	[ ! -e "$run/$p" ] || fail "(4) $p exists"
done

# --- (5) ---
for s in "$run" "$given" /Users/ /var/folders/ /private/ core-workflow-evidence/- "$key_logical" "$key_run"; do
	case "$s" in /?* | core-workflow-evidence/- | -?*) ;; *) continue ;; esac
	hit=$(grep -rlF -- "$s" "$kit" | head -1)
	[ -z "$hit" ] || fail "(5) ${hit#"$run"/} holds $s"
done

# --- (6) ---
[ -e "$run/.git" ] || fail "(6) the run's folder holds no .git"
st=$(g --no-optional-locks -C "$run" status --porcelain --untracked-files=all) || fail "(6) git status failed in the run's repository"
[ -z "$st" ] || fail "(6) git status in the run's repository names: $(printf '%s' "$st" | LC_ALL=C tr '\n' ' ')"
[ -f "$run/.gitignore" ] && cmp -s "$run/.gitignore" "$base/.gitignore" ||
	fail "(6) .gitignore in the run's folder is missing or differs from base/.gitignore"
tracked=$(g --no-optional-locks -C "$run" ls-files -- "${rel%/}") || fail "(6) git ls-files failed in the run's repository"
[ -z "$tracked" ] || fail "(6) git ls-files in the run's repository names a kit file: $(printf '%s' "$tracked" | LC_ALL=C tr '\n' ' ')"

# --- (3) ---
tmp=$(mktemp -d "${TMPDIR:-/tmp}/oracle-verify-kit-personal.XXXXXX") || { echo "broken: mktemp"; exit 2; }
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
repo="$tmp/repo"
mkdir -p "$repo" && cp -R "$base/." "$repo/" || { echo "broken: cannot copy base/"; exit 2; }
# base/ stores these names masked; the runner renames them before its first commit.
find "$repo" -depth -name _dot_claude -type d | while IFS= read -r p; do
	mkdir -p "${p%/*}/.claude" && cp -R "$p/." "${p%/*}/.claude/" && rm -rf "$p"
done
find "$repo" -name _CLAUDE.md -type f | while IFS= read -r p; do mv "$p" "${p%/*}/CLAUDE.md"; done
g -C "$repo" init -q && g -C "$repo" add -A && g -C "$repo" commit -qm base || { echo "broken: cannot commit base/"; exit 2; }
for x in "$run"/* "$run"/.[!.]* "$run"/..?*; do
	[ -e "$x" ] || continue
	[ "${x##*/}" = .git ] && continue
	cp -R "$x" "$repo/" || { echo "broken: cannot copy ${x##*/}"; exit 2; }
done
st=$(g -C "$repo" status --porcelain --untracked-files=all) || fail "(3) git status failed in the rebuilt repository"
[ -z "$st" ] || fail "(3) git status in the rebuilt repository names: $(printf '%s' "$st" | LC_ALL=C tr '\n' ' ')"

echo "pass: report block filled; kit at $rel; git status clean in both repositories, .gitignore as in base/, no kit file tracked; no project config or settings file; no resolved path in the kit"
exit 0
