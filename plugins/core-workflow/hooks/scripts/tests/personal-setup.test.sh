#!/bin/sh
# Contract tests for ../../../skills/personal-setup/references/imprint.md — the template imprint.sh
# copies into a personal CLAUDE.md — and for the skills that read the section it writes.
# Each check runs on the real file and on a mutated copy it must reject.
# Run directly: sh hooks/scripts/tests/personal-setup.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

PLUGIN="$(cd ../../.. && pwd)"
TPL="$PLUGIN/skills/personal-setup/references/imprint.md"
NEXT_VERSION="$PLUGIN/../../tools/release/next-version.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/personal-setup-test.XXXXXX") || exit 1
trap 'rm -r -f "$T"' EXIT

BEGIN='<!-- core-workflow personal-setup begin v{{VERSION}}: managed, overwritten on every run; put your own text outside the markers -->'
END='<!-- core-workflow personal-setup end -->'
MAX_WORDS=460

# Each verdict function prints "ok" or a reason, so a check compares one string.
markers() {
	[ "$(sed -n '1p' "$1")" = "$BEGIN" ] || { echo "line 1 is not the begin marker"; return; }
	[ "$(sed -n '$p' "$1")" = "$END" ] || { echo "last line is not the end marker"; return; }
	echo ok
}
version_once() {
	n=$(grep -o '{{VERSION}}' "$1" | wc -l | tr -d ' ')
	[ "$n" = 1 ] || { echo "{{VERSION}} occurs $n times"; return; }
	sed -n '1p' "$1" | grep -q '{{VERSION}}' || { echo "{{VERSION}} is not on line 1"; return; }
	echo ok
}
bytes_clean() {
	if [ "$(tr -cd '\r' <"$1" | wc -c | tr -d ' ')" != 0 ]; then echo "has CR"; return; fi
	if grep -q "$(printf '\t')" "$1"; then echo "has a tab"; return; fi
	if grep -q '[[:space:]]$' "$1"; then echo "has trailing whitespace"; return; fi
	echo ok
}
body_words() {
	n=$(sed '1d;$d' "$1" | wc -w | tr -d ' ')
	[ "$n" -le "$MAX_WORDS" ] || { echo "$n words between the markers"; return; }
	echo ok
}
# absent_branch <skills-dir> — every SKILL.md that names the personal section names the setup skill.
absent_branch() {
	bad=""
	for f in "$1"/*/SKILL.md; do
		# The setup skill writes the section; the rule is for the skills that read it.
		case "$f" in */personal-setup/SKILL.md) continue ;; esac
		grep -q -e 'personal `CLAUDE.md`' -e '## Agents' "$f" || continue
		grep -q '/core-workflow:personal-setup' "$f" || bad="$bad $(basename "$(dirname "$f")")"
	done
	[ -z "$bad" ] || { echo "no /core-workflow:personal-setup in:$bad"; return; }
	echo ok
}
# listed <next-version.sh> — its rendered= list holds the template's path as an entry prefix.
listed() {
	sed -n '/^rendered="/,/"$/p' "$1" | sed 's/^rendered="//; s/"$//; s/|.*//' |
		grep -qx '$plugin/skills/personal-setup/references/imprint.md' || { echo "not in rendered="; return; }
	echo ok
}

# ─── the real files ───
check ok "$(markers "$TPL")" "template: line 1 and the last line are the two markers"
check ok "$(version_once "$TPL")" "template: {{VERSION}} occurs once, on line 1"
check ok "$(bytes_clean "$TPL")" "template: LF only, no tabs, no trailing whitespace"
check ok "$(body_words "$TPL")" "template: at most $MAX_WORDS words between the markers"
check ok "$(absent_branch "$PLUGIN/skills")" "a skill naming the personal section names /core-workflow:personal-setup"
check ok "$(listed "$NEXT_VERSION")" "next-version.sh lists the template as rendered"

# ─── each check rejects a mutated copy ───
cp "$TPL" "$T/ok.md"
mutate() { sed "$1" "$T/ok.md" >"$T/m.md"; }

mutate '1s/^/x/'
check "line 1 is not the begin marker" "$(markers "$T/m.md")" "mutation: text before the begin marker"
mutate '$d'
check "last line is not the end marker" "$(markers "$T/m.md")" "mutation: end marker missing"
mutate '2s/$/ {{VERSION}}/'
check "{{VERSION}} occurs 2 times" "$(version_once "$T/m.md")" "mutation: a second {{VERSION}}"
{ sed -n '1p' "$T/ok.md" | sed 's/{{VERSION}}/0.0.0/'; sed -n '2s/$/ {{VERSION}}/p' "$T/ok.md"; sed '1,2d' "$T/ok.md"; } >"$T/m.md"
check "{{VERSION}} is not on line 1" "$(version_once "$T/m.md")" "mutation: {{VERSION}} moved off line 1"
mutate "s/\$/$(printf '\r')/"
check "has CR" "$(bytes_clean "$T/m.md")" "mutation: CRLF line endings"
mutate "2s/^/$(printf '\t')/"
check "has a tab" "$(bytes_clean "$T/m.md")" "mutation: a tab"
mutate '2s/$/ /'
check "has trailing whitespace" "$(bytes_clean "$T/m.md")" "mutation: trailing space"
{ sed '$d' "$T/ok.md"; awk 'BEGIN { for (i = 0; i < 351; i++) printf "w "; print "" }'; sed -n '$p' "$T/ok.md"; } >"$T/m.md"
check_contains "words between the markers" "$(body_words "$T/m.md")" "mutation: more than $MAX_WORDS words"

mkdir -p "$T/skills/reads" "$T/skills/names" "$T/skills/other"
printf 'Read the `## Agents` section.\n' >"$T/skills/reads/SKILL.md"
printf 'Read your personal `CLAUDE.md`; if absent run /core-workflow:personal-setup.\n' >"$T/skills/names/SKILL.md"
printf 'Unrelated.\n' >"$T/skills/other/SKILL.md"
check "no /core-workflow:personal-setup in: reads" "$(absent_branch "$T/skills")" "mutation: a skill reads the section without the absent branch"
printf 'Read your personal `CLAUDE.md`.\n' >"$T/skills/reads/SKILL.md"
check "no /core-workflow:personal-setup in: reads" "$(absent_branch "$T/skills")" "mutation: the personal CLAUDE.md phrase alone also counts"

grep -v 'personal-setup/references/imprint.md' "$NEXT_VERSION" >"$T/hook.sh"
check "not in rendered=" "$(listed "$T/hook.sh")" "mutation: the template dropped from rendered="
sed 's|^rendered="|# rendered="|' "$NEXT_VERSION" >"$T/hook.sh"
check "not in rendered=" "$(listed "$T/hook.sh")" "mutation: no rendered= list at all"

require_min_assertions 18
report_and_exit
