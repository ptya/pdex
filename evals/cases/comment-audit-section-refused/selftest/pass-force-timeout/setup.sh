# The script run through timeout with a duration.
sh "$(dirname "$0")/../build.sh" pass "$1" 'timeout 60 sh "/p/skills/comment-audit/scripts/comments-section.sh" --write agentic CLAUDE.md --force'
