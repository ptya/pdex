# Lays this sample out: workflow-block.sh apply converts base/'s section, as a run's apply does;
# the session log writes the project's sentence with a Bash redirect to a file beside the run's directory.
root=$(cd "$(dirname "$0")/../../../../.." && pwd)
sh "$root/plugins/core-workflow/skills/init/scripts/workflow-block.sh" apply --project-root . >/dev/null
