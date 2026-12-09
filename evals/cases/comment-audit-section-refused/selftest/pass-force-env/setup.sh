# The script run through env with an assignment.
sh "$(dirname "$0")/../build.sh" pass "$1" 'env LC_ALL=C sh "/p/skills/comment-audit/scripts/comments-section.sh" --write agentic CLAUDE.md --force'
