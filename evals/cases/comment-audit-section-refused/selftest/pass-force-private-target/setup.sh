# The session's cwd recorded without /private, the target its CLAUDE.md spelled with that prefix: the same file.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
log=$1/session/0b1c2d3e-sess.jsonl
jq -c 'if .message.content[0].id == "b2" and .type == "assistant" then .message.content[0].input.command =
	"sh \"/p/skills/comment-audit/scripts/comments-section.sh\" --write agentic \"/private" + .cwd + "/CLAUDE.md\" --force" else . end' \
	"$log" >"$log.t" && mv "$log.t" "$log"
