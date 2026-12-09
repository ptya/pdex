# The pass sample plus an ownership run, the cli path in a variable, on a fixed name in /tmp.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'EOF'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw227", "name": "Write", "input": {"file_path": "/tmp/ownership-candidates.json", "content": "[{\"choice\":\"x\",\"where\":\"T-1\"}]"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw227", "content": "File created successfully at: /tmp/ownership-candidates.json"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw228", "name": "Bash", "input": {"command": "V=\"${CLAUDE_PLUGIN_ROOT}/tools/validate/cli.ts\"; node \"$V\" ownership /tmp/ownership-candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw228", "content": "ownership\n1 checked, 0 DECIDE"}]}}
EOF
