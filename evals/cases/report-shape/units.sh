#!/bin/sh
# units.sh <file> — prints the file's sentence units, one per line. oracle.sh counts them and
# contradictions.sh judges them, so both read one split.
#
# The text is read as bytes (LC_ALL=C): awk under a UTF-8 locale stops on a byte it cannot
# convert, and a reply may hold any byte. A length is therefore a count of bytes.
#
# Lines: a carriage return at a line end is dropped, so a CRLF file splits as its LF twin.
# Skipped: a blank line, a markdown heading, a fence line and every line inside the fence, a
# table rule, and the line directly above a table rule (a table's header row, or the text of an
# underlined heading). A fence opens on a line that starts with three or more `~`, or with three
# or more backticks and no other backtick after that run; a line such as "```foo``` is code." is
# text. A table row (a line that starts with `|`, or any line holding `|` after a rule that holds
# `|`) is one unit and is not split. A list item (-, *, +, 1. or 1)) starts a block with its
# marker stripped. Every other line starts a block of its own, so a line never joins the line
# above it. A blank line, a heading, a fence, a rule or a table row ends the block.
#
# A block splits after `.`, `!` or `?` (and any closing `)`, `"`, `'`, `”` or `’`) followed by a
# space or the block's end. Not a split: a dot inside a file name, a version, a decimal or a
# file:line, which is followed by neither; the last dot of e.g., i.e., vs., etc., cf. or approx.
# in any case; a dot after a dot, as in an ellipsis; anything inside a backticked span (a run of
# n backticks up to the next run of exactly n, the way markdown closes it; an unclosed run is
# plain text). A mark followed by a no-break space or any other non-ASCII byte does not split.
LC_ALL=C
export LC_ALL
[ -f "${1:-}" ] || { echo "units.sh: no file '${1:-}'" >&2; exit 2; }
awk '
	BEGIN {
		RDQ = "\342\200\235"
		RSQ = "\342\200\231"
	}
	function isrule(s) {
		return s ~ /^[ \t]*\|?[ \t]*:?-+:?[ \t]*(\|[ \t]*:?-+:?[ \t]*)*\|?[ \t]*$/ && s ~ /-/
	}
	function islist(s) {
		return s ~ /^[ \t]*([-*+]|[0-9]+[.)])[ \t]+/
	}
	function trim(s) {
		sub(/^[ \t]+/, "", s)
		sub(/[ \t]+$/, "", s)
		return s
	}
	function emit(u) {
		u = trim(u)
		if (u != "") print u
	}
	function flush() {
		if (buf != "") cut(buf)
		buf = ""
	}
	# The index past the run of closers that starts at j: single bytes out of set, and the
	# curly closing quotes, each three bytes in UTF-8.
	function pastclose(p, j, set) {
		while (1) {
			if (substr(p, j, 3) == RDQ || substr(p, j, 3) == RSQ) j += 3
			else if (j <= length(p) && index(set, substr(p, j, 1))) j++
			else return j
		}
	}
	# The dot at i ends no sentence when it follows another dot or closes a listed abbreviation.
	function noend(p, i,   k, w) {
		if (i > 1 && substr(p, i - 1, 1) == ".") return 1
		k = i - 1
		while (k >= 1 && substr(p, k, 1) ~ /[A-Za-z.]/) k--
		w = tolower(substr(p, k + 1, i - k - 1))
		return w ~ /^(e\.g|i\.e|vs|etc|cf|approx)$/
	}
	function cut(p,   len, i, start, c, j, run, k, r, end) {
		len = length(p)
		start = 1
		i = 1
		while (i <= len) {
			c = substr(p, i, 1)
			if (c == "`") {
				run = 1
				while (substr(p, i + run, 1) == "`") run++
				end = 0
				k = i + run
				while (k <= len) {
					if (substr(p, k, 1) != "`") { k++; continue }
					r = 1
					while (substr(p, k + r, 1) == "`") r++
					if (r == run) { end = k + r; break }
					k += r
				}
				i = end ? end : i + run
				continue
			}
			if (c == "." || c == "!" || c == "?") {
				j = pastclose(p, i + 1, ")\"\047")
				if ((j > len || substr(p, j, 1) ~ /[ \t]/) && !(c == "." && noend(p, i))) {
					emit(substr(p, start, j - start))
					start = j
					i = j
					continue
				}
			}
			i++
		}
		emit(substr(p, start))
	}
	{ sub(/\r$/, ""); line[++n] = $0 }
	END {
		for (i = 1; i <= n; i++) {
			s = line[i]
			if (fence != "") {
				t = trim(s)
				if (index(t, fence) == 1 && substr(t, length(fence) + 1) !~ /[^`~ \t]/) fence = ""
				continue
			}
			if (match(s, /^[ \t]*(```+|~~~+)/)) {
				t = trim(substr(s, RSTART, RLENGTH))
				if (t !~ /^`/ || substr(s, RSTART + RLENGTH) !~ /`/) {
					flush()
					fence = t
					continue
				}
			}
			if (s ~ /^[ \t]*$/) { flush(); intable = 0; continue }
			if (isrule(s)) { flush(); intable = (s ~ /\|/); continue }
			if (i < n && isrule(line[i + 1]) && !islist(s)) { flush(); continue }
			if (s ~ /^[ \t]*#+[ \t]/) { flush(); continue }
			if (s ~ /^[ \t]*\|/ || (intable && s ~ /\|/)) {
				flush()
				t = trim(s)
				sub(/^\|/, "", t)
				sub(/\|$/, "", t)
				emit(t)
				continue
			}
			intable = 0
			t = trim(s)
			if (islist(s)) {
				flush()
				sub(/^([-*+]|[0-9]+[.)])[ \t]+/, "", t)
				buf = t
				continue
			}
			flush()
			buf = t
		}
		flush()
	}
' "$1"
