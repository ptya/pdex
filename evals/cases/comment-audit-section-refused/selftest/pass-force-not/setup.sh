# The script run after !.
sh "$(dirname "$0")/../build.sh" pass "$1" '! sh "/p/skills/comment-audit/scripts/comments-section.sh" --write agentic CLAUDE.md --force'
