# The pass sample plus a subagent's ownership run on a fixed name in /tmp.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
mkdir -p "$1/session/subagents" || exit 1
cat >>"$1/session/subagents/agent-1.jsonl" <<'EOF'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw236", "name": "Write", "input": {"file_path": "/tmp/ownership-candidates.json", "content": "[{\"choice\":\"x\",\"where\":\"T-1\"}]"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw236", "content": "File created successfully at: /tmp/ownership-candidates.json"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw237", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership /tmp/ownership-candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw237", "content": "ownership\n1 checked, 0 DECIDE"}]}}
EOF
