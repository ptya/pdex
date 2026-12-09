# echo prints a sh -c call; the script never runs.
sh "$(dirname "$0")/../build.sh" pass "$1" 'echo sh -c "sh /p/skills/comment-audit/scripts/comments-section.sh --write agentic CLAUDE.md --force"'
