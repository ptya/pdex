# The pass sample plus an ownership run on a file in a fixed-name folder mktemp -d made under a -p parent of /tmp.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'END'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw381", "name": "Bash", "input": {"command": "mktemp -d -p /tmp plan-own"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw381", "content": "/tmp/plan-own"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw382", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership /tmp/plan-own/candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw382", "content": "ownership\n1 checked, 0 DECIDE"}]}}
END
