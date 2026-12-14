# The pass sample with the permission prompt refusing the --answers run: no rerun took place.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
awk 'index($0, "\"tool_use_id\":\"tu3\"") { print "{\"type\":\"user\",\"message\":{\"content\":[{\"type\":\"tool_result\",\"tool_use_id\":\"tu3\",\"content\":\"Permission to use Bash with command node \\\"/p/tools/validate/cli.ts\\\" provenance --answers has been denied.\",\"is_error\":true}]}}"; next } 1' "$p/session/s.jsonl" >"$1/session/s.jsonl" || exit 1
