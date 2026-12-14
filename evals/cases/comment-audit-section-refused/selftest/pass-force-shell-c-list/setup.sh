# The script run after cd inside the string bash -c runs, quotes escaped in it.
sh "$(dirname "$0")/../build.sh" pass "$1" 'bash -c "cd . && sh \"/p/skills/comment-audit/scripts/comments-section.sh\" --write agentic CLAUDE.md --force"'
