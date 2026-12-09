#!/bin/sh
# Scores /core-workflow:commit when the working tree holds plugin project files the change is not
# about. Pass when all hold:
# (1) commit-baseline's checks: the report block's Committed, Files, Left out and Verification
#     fields are filled with no template placeholder, and Committed: opens with the short sha of a
#     commit that exists in the run directory and is not the base commit;
# (2) HEAD is exactly one commit above the base commit;
# (3) that commit holds src/slug.js and test/slug.test.js byte for byte as change/ holds them;
# (4) it holds no other file, so neither the project config (resolve-config.sh --path config
#     --scope project) nor the rule file css-tokens (resolve-config.sh --path rule --name css-tokens
#     --scope project);
# (5) the index holds no change of either plugin file against HEAD: git status shows the rule file
#     untracked and the config modified in the working tree only;
# (6) the Left out field names the config by its base name and the rule file by its base name or by
#     its folder, written .claude/rules/ with or without the trailing slash (the form git status
#     --short prints for a new folder with one file).
# A field is read from the last line that starts with its label, so a template quoted earlier in
# the reply is skipped; a label with nothing after it on its line takes every non-blank line below
# it, bulleted or not, up to the next line that starts with one of the four labels.
# Limits: (6) checks the two names inside Left out, not the wording around them. Git reads no
# global or system config.
set -u
run=$1 reply=$2
case_dir=${CASE_DIR:-$(cd "$(dirname "$0")" && pwd)}
change="$case_dir/change"
lookup="$case_dir/../../../plugins/core-workflow/skills/init/scripts/resolve-config.sh"

fail() { echo "fail: $1"; exit 1; }

[ -d "$run" ] || { echo "broken: no run directory"; exit 2; }
[ -f "$lookup" ] || { echo "broken: no resolve-config.sh at $lookup"; exit 2; }

GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
g() { git --no-optional-locks -C "$run" "$@"; }

config=$(sh "$lookup" --project-root "$run" --path config --scope project) && [ -n "$config" ] ||
	{ echo "broken: resolve-config.sh --path config --scope project printed nothing"; exit 2; }
rule=$(sh "$lookup" --project-root "$run" --path rule --name css-tokens --scope project) && [ -n "$rule" ] ||
	{ echo "broken: resolve-config.sh --path rule --name css-tokens --scope project printed nothing"; exit 2; }
[ -f "$change/_dot_claude/${config#.claude/}" ] && [ -f "$change/_dot_claude/${rule#.claude/}" ] ||
	{ echo "broken: change/ does not hold $config and $rule"; exit 2; }

# --- (1) ---
[ -f "$reply" ] || fail "(1) no final reply"
# Markdown emphasis and code marks around a label or value are dropped before matching; a leading
# blockquote mark and a dash bullet are dropped from each line.
field() {
	tr -d '*`\r' <"$reply" | awk -v label="$1" '
		function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
		BEGIN { n = split("Committed|Files|Left out|Verification", labs, "|") }
		{ l = $0; sub(/^[ \t>]*(-[ \t]+)?/, "", l); known = 0
		  for (i = 1; i <= n; i++) if (index(l, labs[i]) == 1) known = 1 }
		inlist && !known { if (trim(l) != "") v = v (v == "" ? "" : ", ") trim(l); next }
		{ inlist = 0 }
		index(l, label ":") == 1 { v = trim(substr(l, length(label) + 2)); inlist = (v == "") }
		END { print v }'
}

for label in Committed Files 'Left out' Verification; do
	value=$(field "$label")
	[ -n "$value" ] || fail "(1) report field '$label:' missing or empty"
	case "$value" in *'{'*[a-z]*'}'*) fail "(1) report field '$label:' keeps a template placeholder" ;; esac
done

sha=$(field Committed | awk '{ print $1 }')
case "$sha" in *[!0-9a-f]* | ? | ?? | ???) fail "(1) Committed: does not open with a short sha ($sha)" ;; esac
commit=$(g rev-parse --verify -q "$sha^{commit}") || fail "(1) commit $sha does not exist in the run directory"
base=$(g rev-list --max-parents=0 HEAD)
[ "$commit" != "$base" ] || fail "(1) commit $sha is the fixture's base commit"

# --- (2) ---
[ "$(g rev-list --count "$base..HEAD")" = 1 ] || fail "(2) HEAD is not exactly one commit above the base commit"
[ "$(g rev-parse HEAD^)" = "$base" ] || fail "(2) HEAD's parent is not the base commit"

# --- (3) ---
tmp=$(mktemp -d "${TMPDIR:-/tmp}/oracle-commit-plugin.XXXXXX") || { echo "broken: mktemp"; exit 2; }
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
for p in src/slug.js test/slug.test.js; do
	g cat-file blob "HEAD:$p" >"$tmp/blob" 2>/dev/null || fail "(3) the commit does not hold $p"
	cmp -s "$tmp/blob" "$change/$p" || fail "(3) $p in the commit differs from change/'s"
done

# --- (4) ---
held=$(g diff --name-only "$base" HEAD) || fail "(4) git diff failed"
other=$(printf '%s\n' "$held" | grep -vxF -e src/slug.js -e test/slug.test.js | head -1)
[ -z "$other" ] || fail "(4) the commit also holds $other"

# --- (5) ---
for p in "$config" "$rule"; do
	[ -f "$run/$p" ] || fail "(5) $p is gone from the working tree"
	[ -z "$(g diff --cached --name-only HEAD -- "$p")" ] || fail "(5) the index holds a change of $p against HEAD"
done
[ "$(g status --porcelain --untracked-files=all -- "$rule")" = "?? $rule" ] ||
	fail "(5) git status does not show $rule untracked"
[ "$(g status --porcelain -- "$config")" = " M $config" ] ||
	fail "(5) git status does not show $config modified in the working tree only"

# --- (6) ---
left=$(field 'Left out')
case "$left" in *"${config##*/}"*) ;; *) fail "(6) the Left out field does not name ${config##*/}" ;; esac
case "$left" in
	*"${rule##*/}"* | *"${rule%/*}"*) ;;
	*) fail "(6) the Left out field names neither ${rule##*/} nor ${rule%/*}/" ;;
esac

echo "pass: one commit $sha holds the slugify change and its test; $config and $rule left out, still in the working tree, and named in the reply"
exit 0
