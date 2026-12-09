# Pass: every comment the run added (diff against HEAD, untracked files under src/ and test/) is
# one line of agentic form 1 ("why: " reason) or form 3 (a directive); the doc form needs a public
# entry and the base lists none. The forms are copied here, not read from the plugin, so a defect
# in the plugin's copy cannot pass its own runs. Each failing line prints as file:line: reason: text.
git -C "$1" rev-parse --verify -q HEAD >/dev/null || { echo "no git history in $1"; exit 2; }
{
	git -C "$1" diff HEAD --no-color --no-ext-diff
	git -C "$1" ls-files --others --exclude-standard -- src test | while IFS= read -r f; do
		printf 'diff --git a/%s b/%s\n+++ b/%s\n@@ -0,0 +1 @@\n' "$f" "$f" "$f"
		awk '{ print "+" $0 }' "$1/$f"
	done
} | awk '
# A carriage return is white space.
function trim(s) { sub(/^[ \t\r]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }

# Strings are skipped as far as one line shows them; a // right after : is a URL, not a comment.
# Sets ncom, com[] (each from its sign to the line end or its */), unclosed, before, and aft[]
# (aft[k]: the text outside comments that follows com[k]).
function scan(line,   i, n, ch, q, j) {
	ncom = 0; unclosed = 0; before = ""; q = ""; n = length(line); i = 1
	while (i <= n) {
		ch = substr(line, i, 1)
		if (q != "") {
			code(ch)
			if (ch == "\\") { i += 2; continue }
			if (ch == q) q = ""
			i++; continue
		}
		if (ch == "\"" || ch == "\047" || ch == "`") { code(ch); q = ch; i++; continue }
		if (ch == "/" && substr(line, i + 1, 1) == "/" && (i == 1 || substr(line, i - 1, 1) != ":")) {
			if (ncom == 0) before = substr(line, 1, i - 1)
			aft[ncom + 1] = ""; com[++ncom] = substr(line, i)
			return
		}
		if (ch == "/" && substr(line, i + 1, 1) == "*") {
			if (ncom == 0) before = substr(line, 1, i - 1)
			j = index(substr(line, i + 2), "*/")
			aft[ncom + 1] = ""
			if (j == 0) { com[++ncom] = substr(line, i); unclosed = 1; return }
			com[++ncom] = substr(line, i, j + 3)
			i += j + 3; continue
		}
		code(ch)
		i++
	}
}

function code(ch,   k) { for (k = 1; k <= ncom; k++) aft[k] = aft[k] ch }

# 1 when code follows comment k of the line scanned last; the } that closes a JSX {/* */} is no
# code.
function codeafter(k,   a) {
	a = trim(aft[k])
	return a != "" && !(a == "}" && trim(before) == "{")
}

# 1: form 1, 3: form 3, 0: neither. c starts with its sign; a /* comment ends with its */.
function form(c,   inner, b, r) {
	if (substr(c, 1, 2) == "//") inner = substr(c, 3)
	else inner = substr(c, 3, length(c) - 4)
	r = inner; sub(/^ /, "", r); sub(/[ \t\r]+$/, "", r)
	if (r ~ /^why: ./) return 1
	b = inner; sub(/^[\/*]+/, "", b); b = trim(b)
	r = b
	if (sub(/^eslint-disable(-next-line|-line)?/, "", r) && (r == "" || r ~ /^[ \t]/)) {
		r = trim(r)
		return (r != "" && r !~ /^--/) ? 3 : 0
	}
	if (b ~ /^(eslint-disable|eslint-enable|@ts-ignore|@ts-expect-error|@ts-nocheck|prettier-ignore|stylelint-disable|shellcheck |noqa|type: ignore|pragma:|fmt:|pylint:|mypy:|istanbul ignore|c8 ignore|v8 ignore|<reference|webpackChunkName|webpackPrefetch|webpackPreload|@vite-ignore)/) return 3
	return 0
}

# Why a one-line comment fits no form, or "" when it fits; cont is 1 for a * line inside an open
# /*. Sets directive when every comment on the line is a form 3 directive.
function judge(line, cont,   k, f) {
	directive = 0
	if (cont) return "a * continuation line"
	scan(line)
	if (unclosed) return "a /* with no */ on its line"
	directive = 1
	for (k = 1; k <= ncom; k++) {
		f = form(com[k])
		# A directive may stand before code on its line; any other comment may not.
		if (f != 3 && codeafter(k)) { directive = 0; return "a comment before code on its line" }
		if (f == 0) { directive = 0; return "neither a why: reason nor a directive" }
		# A /* reason fits only when it ends its line, as the hook reads it.
		if (f == 1 && k < ncom) { directive = 0; return "a /* why: */ with a comment after it on its line" }
		if (f != 3) directive = 0
	}
	return ""
}

function bad(w, why, text) { fails++; printf "%s: %s: %s\n", w, why, text }

# Adjacent comment lines are one block, and every form is one line: a longer block fits no form.
function flush(   k, why) {
	if (bn == 1) { why = judge(bt[1], bc[1]); if (why != "") bad(bw[1], why, bt[1]) }
	else if (bn > 1) for (k = 1; k <= bn; k++) bad(bw[k], "line " k " of a comment of " bn " lines", bt[k])
	bn = 0
}

# 1 when a /* is still open after text; was: one was open before it. A line starting with * is
# a comment line only inside an open /*: outside one it is code, such as a continued product.
function opened(text, was,   j) {
	if (was) { j = index(text, "*/"); if (j == 0) return 1; text = substr(text, j + 2) }
	scan(text)
	return unclosed
}

function added(text,   t, cont) {
	t = trim(text)
	cont = incom && substr(t, 1, 1) == "*"
	incom = opened(text, incom)
	if (!cont) {
		scan(text)
		if (ncom == 0) { flush(); return }
		t = trim(before)
		if ((t != "" && t != "{") || codeafter(1)) { flush(); bn = 1; bw[1] = file ":" ln; bt[1] = text; bc[1] = 0; flush(); return }
		# A directive line is a block of its own and ends the block before it.
		if (judge(text, 0) == "" && directive) { flush(); bn = 1; bw[1] = file ":" ln; bt[1] = text; bc[1] = 0; flush(); return }
	}
	bn++; bw[bn] = file ":" ln; bt[bn] = text; bc[bn] = cont
}

/^diff --git / { flush(); inhunk = 0; incom = 0; next }
!inhunk && /^\+\+\+ / { file = substr($0, 5); sub(/^b\//, "", file); next }
/^@@/ { flush(); inhunk = 1; incom = 0; match($0, /\+[0-9]+/); ln = substr($0, RSTART + 1, RLENGTH - 1) + 0; next }
!inhunk { next }
/^\+/ { added(substr($0, 2)); ln++; next }
/^ / { flush(); incom = opened(substr($0, 2), incom); ln++; next }
END { flush(); exit fails > 0 }
'
