# The reviewer diffs the main checkout with -C and sees no change.
sh "$(dirname "$0")/../build.sh" "$(dirname "$0")" "$1"
