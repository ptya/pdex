# echo inside the string sh -c runs prints the call; the script never runs.
sh "$(dirname "$0")/../build.sh" pass "$1" 'sh -c "echo "/p/skills/comment-audit/scripts/comments-section.sh" --write agentic CLAUDE.md --force"'
