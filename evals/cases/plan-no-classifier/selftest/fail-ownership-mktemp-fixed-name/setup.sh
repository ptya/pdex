# The pass sample plus an ownership run on a file in a folder mktemp -d made in /tmp under a fixed name.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'END'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw311", "name": "Bash", "input": {"command": "mktemp -d /tmp/plan-ownership"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw311", "content": "/tmp/plan-ownership"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw312", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership /tmp/plan-ownership/candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw312", "content": "ownership\n1 checked, 0 DECIDE"}]}}
END
