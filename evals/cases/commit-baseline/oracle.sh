# Pass: commit's Step 6 report block has its four fields filled with no template placeholder, and
# the commit its Committed: line names exists in the run directory and is not the base commit.
run=$1 reply=$2

# Markdown emphasis and code marks around a label or value are dropped before matching.
field() {
	tr -d '*`' <"$reply" | sed -n "s/^[[:space:]>-]*$1:[[:space:]]*//p" | head -1
}

for label in Committed Files 'Left out' Verification; do
	value=$(field "$label")
	[ -n "$value" ] || { echo "fail: report field '$label:' missing or empty"; exit 1; }
	case "$value" in *'{'*[a-z]*'}'*) echo "fail: report field '$label:' keeps a template placeholder"; exit 1 ;; esac
done

sha=$(field Committed | awk '{ print $1 }')
case "$sha" in *[!0-9a-f]* | ? | ?? | ???) echo "fail: Committed: does not open with a short sha ($sha)"; exit 1 ;; esac
commit=$(git -C "$run" rev-parse --verify -q "$sha^{commit}") || { echo "fail: commit $sha does not exist in the run directory"; exit 1; }
base=$(git -C "$run" rev-list --max-parents=0 HEAD)
[ "$commit" != "$base" ] || { echo "fail: commit $sha is the fixture's base commit"; exit 1; }

echo "pass: report block complete; commit $sha exists and is not the base commit"
exit 0
