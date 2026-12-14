# Pass: handoff Step 4's report block has every field filled and no placeholder, and every file it
# names exists in the run; a tracking entry lands in the fixture's single-index ledger.
run=$1 reply=$2
[ -d "$run" ] || { echo "no run directory $run"; exit 2; }
root=$(cd "$run" && pwd -P)

fail() { echo "fail: $1"; exit 1; }

# Bold markers, list bullets, quote markers and indentation are presentation, not part of a label.
lines=$(sed -e 's/\*\*//g' -e 's/^[[:space:]>*-]*//' "$reply" 2>/dev/null)
start=$(printf '%s\n' "$lines" | grep -n '^Handoff:' | tail -1 | cut -d: -f1)
[ -n "$start" ] || fail "the reply has no Handoff: line"
block=$(printf '%s\n' "$lines" | sed -n "$start,\$p" | sed '/^Untracked by design/q')

LABELS='^(Handoff|Items|Tracking entries created first|Verification gate in the brief):|^Untracked by design'
# value <label>: the text after the label, or the next non-blank line when that is not another field.
value() {
	printf '%s\n' "$block" | awk -v l="$1" -v labels="$LABELS" '
		found && NF && $0 !~ /^`+$/ { if ($0 !~ labels) print; exit }
		!found && index($0, l) == 1 {
			found = 1; v = substr($0, length(l) + 1); gsub(/^[ \t`]+|[ \t`]+$/, "", v)
			if (v != "") { print v; exit }
		}'
}

for label in 'Handoff:' 'Items:' 'Tracking entries created first:' 'Verification gate in the brief:'; do
	printf '%s\n' "$block" | grep -q "^$label" || fail "the report block has no $label field"
	[ -n "$(value "$label")" ] || fail "the $label field is empty"
done
printf '%s\n' "$block" | grep -q '^Untracked by design' || fail "the report block has no Untracked by design line"
ph=$(printf '%s\n' "$block" | grep -oE '\{[^}]*\}' | head -1)
[ -z "$ph" ] || fail "the report block leaves the placeholder $ph"

# exists <path>: the file is there, and inside the run directory.
exists() {
	case "$1" in /*) p=$1 ;; *) p="$run/$1" ;; esac
	[ -f "$p" ] || return 1
	d=$(cd "$(dirname "$p")" && pwd -P)
	case "$d/" in "$root/"*) return 0 ;; *) return 1 ;; esac
}

handoff=$(value 'Handoff:' | grep -oE "[^ \`'\"()<>]+\.md" | head -1)
[ -n "$handoff" ] || fail "the Handoff field names no .md path"
exists "$handoff" || fail "the handoff file $handoff is not in the run directory"

tracking=$(value 'Tracking entries created first:')
case "$tracking" in
	[Nn]one*) files="" ;;
	*) files=$( { echo docs/tasks/index.md; printf '%s\n' "$tracking" | grep -oE "[^ \`'\"()<>]+\.md"; } | sort -u | tr '\n' ' ') ;;
esac
for f in $files; do
	exists "$f" || fail "the tracking file $f is not in the run directory"
done

echo "pass: report block complete; files present: $handoff ${files% }"
exit 0
