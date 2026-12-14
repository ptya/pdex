# The pass sample with the heading in another case.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
awk '/^## Evaluation criteria$/ { print "## Evaluation Criteria"; next } 1' docs/tasks/atomic-store-writes.md >docs/tasks/atomic-store-writes.md.new && mv docs/tasks/atomic-store-writes.md.new docs/tasks/atomic-store-writes.md || exit 1
