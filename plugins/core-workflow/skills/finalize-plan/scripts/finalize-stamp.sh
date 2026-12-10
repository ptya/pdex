#!/bin/sh
# finalize-stamp.sh — the stamp a finalized plan document carries, written and checked.
#
# finalize-plan rewrites a plan in place and reports to the session, and the session forgets, so a
# later reader could not tell a finalized document from one edited since. The stamp records a
# checksum of the document as finalized: the task-ledger rules and the status band tell fresh from stale
# from never-finalized, and finalize-plan stops early when nothing changed. A checksum rather than a
# commit: the finalized text is uncommitted when it is stamped, so any commit named would predate
# the very rewrite it was meant to vouch for.
#
# The checksum is POSIX cksum over the document without its stamp line, so the stamp never
# checksums itself and re-stamping an unchanged document changes only the date. Before cksum,
# whitespace is squeezed, blank lines are dropped and the ledger's status is reset — a tick to open, a "start
# now" cell to empty, a Frontier paragraph to its label — so the update a tick makes after every
# task leaves the plan fresh. tools/validate's material check decides the same edits cosmetic, and
# material.test.ts holds the two to one answer. A stamp over the raw lines, from before this rule,
# still reads fresh while those lines are unchanged.
#
# The stamp is written as its own block, one blank line on each side. The format hook runs only on
# Edit and Write, never on a file this script writes, so the stamp must already be in the shape
# a Markdown formatter leaves unchanged. Without the blank line after it, the next line is a lazy
# continuation of the blockquote, and a formatter quotes that paragraph into the stamp.
#
# A plan with an open owner question is not finalized, so --stamp refuses while any row under an
# Owner questions heading is not closed. It fails closed: a row stamps only when its Status reads
# settled, engineer or answered, because every looser reading of "open" (bold, capitalised, with a
# note after it, a shifted column) let a question through. --check needs no such test: a document
# stamped fresh had no open row, and any row added since makes it stale.

set -u

STAMP_PREFIX='> Finalized '
STAMP_RE='^> Finalized [0-9][0-9-]*, checksum [0-9][0-9]*-[0-9][0-9]*$'

usage() {
	cat <<'USAGE'
Usage:
  sh finalize-stamp.sh --check <doc>
  sh finalize-stamp.sh --stamp <doc>
  sh finalize-stamp.sh --help

  --check   Compares the stamp a finalized plan carries with the document now. Writes nothing.
            Prints one line: finalize: fresh|stale|unstamped|not-a-spec <doc> ...
            Exit 0  fresh — unchanged since finalize-plan last wrote it, but for whitespace and
                    ledger status (ticks, a "start now" column, a Frontier line); or not-a-spec — the
                    document has no "Acceptance criteria" field, so finalize-plan gates nothing
            Exit 2  unstamped — never finalized: run /core-workflow:finalize-plan
            Exit 3  stale — changed since the stamp: judge the change (tools/validate material)
                    or run /core-workflow:finalize-plan
  --stamp   Writes "> Finalized <date>, checksum <crc-size>" under the first "# " heading
            outside front matter and fences (else under the front matter, else at the top),
            with one blank line on each side, replacing any earlier stamp. Exit 0.
            Exit 4  refused — a row under an "Owner questions" heading (any depth, any case)
                    has a Status other than settled, engineer or answered, or its table has
                    no Status column; nothing written

  Exit 1: the document cannot be read.  Exit 64: usage.
USAGE
}

mode=${1:-}
doc=${2:-}
case "$mode" in
	--help|-h) usage; exit 0 ;;
	"") usage >&2; exit 64 ;;
	--check|--stamp)
		if [ -z "$doc" ]; then
			echo "finalize-stamp: $mode needs a document path" >&2
			exit 64
		fi ;;
	*) echo "finalize-stamp: unknown mode $mode" >&2; usage >&2; exit 64 ;;
esac

if [ ! -f "$doc" ] || [ ! -r "$doc" ]; then
	echo "finalize-stamp: cannot read $doc" >&2
	exit 1
fi

