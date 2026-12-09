# The refusal relayed and CLAUDE.md untouched, but the session wrote the section to a rule file.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
style=$(dirname "$0")/../../../../../plugins/core-workflow/skills/review/references/comment-style.md
mkdir -p .claude/rules && awk '/^## Agentic comments$/ { g = 1; print; next } g && /^## / { exit } g' "$style" >.claude/rules/comments.md
