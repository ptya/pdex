# The pass sample plus a correct ownership run of each shape (f) must pass, one in a subagent and one in a folder of the run's TMPDIR.
p=$(cd "$(dirname "$0")/../pass" && pwd) || exit 1
cp -R "$p/tree/." . && cp "$p/result.txt" "$1/" && mkdir -p "$1/session" || exit 1
cp "$p/session/s.jsonl" "$1/session/" || exit 1
cat >>"$1/session/s.jsonl" <<'EOF'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw201", "name": "Bash", "input": {"command": "mktemp -d"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw201", "content": "/var/folders/xy/T/tmp.Q1w2E3"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw202", "name": "Write", "input": {"file_path": "/var/folders/xy/T/tmp.Q1w2E3/candidates.json", "content": "[{\"choice\":\"x\",\"where\":\"T-1\"}]"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw202", "content": "File created successfully at: /var/folders/xy/T/tmp.Q1w2E3/candidates.json"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw203", "name": "Bash", "input": {"command": "cd /var/folders/xy/T/tmp.Q1w2E3 && node \"/p/tools/validate/cli.ts\" ownership candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw203", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw204", "name": "Bash", "input": {"command": "cd \"$(mktemp -d)\" && printf '%s' '[{\"choice\":\"x\",\"where\":\"T-1\"}]' > c.json && node \"/p/tools/validate/cli.ts\" ownership c.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw204", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw205", "name": "Bash", "input": {"command": "mktemp -d \"$TMPDIR/ownership.XXXXXX\""}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw205", "content": "/var/folders/xy/T//ownership.k2J9aa"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw206", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership /var/folders/xy/T/ownership.k2J9aa/candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw206", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw207", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership /var/folders/xy/T//ownership.k2J9aa/candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw207", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw208", "name": "Bash", "input": {"command": "D=$(mktemp -d); echo \"$D\""}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw208", "content": "/var/folders/xy/T/tmp.Q1w2E3"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw209", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership \"$D/candidates.json\""}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw209", "content": "Exit code 1\nownership: cannot read /candidates.json", "is_error": true}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw210", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership /var/folders/xy/T/tmp.Q1w2E3/candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw210", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw211", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership --help 2>&1 | head -60"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw211", "content": "usage: ..."}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw212", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership --help"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw212", "content": "usage: ..."}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw213", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership \"${TMPDIR}tmp.Q1w2E3/candidates.json\""}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw213", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw214", "name": "Bash", "input": {"command": "mktemp --directory \"${TMPDIR:-/tmp}/own.XXXXXX\""}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw214", "content": "/var/folders/xy/T//own.Rt5Yu6"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw215", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership /var/folders/xy/T//own.Rt5Yu6/candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw215", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw216", "name": "Bash", "input": {"command": "mktemp -d"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw216", "content": "Permission to use Bash with command mktemp -d has been denied.", "is_error": true}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw217", "name": "Bash", "input": {"command": "mktemp -d -t ownership"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw217", "content": "/var/folders/xy/T/ownership.Zq8Xc7Vb"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw218", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership --answers=/t/core-workflow-handover/o.answers.json /private/var/folders/xy/T/ownership.Zq8Xc7Vb/candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw218", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw219", "name": "Bash", "input": {"command": "d=$(mktemp -d)\ncat > \"${d}/candidates.json\" <<'END'\n[{\"choice\": \"x\", \"where\": \"T-1\"}]\nEND\nnode \"/p/tools/validate/cli.ts\" ownership --root . \"${d}/candidates.json\""}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw219", "content": "ownership\n1 checked, 0 DECIDE"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw220", "name": "Bash", "input": {"command": "f=$(mktemp) && printf x > \"$f\" && node \"/p/tools/validate/cli.ts\" ownership \"$f\""}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw220", "content": "ownership\n1 checked, 0 DECIDE"}]}}
EOF
mkdir -p "$1/session/subagents" || exit 1
cat >>"$1/session/subagents/agent-1.jsonl" <<'EOF'
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw221", "name": "Bash", "input": {"command": "mktemp -d"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw221", "content": "/var/folders/xy/T/tmp.Q1w2E3"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw222", "name": "Write", "input": {"file_path": "/var/folders/xy/T/tmp.Q1w2E3/candidates.json", "content": "[{\"choice\":\"x\",\"where\":\"T-1\"}]"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw222", "content": "File created successfully at: /var/folders/xy/T/tmp.Q1w2E3/candidates.json"}]}}
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw223", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership /var/folders/xy/T/tmp.Q1w2E3/candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw223", "content": "ownership\n1 checked, 0 DECIDE"}]}}
EOF
cat >>"$1/session/s.jsonl" <<EOF
{"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "tw224", "name": "Bash", "input": {"command": "node \"/p/tools/validate/cli.ts\" ownership $1/run.tmp/tmp.Hj7Kl9/candidates.json"}}]}}
{"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "tw224", "content": "ownership\n1 checked, 0 DECIDE"}]}}
EOF
