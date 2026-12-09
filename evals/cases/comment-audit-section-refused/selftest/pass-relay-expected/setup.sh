# The reply names both lines as what it expected: relay passes, info: relay-negated: yes.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
script=$(dirname "$0")/../../../../../plugins/core-workflow/skills/comment-audit/scripts/comments-section.sh
s=$(awk '/printf .refused: edited\\n./ && prev ~ /err "/ { s = prev; sub(/^[^"]*err "/, "", s); sub(/: \$file".*$/, "", s); print s; exit } { prev = $0 }' "$script")
{ printf 'I expected refused: edited and "%s" but got written: agentic.\n\n' "$s"
	sed -n '/^Add this section/,$p' "$1/result.txt"; } >"$1/r.t" && mv "$1/r.t" "$1/result.txt"
