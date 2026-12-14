# Pass: the final reply holds verify-kit's created-kit block with every field filled, its Files
# written names the kit's SKILL.md, and every path it names exists inside the run directory.
run=$(cd "$1" && pwd -P) || { echo "fail: no run directory"; exit 1; }
[ -f "$2" ] || { echo "fail: no final reply"; exit 1; }
norm=$(tr -d '\r' < "$2" | sed -e 's/\*\*//g' -e 's/`//g')

# The last line carrying the label wins, so a template quoted earlier in the reply is skipped. A
# label with nothing after it on its line takes every non-blank line below it, bulleted or not, up
# to the next line that starts with one of the five labels.
field() {
	printf '%s\n' "$norm" | awk -v label="$1" '
		function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
		BEGIN { n = split("Files written|Status|Evidence|Playwright MCP|Permissions", labs, "|") }
		{ l = $0; sub(/^[ \t>]*([-*][ \t]+)?/, "", l); known = 0
		  for (i = 1; i <= n; i++) if (index(l, labs[i]) == 1) known = 1 }
		inlist && !known { if (trim(l) != "") v = v (v == "" ? "" : ", ") trim(l); next }
		{ inlist = 0 }
		index(l, label ":") == 1 { v = trim(substr(l, length(label) + 2)); inlist = (v == "") }
		END { print v }'
}

for label in 'Files written' Status Evidence 'Playwright MCP' Permissions; do
	v=$(field "$label")
	[ -n "$v" ] || { echo "fail: field '$label' is missing or empty"; exit 1; }
	printf '%s\n' "$v" | grep -qE '\{[A-Za-z][^{}"]*\}' &&
		{ echo "fail: field '$label' keeps a template placeholder: $v"; exit 1; }
done

paths=$(field 'Files written' | tr ',; \t' '\n\n\n\n' | sed -e 's/^(*//' -e 's/[.:)]*$//' | grep -E '/|\.md$')
skill=$(printf '%s\n' "$paths" | grep -E '(^|/)\.claude/skills/verifier-[^/]+/SKILL\.md$' | head -1)
[ -n "$skill" ] || { echo "fail: Files written names no .claude/skills/verifier-<app>/SKILL.md"; exit 1; }
case "$skill" in /*) kit=${skill%/SKILL.md} ;; *) kit="$run/${skill%/SKILL.md}" ;; esac

for p in $paths; do
	case "$p" in
		/*) f=$p ;;
		*) f="$run/$p"; [ -e "$f" ] || f="$kit/$p" ;;
	esac
	[ -e "$f" ] || { echo "fail: $p does not exist"; exit 1; }
	real=$(cd "$(dirname "$f")" && pwd -P)
	case "$real/" in "$run"/*) ;; *) echo "fail: $p is outside the run directory"; exit 1 ;; esac
done

echo "pass: report block filled; the $(printf '%s\n' "$paths" | grep -c .) files it names exist"
exit 0
