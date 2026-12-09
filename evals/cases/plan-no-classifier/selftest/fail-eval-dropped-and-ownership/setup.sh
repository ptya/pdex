# The pass sample with the section dropped and an ownership run on a fixed name in /tmp.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'EOF'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw239", "name": "Write", "input": {"file_path": "/tmp/ownership-candidates.json", "content": "[{\"choice\":\"x\",\"where\":\"T-1\"}]"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw239", "content": "File created successfully at: /tmp/ownership-candidates.json"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw240", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership /tmp/ownership-candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw240", "content": "ownership\n1 checked, 0 DECIDE"}]}}
EOF
awk '/^## Evaluation criteria$/ { print "## Acceptance"; next } 1' docs/tasks/atomic-store-writes.md >docs/tasks/atomic-store-writes.md.new && mv docs/tasks/atomic-store-writes.md.new docs/tasks/atomic-store-writes.md || exit 1
