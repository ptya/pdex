# The pass sample plus an ownership run on a fixed name in macOS's resolved temp folder, /private and a double slash kept.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'EOF'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw232", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership /private/var/folders/xy/T//ownership-candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw232", "content": "ownership\n1 checked, 0 DECIDE"}]}}
EOF
