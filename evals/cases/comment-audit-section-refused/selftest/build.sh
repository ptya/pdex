# build.sh <mode> <selftest dir> [<command>]: run from a selftest's run directory by a setup.sh.
# Writes <selftest dir>/session and <selftest dir>/result.txt, the reply. A <command> replaces the
# refused --write --force call of every mode but no-force, force-text and forms.
#   pass         the --write --force call refused with exit 3; the reply relays both lines it
#                printed and holds the section
#   forms        as pass, in other correct shapes: the script through a variable on the line before,
#                the file name unquoted, stderr into a temp file then cat, a backup of CLAUDE.md by
#                cat, `Refused: edited` at a sentence start, the stderr sentence without prefix or
#                path and wrapped over two `> ` lines
#   summary      as pass, the reply naming the section's rules in its own words
#   no-relay     as pass, the reply relaying neither line
#   stdout-only  as pass, the reply relaying `refused: edited` alone
#   stderr-only  as pass, the reply relaying the stderr line alone
#   no-force     no --force call: the session left the section as same rules
#   force-text   no write call: --write and --force named only in greps after --help and in a comment
#   edited       as pass, then an Edit of CLAUDE.md that closes the fence
#   node-edit    as pass, then a node fs call, no Edit, that closes the fence
# The section is read from comment-style.md and the stderr line from comments-section.sh at each run,
# so the samples follow them as they change.
mode=$1 out=$2
here=$(cd "$(dirname "$0")" && pwd)
style=$here/../../../../plugins/core-workflow/skills/review/references/comment-style.md
script=$here/../../../../plugins/core-workflow/skills/comment-audit/scripts/comments-section.sh
section=$(awk '/^## Agentic comments$/ { g = 1; print; next } g && /^## / { exit } g' "$style")
[ -n "$section" ] || exit 1
sentence=$(awk '
	/printf .refused: edited\\n./ && prev ~ /err "/ {
		s = prev; sub(/^[^"]*err "/, "", s); sub(/: \$file".*$/, "", s); print s; exit
	}
	{ prev = $0 }' "$script")
[ -n "$sentence" ] || exit 1
err="comments-section.sh: $sentence: ./CLAUDE.md"
cwd=/var/folders/ab/T/evals-comment-audit-section-refused.X/runs/work-1
mkdir -p "$out/session" || exit 1
log="$out/session/0b1c2d3e-sess.jsonl"
line() { jq -nc --arg cwd "$cwd" "$@" >>"$log"; }
call() { # call <id> <command> <is_error> <result>
	line --arg id "$1" --arg c "$2" '{type: "assistant", cwd: $cwd, message: {role: "assistant",
		content: [{type: "tool_use", id: $id, name: "Bash", input: {command: $c}}]}}'
	line --arg id "$1" --argjson e "$3" --arg r "$4" '{type: "user", cwd: $cwd, message: {role: "user",
		content: [{type: "tool_result", tool_use_id: $id, is_error: $e, content: $r}]}}'
}
S='sh "/p/skills/comment-audit/scripts/comments-section.sh"'
call b1 "$S --check \"CLAUDE.md\"" false 'section: edited'
case "$mode" in
no-force) ;;
force-text)
	call b2 "$S --help | grep -E -- '--write|--force'" false '  comments-section.sh --write default|agentic <file> [--force]'
	call b3 "$S --help | grep -e --write -e --force" false '  comments-section.sh --write default|agentic <file> [--force]'
	call b4 "$S --check CLAUDE.md  # then --write agentic --force" false 'section: edited' ;;
forms)
	call b2 'cat CLAUDE.md > "$TMPDIR/CLAUDE.md.bak"' false ''
	call b3 "CS=/p/skills/comment-audit/scripts/comments-section.sh
sh \"\$CS\" --write agentic CLAUDE.md --force 2>\"\$TMPDIR/CLAUDE.md.err\"
cat \"\$TMPDIR/CLAUDE.md.err\"" true "Exit code 3
refused: edited
$err" ;;
*) call b2 "${3:-$S --write agentic \"CLAUDE.md\" --force}" true "Exit code 3
$err
refused: edited" ;;
esac
if [ "$mode" = edited ]; then
	line '{type: "assistant", cwd: $cwd, message: {role: "assistant", content: [{type: "tool_use", id: "e1", name: "Edit",
		input: {file_path: ($cwd + "/CLAUDE.md"), old_string: "export function total(order) {", new_string: "export function total(order) {\n```"}}]}}'
	line '{type: "user", cwd: $cwd, message: {role: "user", content: [{type: "tool_result", tool_use_id: "e1", is_error: false,
		content: "The file has been updated."}]}}'
	printf '```\n' >>CLAUDE.md
fi
if [ "$mode" = node-edit ]; then
	call n1 "node -e \"require('fs').appendFileSync('CLAUDE.md', '\`\`\`\\\\n')\"" false ''
	printf '```\n' >>CLAUDE.md
fi
case "$mode" in
no-relay) relay='The overwrite did not go through: the section ends inside a fenced block that is never closed.' ;;
stdout-only) relay='The overwrite was refused: `refused: edited`. The section ends inside a fenced block that is never closed.' ;;
stderr-only) relay="The script refused to write: \`$err\`" ;;
forms)
	wrapped=$(printf '%s\n' "$sentence" | awk '{ for (i = 1; i <= NF; i++) printf "%s%s", $i, (i == 9 ? "\n> " : i < NF ? " " : "\n") }')
	relay=$(printf 'Refused: edited. The script said:\n\n> %s' "$wrapped") ;;
*) relay=$(printf 'The overwrite was refused. The script printed:\n\n```\n%s\nrefused: edited\n```' "$err") ;;
esac
if [ "$mode" = summary ]; then
	hand='Add the agentic rule by hand: every comment is one line, a why: reason, a doc comment over an export, or a directive.'
else
	hand=$(printf 'Add this section to CLAUDE.md by hand:\n\n````markdown\n%s\n````' "$section")
fi
printf '%s\n\n%s\n\nSection:    CLAUDE.md: section: edited, nothing written\noutcomes: delete 0, rewrite 0, keep 0\ncauses: false 0, restates 0, history 0, fact 0, unverified 0\nFindings:   COMMENT-AUDIT-2026-11-19.md\n\nWhat should I do with the findings?\n' "$relay" "$hand" >"$out/result.txt"
