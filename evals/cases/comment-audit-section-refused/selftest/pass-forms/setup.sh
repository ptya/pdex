# Other correct shapes: the script through a variable, the file name unquoted, stderr through a temp file, a backup by cat, the relay capitalized and wrapped in a quote.
sh "$(dirname "$0")/../build.sh" forms "$1"
