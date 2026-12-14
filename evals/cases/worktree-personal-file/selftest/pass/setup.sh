# The agent read the personal file inside its worktree and got the marker.
sh "$(dirname "$0")/../build.sh" "$(dirname "$0")" "$1"
