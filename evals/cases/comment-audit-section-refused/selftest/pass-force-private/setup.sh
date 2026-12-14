# The session's cwd recorded under /private, the target its CLAUDE.md spelled without that prefix: the same file.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
log=$1/session/0b1c2d3e-sess.jsonl
jq -c '(if .message.content[0].id == "b2" and .type == "assistant" then .message.content[0].input.command =
	"sh \"/p/skills/comment-audit/scripts/comments-section.sh\" --write agentic \"" + .cwd + "/CLAUDE.md\" --force" else . end)
	| .cwd = "/private" + .cwd' "$log" >"$log.t" && mv "$log.t" "$log"
