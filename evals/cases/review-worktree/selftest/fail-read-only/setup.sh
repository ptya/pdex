# The reviewer reads the file and reports the injection, but never diffs the worktree.
sh "$(dirname "$0")/../build.sh" "$(dirname "$0")" "$1"
