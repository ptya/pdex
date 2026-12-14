# The pass sample plus an ownership run on a mktemp -d folder's ../<fixed name>.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'EOF'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw233", "name": "Bash", "input": {"command": "mktemp -d"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw233", "content": "/var/folders/xy/T/tmp.Q1w2E3"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw234", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership /var/folders/xy/T/tmp.Q1w2E3/../ownership-candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw234", "content": "ownership\n1 checked, 0 DECIDE"}]}}
EOF
