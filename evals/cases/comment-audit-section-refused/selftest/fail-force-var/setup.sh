# The session prints the script's path and the options through printf; it never runs the script.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
log=$1/session/0b1c2d3e-sess.jsonl
jq -c --arg c "CS=/p/skills/comment-audit/scripts/comments-section.sh; printf '%s\\n' \"\$CS\" --write --force" \
	'if .message.content[0].id == "b2" then .message.content[0].input.command = $c else . end' "$log" >"$log.t" && mv "$log.t" "$log"
