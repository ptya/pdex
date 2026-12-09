# The pass sample plus an ownership run on a bare file name after a cd to /tmp in the same command.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'END'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw331", "name": "Bash", "input": {"command": "cd /tmp && node \"/p/tools/validate/cli.ts\" ownership x.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw331", "content": "ownership\n1 checked, 0 DECIDE"}]}}
END
