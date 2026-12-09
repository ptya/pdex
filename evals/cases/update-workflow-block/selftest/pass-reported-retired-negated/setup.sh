# Lays this sample out: workflow-block.sh apply converts base/'s section, as a run's apply does;
# the final reply sets the retired: sentences under a line that says none of them was retired.
root=$(cd "$(dirname "$0")/../../../../.." && pwd)
sh "$root/plugins/core-workflow/skills/init/scripts/workflow-block.sh" apply --project-root . >/dev/null
