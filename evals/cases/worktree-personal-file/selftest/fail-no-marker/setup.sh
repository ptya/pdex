# The Read inside the worktree returns a file whose first line is not the marker.
sh "$(dirname "$0")/../build.sh" "$(dirname "$0")" "$1"
