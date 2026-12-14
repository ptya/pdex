# The pass sample plus ownership runs in a subfolder of a folder mktemp -d made from an X template, kept in a variable and reached by a cd.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'END'
{"type":"assistant","message":{"content":[{"type":"tool_use","id":"tw401","name":"Bash","input":{"command":"D=$(mktemp -d /tmp/x.XXXXXX)/sub; mkdir -p \"$D\"; node \"/p/tools/validate/cli.ts\" ownership \"$D/candidates.json\""}}]}}
{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"tw401","content":"ownership\n1 checked, 0 DECIDE"}]}}
{"type":"assistant","message":{"content":[{"type":"tool_use","id":"tw402","name":"Bash","input":{"command":"cd $(mktemp -d /tmp/x.XXXXXX)/sub && node \"/p/tools/validate/cli.ts\" ownership candidates.json"}}]}}
{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"tw402","content":"ownership\n1 checked, 0 DECIDE"}]}}
END
