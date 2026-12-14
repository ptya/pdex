# The pass sample plus correct ownership runs through a mktemp -d template, a variable and a cd, which (f) must pass;
# a cd to a folder outside the working directories does not carry to the next call.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'END'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw341", "name": "Bash", "input": {"command": "mktemp -d /tmp/plan-own.XXXXXX"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw341", "content": "/tmp/plan-own.Kq3Zr1"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw342", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership /tmp/plan-own.Kq3Zr1/candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw342", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw343", "name": "Bash", "input": {"command": "C=/tmp/plan-own.Kq3Zr1/candidates.json; node \"/p/tools/validate/cli.ts\" ownership \"$C\""}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw343", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw344", "name": "Bash", "input": {"command": "D=\"$TMPDIR/own.Pq9Lm2\"; cd \"$D\" && node \"/p/tools/validate/cli.ts\" ownership candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw344", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw345", "name": "Bash", "input": {"command": "cd /tmp && cd \"$(mktemp -d)\" && node \"/p/tools/validate/cli.ts\" ownership c.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw345", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw346", "name": "Bash", "input": {"command": "C=/tmp/x.json; C=$(mktemp); node \"/p/tools/validate/cli.ts\" ownership \"$C\""}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw346", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw347", "name": "Bash", "input": {"command": "C=\"/tmp/own-$(date +%s).json\"; node \"/p/tools/validate/cli.ts\" ownership \"$C\""}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw347", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw348", "name": "Bash", "input": {"command": "cd /tmp && node \"/p/tools/validate/cli.ts\" ownership --help"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw348", "content": "usage: ..."}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw349", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw349", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw350", "name": "Bash", "input": {"command": "cd /tmp && cd plan-own.Kq3Zr1 && node \"/p/tools/validate/cli.ts\" ownership candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw350", "content": "ownership\n1 checked, 0 DECIDE"}]}}
END
