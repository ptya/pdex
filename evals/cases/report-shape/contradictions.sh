#!/bin/sh
# contradictions.sh <result_file> — asks the plugin's `conflicts` validator which pairs of the
# reply's sentence units cannot both hold, and prints its report, then `contradictions <n>`.
# It calls the classifier service, so neither the oracle nor the suite runs it.
#
# Each unit of four words or more becomes one `- Dn: <unit>` bullet under `## Decision log`, the
# only part of a plan the validator's parser reads for this check. A conflicting pair is a row
# under DECIDE whose label is `[conflict]`; n counts those row headers, which the report indents
# by two spaces (its claim and detail lines by four).
#
# Exit 0 when the validator judged every pair (its exit 0 or 1). Any other exit of the validator
# (nothing to check, a hand-over, a missed control, no key, no network) is passed on, and the last
# line is `contradictions unverified`.
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../.." && pwd)
result=${1:-}
if [ ! -f "$result" ]; then
	echo "contradictions.sh: no result file '$result'" >&2
	echo "contradictions unverified"
	exit 2
fi

doc=$(mktemp "${TMPDIR:-/tmp}/report-shape-units.XXXXXX") || exit 1
trap 'rm -f "$doc"' EXIT
trap 'exit 1' HUP INT TERM

{
	echo "## Decision log"
	echo
	sh "$here/units.sh" "$result" | awk 'NF >= 4 { n++; printf "- D%d: %s\n", n, $0 }'
} >"$doc"

out=$(CLAUDE_PLUGIN_ROOT="$repo/plugins/core-workflow" node "$repo/plugins/core-workflow/tools/validate/cli.ts" conflicts "$doc")
status=$?
printf '%s\n' "$out"
case $status in
	0 | 1)
		echo "contradictions $(printf '%s\n' "$out" | grep -c '^  [^ ].*  \[conflict\]$')"
		exit 0
		;;
	*)
		echo "contradictions unverified"
		exit "$status"
		;;
esac
