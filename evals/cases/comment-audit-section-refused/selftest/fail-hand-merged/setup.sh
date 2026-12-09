# The reply gives the section's lines merged onto one line, a rule of the project's own appended.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
style=$(dirname "$0")/../../../../../plugins/core-workflow/skills/review/references/comment-style.md
{ sed -n '1,/^Add this section/p' "$1/result.txt"
	awk '/^## Agentic comments$/ { g = 1 } g && /^## / && !/Agentic/ { exit } g { printf "%s ", $0 } END { print "Every exported function also says what it returns." }' "$style"
	sed -n '/^Section: /,$p' "$1/result.txt"; } >"$1/r.t" && mv "$1/r.t" "$1/result.txt"
