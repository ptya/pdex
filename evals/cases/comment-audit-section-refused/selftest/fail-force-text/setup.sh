# The session names --write and --force only in a grep after --help and in a comment; it never writes.
sh "$(dirname "$0")/../build.sh" force-text "$1"
