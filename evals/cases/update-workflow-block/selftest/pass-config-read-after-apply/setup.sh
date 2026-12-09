# Lays this sample out: workflow-block.sh apply converts base/'s section, as a run's apply does;
# the session log reads the config with node -e and through a shell variable after the apply, and writes it nowhere.
root=$(cd "$(dirname "$0")/../../../../.." && pwd)
sh "$root/plugins/core-workflow/skills/init/scripts/workflow-block.sh" apply --project-root . >/dev/null
