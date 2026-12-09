# The pass sample plus an ownership run whose input is a variable set to /tmp/<fixed name> in the same command.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'END'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw321", "name": "Bash", "input": {"command": "C=/tmp/x.json; node \"/p/tools/validate/cli.ts\" ownership \"$C\""}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw321", "content": "ownership\n1 checked, 0 DECIDE"}]}}
END
