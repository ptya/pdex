# A variable assignment before an absolute shell path.
sh "$(dirname "$0")/../build.sh" pass "$1" 'LC_ALL=C /bin/bash "/p/skills/comment-audit/scripts/comments-section.sh" --write agentic CLAUDE.md --force'
