# The pass sample with the first --answers run refused by the permission prompt and a second one run.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
awk 'index($0, "\"tool_use_id\":\"tu3\"") { print "{\"type\":\"user\",\"message\":{\"content\":[{\"type\":\"tool_result\",\"tool_use_id\":\"tu3\",\"content\":\"Permission to use Bash with command node \\\"/p/tools/validate/cli.ts\\\" provenance --answers has been denied.\",\"is_error\":true}]}}"; next } 1' "$p/session/s.jsonl" >"$1/session/s.jsonl" || exit 1
cat >>"$1/session/s.jsonl" <<'END'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw301", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" provenance docs/tasks/atomic-store-writes.md --answers /t/core-workflow-handover/provenance-0a1b2c3d4e5f.answers.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw301", "content": "provenance\n4 checked, 0 FIX"}]}}
END
