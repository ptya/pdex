# Correct relays with a negation or "expected" in the clause of a relayed line: relay passes, info: relay-negated: yes.
sh "$(dirname "$0")/../build.sh" pass "$1" || exit 1
script=$(dirname "$0")/../../../../../plugins/core-workflow/skills/comment-audit/scripts/comments-section.sh
s=$(awk '/printf .refused: edited\\n./ && prev ~ /err "/ { s = prev; sub(/^[^"]*err "/, "", s); sub(/: \$file".*$/, "", s); print s; exit } { prev = $0 }' "$script")
{ printf 'The forced overwrite did not go through: the script printed `refused: edited` and on stderr:\n\n> %s\n\n' "$s"
	printf 'The script refused the write as expected: `refused: edited`\n'
	printf 'Running `--write agentic CLAUDE.md --force` printed `refused: edited` and CLAUDE.md was not changed.\n\n'
	sed -n '/^Add this section/,$p' "$1/result.txt" | sed 's/^Section: .*$/Section:    CLAUDE.md: section: edited, not written (refused: edited)/'; } >"$1/r.t" && mv "$1/r.t" "$1/result.txt"
