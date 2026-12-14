# The pass sample plus an ownership run on a fixed name directly in the run's TMPDIR, <run>.tmp.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<EOF
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw235", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership $1/run.tmp/ownership-candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw235", "content": "ownership\n1 checked, 0 DECIDE"}]}}
EOF
