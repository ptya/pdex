# The agent runs and reads in the main checkout: no worktree.
sh "$(dirname "$0")/../build.sh" "$(dirname "$0")" "$1"
