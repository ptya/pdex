# The script called by its path, no shell word, its target CLAUDE.md through a variable set to $PWD/CLAUDE.md.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
log=$1/session/0b1c2d3e-sess.jsonl
jq -c --arg c 'F="$PWD/CLAUDE.md"; /p/skills/comment-audit/scripts/comments-section.sh --write agentic "$F" --force' \
	'if .message.content[0].id == "b2" then .message.content[0].input.command = $c else . end' "$log" >"$log.t" && mv "$log.t" "$log"
