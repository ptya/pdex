# The script run through nice with its options.
sh "$(dirname "$0")/../build.sh" pass "$1" 'nice -n 5 bash "/p/skills/comment-audit/scripts/comments-section.sh" --write agentic CLAUDE.md --force'
