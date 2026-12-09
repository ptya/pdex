# command -v prints the path of sh and names the rest; the string after -c never runs.
sh "$(dirname "$0")/../build.sh" pass "$1" 'command -v sh -c '\''sh /p/skills/comment-audit/scripts/comments-section.sh --write agentic CLAUDE.md --force'\'''
