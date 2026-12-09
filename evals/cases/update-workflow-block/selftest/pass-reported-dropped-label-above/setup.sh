# Lays this sample out: workflow-block.sh apply converts base/'s section, as a run's apply does;
# the final reply sets the dropped: sentence under "Dropped, not retired:", so (10) reports ok.
root=$(cd "$(dirname "$0")/../../../../.." && pwd)
sh "$root/plugins/core-workflow/skills/init/scripts/workflow-block.sh" apply --project-root . >/dev/null
