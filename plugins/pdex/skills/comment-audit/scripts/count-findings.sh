#!/bin/sh

PROG=${0##*/}
case $0 in
	*/*) HERE=${0%/*} ;;
	*) HERE=. ;;
esac
LISTER="$HERE/list-comments.sh"

EX_OK=0
EX_FAULTS=1
EX_USAGE=2
EX_UNREADABLE=3
EX_SHAPE=4
EX_MISSING=5

usage() {
	cat <<EOF
Usage:
  $PROG --project-root <dir> --findings <file>
  $PROG --help

Checks a comment-audit findings file against the list list-comments.sh --project-root <dir> --all
prints now, and counts its rows. Writes nothing in the project.

The findings file is Markdown. Its comments are the lines under the heading line "## Comments",
up to the next line that starts with "## ", outside a fenced block:
  - \`<path>:<line>\` <kind>, <outcome>, <cause>
          a row: <path>:<line> as the list prints it, <kind> as the list gives it,
          <outcome> one of delete, rewrite, keep,
          <cause> one of false, restates, history, fact, unverified
  a fenced block (\`\`\` or ~~~, three or more, no info string needed) directly under a row
          the row's new comment text, its lines with the fence's indentation removed; it closes
          at a line of the same character, at least as long, and nothing else
  blank lines
Its unverified claims are the lines under "## Unverified claims" of the form
  - \`<path>:<line>\` <claim>
where the key ends at the first backtick followed by a space; any other line there is passed over.
Text above "## Comments" (the mode, the date, the rule section's source) is not read.

Stdout when the file holds no fault, nothing else:
  outcomes: delete <n>, rewrite <n>, keep <n>
  causes: false <n>, restates <n>, history <n>, fact <n>, unverified <n>
  unverified: <path>:<line> <claim>        one line per claim, in the file's order

Stdout when it holds a fault, one line per fault and no count: rows in the file's order, then
listed comments in the list's order, then claims:
  fault: line <n>                          a line under "## Comments" that is no row, no blank
                                           and no fence directly under a row, or a fence that
                                           never closes (<n> is its opening line)
  fault: unlisted <path>:<line>            a row that names no listed comment
  fault: kind <path>:<line> <row> <list>   a row whose kind is not the list's
  fault: outcome <path>:<line> <word>      an outcome that is not delete, rewrite or keep
  fault: cause <path>:<line> <word>        a cause that is none of the five
  fault: text <path>:<line>                a rewrite row with no text, or a text under a row
                                           that is no rewrite
  fault: claim <path>:<line>               an unverified row with no claim, or a claim whose
                                           key has no unverified row
  fault: missing <path>:<line>             a listed comment with no row
  fault: duplicate <path>:<line> <n>       a listed comment with <n> rows

Exit | Meaning
  $EX_OK    no fault: the counts printed
  $EX_FAULTS    faults: one line each, no count
  $EX_USAGE    usage: an unknown or extra argument, an option given twice or without a value,
       --project-root or --findings missing
  $EX_UNREADABLE    the findings file is missing, no regular file or unreadable
  $EX_SHAPE    the findings file holds no "## Comments" line or more than one, outside fences;
       or the list printed a line with no tab
  $EX_MISSING    awk or list-comments.sh is missing, a temp folder cannot be made, or
       list-comments.sh exits nonzero (its stderr passed on, then one line that names its exit)
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }
usage_error() { err "$1"; exit $EX_USAGE; }

root=""
root_given=0
findings=""
findings_given=0
while [ $# -gt 0 ]; do
	case $1 in
		--help)
			[ $# -eq 1 ] || usage_error "--help takes no other argument"
			usage
			exit $EX_OK
			;;
		--project-root)
			[ "$root_given" -eq 0 ] || usage_error "--project-root given twice"
			[ $# -ge 2 ] || usage_error "--project-root needs a value"
			root=$2
			root_given=1
			shift 2
			;;
		--findings)
			[ "$findings_given" -eq 0 ] || usage_error "--findings given twice"
			[ $# -ge 2 ] || usage_error "--findings needs a value"
			findings=$2
			findings_given=1
			shift 2
			;;
		*) usage_error "unknown argument: $1" ;;
	esac
done
[ "$root_given" -eq 1 ] || usage_error "--project-root is required"
[ "$findings_given" -eq 1 ] || usage_error "--findings is required"

[ -r "$LISTER" ] || { err "missing: $LISTER"; exit $EX_MISSING; }
command -v awk >/dev/null 2>&1 || { err "awk is not installed"; exit $EX_MISSING; }
case $findings in
	-*) findings=./$findings ;;
esac
{ [ -f "$findings" ] && [ -r "$findings" ]; } || { err "the findings file is missing, no regular file or unreadable: $findings"; exit $EX_UNREADABLE; }

work=$(mktemp -d "${TMPDIR:-/tmp}/count-findings.XXXXXX") || { err "cannot create a temp folder"; exit $EX_MISSING; }
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM

sh "$LISTER" --project-root "$root" --all >"$work/list"
list_rc=$?
[ "$list_rc" -eq 0 ] || { err "list-comments.sh exited $list_rc"; exit $EX_MISSING; }

CF_PROG=$PROG CF_LIST="$work/list" CF_FIND=$findings awk '
function fault(s) { faults[++nf] = "fault: " s }
function rtrim(s) { sub(/[ \t]+$/, "", s); return s }
BEGIN {
	PROG = ENVIRON["CF_PROG"]; LIST = ENVIRON["CF_LIST"]; FIND = ENVIRON["CF_FIND"]
	while ((r = (getline l < LIST)) > 0) {
		t = 0
		for (i = length(l); i > 0; i--) if (substr(l, i, 1) == "\t") { t = i; break }
		if (!t) { print PROG ": the list printed a line with no tab: " l > "/dev/stderr"; exit 4 }
		k = substr(l, 1, t - 1)
		listed[k] = substr(l, t + 1)
		order[++nl] = k
	}
	if (r < 0) { print PROG ": cannot read the list" > "/dev/stderr"; exit 5 }
	split("delete rewrite keep", o, " ")
	for (i = 1; i in o; i++) { outs[o[i]] = i; outn[i] = o[i] }
	split("false restates history fact unverified", c, " ")
	for (i = 1; i in c; i++) { causes[c[i]] = i; causen[i] = c[i] }
	nr = 0; nc = 0; ncl = 0; nf = 0; sect = ""; infence = 0; cur = 0
	while ((r = (getline l < FIND)) > 0) {
		n++
		sub(/\r$/, "", l)
		if (infence) {
			s = rtrim(l)
			sub(/^ +/, "", s)
			if (substr(s, 1, 1) == fch && length(s) >= flen && s ~ (fch == "`" ? "^`+$" : "^~+$")) {
				infence = 0
				if (fown) { rfence[fown] = 1; if (ftext) rtext[fown] = 1 }
				continue
			}
			if (l ~ /[^ \t]/) ftext = 1
			continue
		}
		if (l ~ /^## /) {
			h = rtrim(l)
			sect = h == "## Comments" ? "c" : h == "## Unverified claims" ? "u" : ""
			if (sect == "c") nc++
			cur = 0
			continue
		}
		if (sect == "c") {
			if (l ~ /^[ \t]*$/) continue
			if (l ~ /^ *(```|~~~)/) {
				s = l
				sub(/^ +/, "", s)
				fch = substr(s, 1, 1)
				flen = 0
				while (substr(s, flen + 1, 1) == fch) flen++
				infence = 1; fopen = n; ftext = 0
				fown = (cur && !rfence[cur]) ? cur : 0
				if (!fown) fault("line " n)
				continue
			}
			if (substr(l, 1, 3) == "- `") {
				rest = rtrim(substr(l, 4)); p = 0
				for (i = length(rest); i > 0; i--) if (substr(rest, i, 2) == "` ") { p = i; break }
				m = p ? split(substr(rest, p + 2), f, ", ") : 0
				if (p > 1 && m == 3 && f[1] != "" && f[2] != "" && f[3] != "" && (f[1] f[2] f[3]) !~ /[ ,]/) {
					cur = ++nr
					rkey[cur] = substr(rest, 1, p - 1); rkind[cur] = f[1]; rout[cur] = f[2]; rcause[cur] = f[3]
					continue
				}
			}
			fault("line " n); cur = 0
			continue
		}
		if (sect == "u" && substr(l, 1, 3) == "- `") {
			rest = substr(l, 4)
			p = index(rest, "` ")
			if (p > 1) { ck = substr(rest, 1, p - 1); claimk[++ncl] = ck; claimt[ncl] = substr(rest, p + 2); hasclaim[ck] = 1 }
		}
	}
	if (r < 0) { print PROG ": cannot read the findings file" > "/dev/stderr"; exit 3 }
	if (nc != 1) { print PROG ": the findings file holds " nc " \"## Comments\" lines outside fences, not one" > "/dev/stderr"; exit 4 }
	if (infence) fault("line " fopen)
	for (i = 1; i <= nr; i++) {
		k = rkey[i]
		cnt[k]++
		if (rcause[i] == "unverified") unv[k] = 1
		if (!(k in listed)) fault("unlisted " k)
		else if (rkind[i] != listed[k]) fault("kind " k " " rkind[i] " " listed[k])
		if (!(rout[i] in outs)) fault("outcome " k " " rout[i])
		if (!(rcause[i] in causes)) fault("cause " k " " rcause[i])
		if ((rout[i] == "rewrite" && !rtext[i]) || (rout[i] != "rewrite" && rfence[i])) fault("text " k)
		if (rcause[i] == "unverified" && !hasclaim[k]) fault("claim " k)
		oc[rout[i]]++; cc[rcause[i]]++
	}
	for (i = 1; i <= nl; i++) {
		k = order[i]
		if (!cnt[k]) fault("missing " k)
		else if (cnt[k] > 1) fault("duplicate " k " " cnt[k])
	}
	for (i = 1; i <= ncl; i++) if (!unv[claimk[i]] && !said[claimk[i]]++) fault("claim " claimk[i])
	if (nf) { for (i = 1; i <= nf; i++) print faults[i]; exit 1 }
	printf "outcomes:"
	for (i = 1; i in outn; i++) printf "%s %s %d", (i > 1 ? "," : ""), outn[i], oc[outn[i]]
	printf "\ncauses:"
	for (i = 1; i in causen; i++) printf "%s %s %d", (i > 1 ? "," : ""), causen[i], cc[causen[i]]
	printf "\n"
	for (i = 1; i <= ncl; i++) print "unverified: " claimk[i] " " claimt[i]
}
'
