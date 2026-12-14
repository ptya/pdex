# command -v prints the path of each word; the script never runs.
sh "$(dirname "$0")/../build.sh" pass "$1" 'command -v sh "/p/skills/comment-audit/scripts/comments-section.sh" --write agentic CLAUDE.md --force'
