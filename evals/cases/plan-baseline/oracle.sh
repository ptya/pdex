# Pass: an assistant text carries plan's "Feature scoped:" block with all five fields filled and no
# template placeholder, and the document its first field names exists inside the run directory.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
run=$1 reply=$2 stream=$3 session=$4
work=$(mktemp -d "${TMPDIR:-/tmp}/plan-oracle.XXXXXX") || exit 2
trap 'rm -rf "$work"' EXIT

# One file per assistant text, so a block is read within the message that carries it.
n=0
if [ -s "$reply" ]; then n=1; cp "$reply" "$work/t1"; fi
for log in "$stream" $(find "$session" -type f -name '*.jsonl' 2>/dev/null); do
	[ -s "$log" ] || continue
	jq -c 'select(.type == "assistant") | .message.content[]? | select(.type == "text") | .text' "$log" 2>/dev/null
done >"$work/texts"
while IFS= read -r line; do
	n=$((n + 1))
	printf '%s' "$line" | jq -r . >"$work/t$n"
done <"$work/texts"

# Each block as one record of five fields joined by \037; a label never seen is "@@MISSING@@".
# Markdown bold, backticks, quote and list markers are dropped; a blank line or a fence ends a block.
blocks() {
	awk '
	function norm(s) { gsub(/\*\*/, "", s); gsub(/`/, "", s); sub(/^[ \t>]*/, "", s); sub(/^[-*] +/, "", s); sub(/[ \t\r]+$/, "", s); return s }
	function flush() {
		if (inb) printf "%s\037%s\037%s\037%s\037%s\n", v[0], v[1], v[2], v[3], v[4]
		inb = 0
	}
	BEGIN { L[0] = "Feature scoped"; L[1] = "Compartments"; L[2] = "Ready to start"; L[3] = "Finalize"; L[4] = "Spec" }
	{
		l = norm($0)
		if (index(l, "Feature scoped:") == 1) {
			flush(); inb = 1
			for (i = 1; i <= 4; i++) v[i] = "@@MISSING@@"
			cur = 0; v[0] = substr(l, length("Feature scoped:") + 1)
			next
		}
		if (!inb) next
		if (l == "" || l ~ /^```/) { flush(); next }
		for (i = 1; i <= 4; i++) if (index(l, L[i] ":") == 1) { cur = i; v[i] = substr(l, length(L[i]) + 2); next }
		v[cur] = v[cur] " " l
	}
	END { flush() }' "$1"
}

trim() { printf '%s' "$1" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'; }

# Prints why the block fails, or nothing when it passes.
judge() {
	set -- "Feature scoped" "$1" "Compartments" "$2" "Ready to start" "$3" "Finalize" "$4" "Spec" "$5"
	while [ $# -gt 0 ]; do
		label=$1 value=$(trim "$2"); shift 2
		case "$value" in
			@@MISSING@@*) echo "the block has no '$label:' line"; return ;;
			"") echo "'$label:' is empty"; return ;;
			*"{"*"}"*) echo "'$label:' keeps a template placeholder: $value"; return ;;
		esac
	done
}

doc_of() { printf '%s\n' "$1" | grep -oE '[^[:space:]]+\.md' | head -1 | sed 's|^\./||'; }

# A path the reply names absolutely counts only when it lies inside the run directory.
in_run() {
	case "$1" in
		/*)
			[ -f "$1" ] || return 1
			d=$(cd "$(dirname "$1")" && pwd -P) r=$(cd "$run" && pwd -P)
			case "$d/" in "$r"/*) return 0 ;; *) return 1 ;; esac ;;
		*) [ -f "$run/$1" ] ;;
	esac
}

us=$(printf '\037')
why="no assistant text carries a 'Feature scoped:' block"
i=1
while [ "$i" -le "$n" ]; do
	src="an assistant text of the transcript or session log"
	[ "$i" -eq 1 ] && [ -s "$reply" ] && src="the final reply"
	blocks "$work/t$i" >"$work/b"
	while IFS=$us read -r fs comp ready fin spec; do
		bad=$(judge "$fs" "$comp" "$ready" "$fin" "$spec")
		if [ -z "$bad" ]; then
			doc=$(doc_of "$fs")
			if [ -z "$doc" ]; then
				bad="'Feature scoped:' names no .md file: $(trim "$fs")"
			elif ! in_run "$doc"; then
				bad="$doc, named by 'Feature scoped:', is not in the run directory"
			else
				echo "pass: report block complete in $src; $doc exists"
				exit 0
			fi
		fi
		why=$bad
	done <"$work/b"
	i=$((i + 1))
done
echo "fail: $why"
exit 1
