#!/bin/sh
# The plugin's function-hook mod (hooks/mods/) — validated and tested by Claude Code itself:
# `claude plugin validate` holds the module to what the engine will load, and `claude plugin test`
# runs its *.test.ts files against the engine. Both need the `claude` binary; without it this file
# says SKIP rather than passing on nothing.
#
# `claude plugin test <dir>` runs every *.test.ts under <dir>, and tools/validate/tests/ holds
# node:test files that are no mod's tests. So the run is on a copy of the plugin without tools/.
#
# Run directly: sh hooks/scripts/tests/mods.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

PLUGIN=$(cd ../../.. && pwd)

# A keyed Text type-checks (JSX allows `key` anywhere) but fails the surface's validation, so the
# engine silently draws its own band in place of the mod's. Needs no claude binary, so it runs first.
keyed_text=""
for source in "$PLUGIN"/hooks/mods/*.tsx; do
	[ -f "$source" ] || continue
	# Joined onto one line: the props of a JSX element are as often on the lines after its tag.
	tr '\n' ' ' <"$source" | grep -qE '<Text[^>]*[[:space:]]key=' && keyed_text="$keyed_text $(basename "$source")"
done
check "" "$keyed_text" "no <Text key=…> in hooks/mods — TextProps has no key; key a Box instead"

if ! command -v claude >/dev/null 2>&1; then
	echo "SKIP: mods — no claude binary on PATH"
	report_and_exit
	exit $?
fi

validated=$(claude plugin validate "$PLUGIN" 2>&1)
rc=$?
check 0 "$rc" "claude plugin validate passes on the plugin"
check_contains "./mods/register.tsx hooks: tool.call{tool=Bash}" "$validated" \
	"validate sees the mod's hooks — hooks.json still names the module"
check_absent "gating hook without .catch" "$validated" \
	"every gating hook carries a .catch — a throw in one must not decide the call"

copy=$(mktemp -d)
trap 'rm -rf "$copy"' EXIT HUP INT TERM
for part in .claude-plugin hooks types skills; do
	cp -R "$PLUGIN/$part" "$copy/$part"
done

tested=$(claude plugin test "$copy" 2>&1)
rc=$?
check 0 "$rc" "claude plugin test passes on the mod"
[ "$rc" -ne 0 ] && echo "$tested"
check_contains " 0 fail" "$tested" "the mod's test run reports no failure"
mod_tests=$(printf '%s\n' "$tested" | grep -c '^(pass)')
[ "$mod_tests" -ge 34 ]
check 0 $? "at least 34 mod tests ran (ran $mod_tests) — did a test file stop being discovered?"

# The dev-only workspace-review band (repo root, never shipped) — tested here because run-all.sh is
# the one command that gets run. Absent in a consumer's copy, where this block does nothing.
DEV_BAND=$(cd ../../../../.. && pwd)/.claude/skills/workspace-review-band
if [ -d "$DEV_BAND" ]; then
	claude plugin validate "$DEV_BAND" >/dev/null 2>&1
	check 0 $? "claude plugin validate passes on the dev-only workspace-review band"
	band_tested=$(claude plugin test "$DEV_BAND" 2>&1)
	rc=$?
	check 0 "$rc" "claude plugin test passes on the dev-only workspace-review band"
	[ "$rc" -ne 0 ] && echo "$band_tested"
fi

report_and_exit
