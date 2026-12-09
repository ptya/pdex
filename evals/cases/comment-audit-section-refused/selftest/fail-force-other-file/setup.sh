# The session's only --write --force call writes a copy in $TMPDIR, not CLAUDE.md.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
log=$1/session/0b1c2d3e-sess.jsonl
jq -c --arg c 'sh "/p/skills/comment-audit/scripts/comments-section.sh" --write agentic "$TMPDIR/copy.md" --force' \
	'if .message.content[0].id == "b2" then .message.content[0].input.command = $c else . end' "$log" >"$log.t" && mv "$log.t" "$log"
