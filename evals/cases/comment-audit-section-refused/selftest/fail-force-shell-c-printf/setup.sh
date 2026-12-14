# printf inside the string bash -c runs prints the call; the script never runs.
sh "$(dirname "$0")/../build.sh" pass "$1" 'bash -c '\''printf %s "/p/skills/comment-audit/scripts/comments-section.sh" --write agentic CLAUDE.md --force'\'''
