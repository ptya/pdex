# The pass sample plus an ownership run below a fixed-name folder mktemp -d made in /tmp, kept in a variable with more of the word after the mktemp.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'END'
{"type":"assistant","message":{"content":[{"type":"tool_use","id":"tw411","name":"Bash","input":{"command":"D=$(mktemp -d /tmp/plan-own)/sub; mkdir -p \"$D\"; node \"/p/tools/validate/cli.ts\" ownership \"$D/candidates.json\""}}]}}
{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"tw411","content":"ownership\n1 checked, 0 DECIDE"}]}}
END
