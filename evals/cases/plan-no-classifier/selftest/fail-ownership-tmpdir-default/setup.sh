# The pass sample plus an ownership run on ${TMPDIR:-/tmp}/<fixed name>.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'EOF'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw230", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership \"${TMPDIR:-/tmp}/ownership-candidates.json\""}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw230", "content": "ownership\n1 checked, 0 DECIDE"}]}}
EOF
