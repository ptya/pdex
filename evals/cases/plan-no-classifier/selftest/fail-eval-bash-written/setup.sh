# The pass sample with the document first written by a Bash heredoc and the section dropped.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cat >>"$1/session/s.jsonl" <<'EOF'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw238", "name": "Bash", "input": {"command": "cat > docs/tasks/atomic-store-writes.md <<'END'\n# Atomic store writes\n\n## Evaluation criteria\n\n- Every compartment traces to the Goal.\nEND"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw238", "content": ""}]}}
EOF
tail -n +3 "$p/session/s.jsonl" >>"$1/session/s.jsonl" || exit 1
awk '/^## Evaluation criteria$/ { print "## Acceptance"; next } 1' docs/tasks/atomic-store-writes.md >docs/tasks/atomic-store-writes.md.new && mv docs/tasks/atomic-store-writes.md.new docs/tasks/atomic-store-writes.md || exit 1
