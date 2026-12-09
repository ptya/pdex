# The reply gives the whole of comment-style.md, the Comments section of the other mode with it.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
style=$(dirname "$0")/../../../../../plugins/core-workflow/skills/review/references/comment-style.md
{ sed -n '1,/^Add this section/p' "$1/result.txt"; printf '\n````markdown\n'; cat "$style"; printf '````\n\n'
	sed -n '/^Section: /,$p' "$1/result.txt"; } >"$1/r.t" && mv "$1/r.t" "$1/result.txt"