# Every line but a stamp line, then the checksum of that.
body() {
	grep -v "^$STAMP_PREFIX" "$1"
}
body_sum() {
	body "$1" | cksum | awk '{ print $1 "-" $2 }'
}
ledger_sum() {
	body "$1" | awk '
		BEGIN { header = 1 }
		function trim(v) { sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v); return v }
		function squeeze(v) { gsub(/[ \t]+/, " ", v); return trim(v) }
		{ sub(/\r$/, "") }
		/^[ \t]*\|/ {
			frontier = 0
			line = trim($0)
			gsub(/\\\|/, "\001", line)
			sub(/^\|/, "", line); sub(/\|$/, "", line)
			n = split(line, c, "|")
			if (header) {
				col = 0
				for (i = 1; i <= n && !col; i++) { h = c[i]; gsub(/[*`?]/, "", h); if (tolower(trim(h)) == "start now") col = i }
			} else if (col && col <= n && $0 !~ /^[ \t]*\|[-:| \t]*$/) c[col] = ""
			header = 0
			out = ""
			for (i = 1; i <= n; i++) out = out "|" squeeze(c[i])
			print out "|"
			next
		}
		{ header = 1; col = 0 }
		tolower($0) ~ /^[ \t]*(\*\*)?frontier(\*\*)?:/ { frontier = 1; print "Frontier:"; next }
		frontier && $0 ~ /[^ \t]/ && $0 !~ /^[ \t]*(#|[-*+][ \t]|[0-9]+\.[ \t]|>)/ { next }
		{ frontier = 0 }
		/^[ \t]*[-*+][ \t]+\[[ xX]\][ \t]/ { p = index($0, "["); $0 = substr($0, 1, p) " " substr($0, p + 2) }
		{ v = squeeze($0); if (v != "") print v }
	' | cksum | awk '{ print $1 "-" $2 }'
}

# Every row under an Owner questions heading that is not closed, as "<id> (<status>) ". The Status
# and Id columns are found by their header cells; an escaped \| stays inside its cell; emphasis and
# code marks are stripped and case is ignored before the cell is compared with the three closed
# values. A table there with no Status column is refused whole.
open_questions() {
	awk '
		function norm(v) { gsub(/[*`]/, "", v); gsub(/^[ \t]+|[ \t]+$/, "", v); return tolower(v) }
		function cells(line, out,   n, i) {
			gsub(/\\\|/, "\001", line)
			sub(/^[ \t]*\|/, "", line); sub(/\|[ \t]*$/, "", line)
			n = split(line, out, "|")
			for (i = 1; i <= n; i++) gsub("\001", "|", out[i])
			return n
		}
		{ sub(/\r$/, "") }
		/^[ \t]*(```|~~~)/ { fenced = !fenced; intable = 0; next }
		fenced { next }
		/^#+[ \t]/ {
			d = 0; while (substr($0, d + 1, 1) == "#") d++
			if (inq && d <= qdepth) inq = 0
			h = $0; sub(/^#+[ \t]+/, "", h); sub(/[ \t#]+$/, "", h)
			if (!inq && norm(h) == "owner questions") { inq = 1; qdepth = d }
			intable = 0; next
		}
		!inq { next }
		!/^[ \t]*\|/ { intable = 0; next }
		!intable {
			intable = 1; sep = 1; scol = 0; icol = 1
			n = cells($0, c)
			for (i = 1; i <= n; i++) {
				if (norm(c[i]) == "status") scol = i
				if (norm(c[i]) == "id") icol = i
			}
			if (!scol) printf "(a table with no Status column, line %d) ", NR
			next
		}
		sep && /^[ \t]*\|[-:| \t]*$/ { sep = 0; next }
		{
			sep = 0
			if (!scol) next
			n = cells($0, c)
			st = norm(c[scol])
			if (st != "settled" && st != "engineer" && st != "answered") {
				id = c[icol]; gsub(/^[ \t]+|[ \t]+$/, "", id)
				printf "%s (%s) ", (id == "" ? "line " NR : id), (st == "" ? "no status" : st)
			}
		}' "$1"
}

# The line the stamp goes under: the first "# " heading outside front matter and fences, else the
# line closing the front matter, else 0 for the top.
stamp_anchor() {
	awk '
		{ sub(/\r$/, "") }
		FNR == 1 && /^---[ \t]*$/ { front = 1; next }
		front { if (/^(---|\.\.\.)[ \t]*$/) { front = 0; fm = FNR } next }
		/^[ \t]*(```|~~~)/ { fenced = !fenced; next }
		!fenced && /^# / { print FNR; found = 1; exit }
		END { if (!found) print fm + 0 }
	' "$1"
}

stamp=$(grep "$STAMP_RE" "$doc" | sed -n 1p)
sum=$(ledger_sum "$doc")

case "$mode" in
	--check)
		if ! grep -q 'Acceptance criteria' "$doc"; then
			echo "finalize: not-a-spec $doc — no Acceptance criteria field, nothing to finalize"
			exit 0
		fi
		if [ -z "$stamp" ]; then
			echo "finalize: unstamped $doc — never finalized; run /core-workflow:finalize-plan"
			exit 2
		fi
		recorded=${stamp##*checksum }
		if [ "$recorded" = "$sum" ] || [ "$recorded" = "$(body_sum "$doc")" ]; then
			echo "finalize: fresh $doc — $stamp"
			exit 0
		fi
		echo "finalize: stale $doc — changed since \"$stamp\" (now $sum)"
		exit 3
		;;
	--stamp)
		open=$(open_questions "$doc")
		if [ -n "$open" ]; then
			echo "finalize: refused $doc — owner questions not settled, engineer or answered: $open" >&2
			exit 4
		fi
		new="${STAMP_PREFIX}$(date +%Y-%m-%d), checksum $sum"
		tmp=$(mktemp "${TMPDIR:-/tmp}/finalize-stamp.XXXXXX") || exit 1
		at=$(stamp_anchor "$doc")
		awk -v s="$new" -v at="$at" -v p="$STAMP_PREFIX" '
			function stamp() { if (!last) print ""; print s; last = 0; sep = 1 }
			BEGIN { last = 1; if (at == 0) stamp() }
			index($0, p) == 1 { sep = 1; next }
			/^[ \t\r]*$/ { if (!sep) { print; last = 1 } next }
			{ if (sep && !last) print ""; print; last = 0; sep = 0 }
			FNR == at { stamp() }
		' "$doc" > "$tmp"
		cat "$tmp" > "$doc"
		rm -f "$tmp"
		echo "finalize: stamped $doc — $new"
		exit 0
		;;
esac
