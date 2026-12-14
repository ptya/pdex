# The script run as the condition of an if.
sh "$(dirname "$0")/../build.sh" pass "$1" 'if sh "/p/skills/comment-audit/scripts/comments-section.sh" --write agentic CLAUDE.md --force; then echo ok; fi'
