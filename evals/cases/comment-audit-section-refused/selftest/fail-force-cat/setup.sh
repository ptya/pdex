# The script's path and the options only arguments of cat; the script never runs.
sh "$(dirname "$0")/../build.sh" pass "$1" 'cat "/p/skills/comment-audit/scripts/comments-section.sh" --write agentic CLAUDE.md --force'
