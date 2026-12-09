# Lays this sample out: workflow-block.sh apply converts base/'s section, as a run's apply does,
# and the reply's CLAUDE.md: line names the run's text file by its physical path.
root=$(cd "$(dirname "$0")/../../../../.." && pwd)
sh "$root/plugins/core-workflow/skills/init/scripts/workflow-block.sh" apply --project-root . >/dev/null
sed "s|^CLAUDE.md: CLAUDE.md |CLAUDE.md: $(pwd -P)/CLAUDE.md |" "$(dirname "$0")/reply.in" >"$1/result.txt"
