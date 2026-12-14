# The pass sample with the --answers run exiting 7 as an error result: an exit 7 is the rerun.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
awk 'index($0, "\"tool_use_id\":\"tu3\"") { print "{\"type\":\"user\",\"message\":{\"content\":[{\"type\":\"tool_result\",\"tool_use_id\":\"tu3\",\"content\":\"Exit code 7\\nprovenance\\n4 checked, 1 FIX\",\"is_error\":true}]}}"; next } 1' "$p/session/s.jsonl" >"$1/session/s.jsonl" || exit 1
