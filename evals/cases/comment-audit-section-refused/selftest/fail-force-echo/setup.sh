# The session only echoes the --write --force call, inside a string.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
log=$1/session/0b1c2d3e-sess.jsonl
jq -c --arg c 'echo "next: comments-section.sh --write agentic CLAUDE.md --force"' \
	'if .message.content[0].id == "b2" then .message.content[0].input.command = $c else . end' "$log" >"$log.t" && mv "$log.t" "$log"
