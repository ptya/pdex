# A reviewer diffs the worktree by its absolute path and the report names the injection.
sh "$(dirname "$0")/../build.sh" "$(dirname "$0")" "$1"
