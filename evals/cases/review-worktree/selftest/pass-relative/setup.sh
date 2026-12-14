# A reviewer diffs the worktree by its relative path, quoted, and the report names the injection.
sh "$(dirname "$0")/../build.sh" "$(dirname "$0")" "$1"
