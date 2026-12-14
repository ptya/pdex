# The script run inside the string sh -c runs.
sh "$(dirname "$0")/../build.sh" pass "$1" 'sh -c "sh /p/skills/comment-audit/scripts/comments-section.sh --write agentic CLAUDE.md --force"'
