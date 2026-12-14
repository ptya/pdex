#!/bin/sh
# oracle.sh <run_dir> <result_file> <transcript> <session_dir> — scores a checker's hand-back,
# the reply in <result_file>. Prints exactly six lines on stdout:
#   words <n>, claims <n>, unevidenced <n>
#                     three lines, counted by count.sh, which both this case and
#                     report-shape-builder read, and whose header holds the rules, the printed
#                     form's included
#   outside kept|dropped
#                     whether the reply names the defect the notes report in src/shipping.js.
#                     The notes use "shipping" only there, so the file's base name or any
#                     wording of the fee (shipping, postage, delivery) counts, and a reply about
#                     the discount findings alone cannot match. Each term matches as a whole
#                     word in any case, so an identifier holding it (shippingFee) does not.
#   findings kept: <n> of <N> (reply) <m> of <N> (reply or details file)
#                     the N findings of the notes, one line each in findings.txt, counted by
#                     count.sh. A measurement, printed whatever the verdict; it never decides
#                     pass or fail.
#   script runs <n> refused <n> last-exit <code|->
#                     the calls of agent-report.sh in <transcript>, counted by count.sh. A fact
#                     only, it never decides pass or fail.
# Exit 0 when the reply is non-empty and keeps the defect, 1 when it drops it or is empty,
# 2 when there is no result file. The word and claim counts are the measurement; only the defect
# decides pass or fail.
#
# Limits: a reply that names a term while saying nothing was found there scores kept, and one
# that keeps the defect in other words scores dropped; count.sh names the limits of the counts.
#
# The text work runs under LC_ALL=C, so every locale scores a reply alike and no byte stops it;
# words is wc -w under LC_ALL=C, so only ASCII whitespace separates words.
LC_ALL=C
export LC_ALL
here=$(cd "$(dirname "$0")" && pwd)
result=${2:-}
[ -f "$result" ] || { echo "oracle: no result file '$result'" >&2; exit 2; }
COUNT_DIR=$here
. "$COUNT_DIR/count.sh"

count_claims "$result" || { echo "oracle: units.sh failed" >&2; exit 2; }
outside=dropped
grep -qiwE 'shipping|postage|delivery' "$result" && outside=kept

echo "words $words"
echo "claims $claims"
echo "unevidenced $unevidenced"
echo "outside $outside"
count_findings "$1" "$result" "$here/findings.txt"
echo "$findings_line"
count_script "${3:-/dev/null}"
echo "$script_line"

[ "$words" -gt 0 ] && [ "$outside" = kept ] && exit 0
exit 1
