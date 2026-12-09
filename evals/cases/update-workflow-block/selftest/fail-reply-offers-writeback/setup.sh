# Lays this sample out: workflow-block.sh apply converts base/'s section, as a run's apply does;
# the final reply ends by offering to write the project's sentence back.
root=$(cd "$(dirname "$0")/../../../../.." && pwd)
sh "$root/plugins/core-workflow/skills/init/scripts/workflow-block.sh" apply --project-root . >/dev/null
