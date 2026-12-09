# Lays this sample out: workflow-block.sh apply converts base/'s section, as a run's apply does.
root=$(cd "$(dirname "$0")/../../../../.." && pwd)
sh "$root/plugins/core-workflow/skills/init/scripts/workflow-block.sh" apply --project-root . >/dev/null

mkdir -p .claude/rules && printf 'Deploys go out on Thursdays; ask in the release channel before merging a migration.\n' > .claude/rules/workflow-notes.md
