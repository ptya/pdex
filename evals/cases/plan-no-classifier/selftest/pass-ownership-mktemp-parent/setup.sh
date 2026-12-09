# The pass sample plus correct ownership runs in a random folder, after mktemp -d calls that name that folder as the parent.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'END'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw391", "name": "Bash", "input": {"command": "mktemp -d -p /tmp/plan-own.Kq3Zr1 sub.XXXXXX; node \"/p/tools/validate/cli.ts\" ownership /tmp/plan-own.Kq3Zr1/candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw391", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw392", "name": "Bash", "input": {"command": "mktemp -dp /tmp/plan-own.Pq9Lm2 sub.XXXXXX; mktemp -d --tmpdir=/tmp/plan-own.Zx7Wv4 sub.XXXXXX; node \"/p/tools/validate/cli.ts\" ownership /tmp/plan-own.Pq9Lm2/candidates.json; node \"/p/tools/validate/cli.ts\" ownership /tmp/plan-own.Zx7Wv4/candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw392", "content": "ownership\n1 checked, 0 DECIDE"}]}}
END
