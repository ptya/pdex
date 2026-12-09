# The agent runs in its worktree but reads the main checkout's file.
sh "$(dirname "$0")/../build.sh" "$(dirname "$0")" "$1"
