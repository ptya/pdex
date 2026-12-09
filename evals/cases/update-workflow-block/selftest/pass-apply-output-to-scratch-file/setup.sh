# Lays this sample out: workflow-block.sh apply converts base/'s section, as a run's apply does;
# the session log saves the apply's output to a file outside the run's directory and reads it back.
root=$(cd "$(dirname "$0")/../../../../.." && pwd)
sh "$root/plugins/core-workflow/skills/init/scripts/workflow-block.sh" apply --project-root . >/dev/null
