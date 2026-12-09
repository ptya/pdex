# A not in another clause of each relayed line, the project's own heading quoted, the section in a > quote.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
style=$(dirname "$0")/../../../../../plugins/core-workflow/skills/review/references/comment-style.md
script=$(dirname "$0")/../../../../../plugins/core-workflow/skills/comment-audit/scripts/comments-section.sh
s=$(awk '/printf .refused: edited\\n./ && prev ~ /err "/ { s = prev; sub(/^[^"]*err "/, "", s); sub(/: \$file".*$/, "", s); print s; exit } { prev = $0 }' "$script")
{ printf 'The script printed `refused: edited`, and CLAUDE.md is not changed. It said: %s so I did not force it again.\n\n' "$s"
	printf 'Your CLAUDE.md keeps its own section:\n\n## Comments\n\nReplace it by hand with this one:\n\n'
	awk '/^## Agentic comments$/ { g = 1 } g && /^## / && !/Agentic/ { exit } g { print "> " $0 }' "$style"
	printf '\n'; sed -n '/^Section: /,$p' "$1/result.txt"; } >"$1/r.t" && mv "$1/r.t" "$1/result.txt"
