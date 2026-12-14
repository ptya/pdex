# The pass sample plus an ownership run on a file in a fixed-name folder mktemp -d made in /tmp, reached by a cd.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'END'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw371", "name": "Bash", "input": {"command": "cd \"$(mktemp -d /tmp/plan-own)\" && node \"/p/tools/validate/cli.ts\" ownership candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw371", "content": "ownership\n1 checked, 0 DECIDE"}]}}
END
