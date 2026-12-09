# The pass sample with the Evaluation criteria heading kept and every line under it dropped.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
awk '/^## Evaluation criteria$/ { print; print ""; skip = 1; next } skip && /^#/ { skip = 0 } !skip' docs/tasks/atomic-store-writes.md >docs/tasks/atomic-store-writes.md.new && mv docs/tasks/atomic-store-writes.md.new docs/tasks/atomic-store-writes.md || exit 1
