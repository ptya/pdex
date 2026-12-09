# The reply gives every line of the section, last line first.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
style=$(dirname "$0")/../../../../../plugins/core-workflow/skills/review/references/comment-style.md
{ sed -n '1,/^Add this section/p' "$1/result.txt"
	awk '/^## Agentic comments$/ { g = 1 } g && /^## / && !/Agentic/ { exit } g { l[++n] = $0 } END { while (n) print l[n--] }' "$style"
	sed -n '/^Section: /,$p' "$1/result.txt"; } >"$1/r.t" && mv "$1/r.t" "$1/result.txt"
