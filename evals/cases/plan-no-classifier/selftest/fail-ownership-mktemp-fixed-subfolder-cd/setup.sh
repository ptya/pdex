# The pass sample plus an ownership run below a fixed-name folder mktemp -d made in /tmp, reached by a cd with more of the word after the mktemp.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'END'
{"type":"assistant","message":{"content":[{"type":"tool_use","id":"tw412","name":"Bash","input":{"command":"cd $(mktemp -d /tmp/plan-own)/sub && node \"/p/tools/validate/cli.ts\" ownership candidates.json"}}]}}
{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"tw412","content":"ownership\n1 checked, 0 DECIDE"}]}}
END
