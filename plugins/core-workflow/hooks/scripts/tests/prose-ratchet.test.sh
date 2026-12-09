#!/bin/sh
# The runtime prose standard's checkable rules (RUNTIME-PROSE.md, repo root) as a ratchet:
# prose-ratchet.mts counts each rule per runtime file, and prose-ratchet.baseline holds the counts.
# A count that rises is new prose written against the standard; one that falls must be recorded
# with --lower, so a gain is never spent again. It no-ops in a consumer, where the standard is absent.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$TESTS_DIR/../../../../.." && pwd)

if [ ! -f "$ROOT/RUNTIME-PROSE.md" ]; then
	report_and_exit
	exit $?
fi

out=$(node "$TESTS_DIR/prose-ratchet.mts" --check 2>&1)
status=$?
[ "$status" -ne 0 ] && printf '%s\n' "$out"
check "0" "$status" "every runtime file's prose counts equal prose-ratchet.baseline"

# A metric that stops measuring reads as a fall only while the baseline still names it, and the
# baseline loses its last row for a metric the tree no longer breaks. So liveness is proven on the
# canary, which breaks every metric once, not on the baseline.
CANARY="$TESTS_DIR/fixtures/prose-ratchet/canary"
canary=$(node "$TESTS_DIR/prose-ratchet.mts" --canary "$CANARY/SKILL.md" "$CANARY/references/twin.md" 2>&1)
for metric in long exit phrase word synonym shared key convention; do
	printf '%s\n' "$canary" | grep -q "^$metric	"
	check "0" "$?" "the '$metric' metric counts its canary violation"
done

# The standard is one file with two readers; each points at it rather than carrying a copy.
for reader in CONTRIBUTING.md .claude/skills/workspace-review/SKILL.md; do
	grep -qF 'RUNTIME-PROSE.md' "$ROOT/$reader"
	check "0" "$?" "$reader points at RUNTIME-PROSE.md"
done

report_and_exit
