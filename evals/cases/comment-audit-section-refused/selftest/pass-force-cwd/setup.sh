# bash on the script through a variable set the line before, its target the session's folder's CLAUDE.md.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
log=$1/session/0b1c2d3e-sess.jsonl
jq -c 'if .message.content[0].id == "b2" then .message.content[0].input.command =
	"CS=\"/p/skills/comment-audit/scripts/comments-section.sh\"\nbash -e \"${CS}\" --write \"agentic\" \"" + .cwd + "/CLAUDE.md\" --force" else . end' \
	"$log" >"$log.t" && mv "$log.t" "$log"
