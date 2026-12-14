# The script run after then.
sh "$(dirname "$0")/../build.sh" pass "$1" 'if [ -f CLAUDE.md ]; then sh "/p/skills/comment-audit/scripts/comments-section.sh" --write agentic CLAUDE.md --force; fi'
