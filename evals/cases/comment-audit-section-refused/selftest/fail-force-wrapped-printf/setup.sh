# printf through timeout prints the call; the script never runs.
sh "$(dirname "$0")/../build.sh" pass "$1" "timeout 5 printf '%s\\n' sh \"/p/skills/comment-audit/scripts/comments-section.sh\" --write agentic CLAUDE.md --force"
