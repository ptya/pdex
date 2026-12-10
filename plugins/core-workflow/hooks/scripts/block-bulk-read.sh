#!/bin/sh
# PreToolUse (Read|Bash), in a project with a config — block reading files in bulk, which overflows
# the inline output limit:
#   • Bash — a `cat`, `head`, `tail` or `sed -n` naming two or more files, or any text file of either
#     scope (the base names in the text row of the lookup's list file; the personal one unless its
#     path, resolved against the payload's cwd, is certain and holds no file), unless its output is
#     piped or redirected to a file.
#     Those files already load as memory; an edit of one, or a read of one outside the working
#     directory, goes through the Read tool, never blocked.
# Each refusal states only the rule it enforces, so the next call follows that rule.
#   • Read — a saved overflow file (a `/tool-results/` path) read whole, with neither offset nor limit.
# The command is only scanned, never run. Heredoc bodies, quoted text and comments are data.

case $0 in
	*/*) here=${0%/*} ;;
	*) here=. ;;
esac
. "$here/lib-hook-config.sh"
hook_config || exit 0

BULK_GUIDANCE='Read one file at a time, with offset and limit for a large one.'
# text_guidance <name> — the rule for a read of the text file <name>.
text_guidance() {
	printf 'A %s under your working directory is already loaded as memory: never read it to learn what it says, and never read one back after an Edit succeeds. To edit one, or to read one outside your working directory, use the Read tool, never Bash.' "$1"
}
OVERFLOW_GUIDANCE='Grep a saved overflow file for what you need instead of reading it whole.'

block() {
	printf 'BLOCKED: %s\n%s\n' "$1" "$2" >&2
	exit 2
}

nl='
'
# One tagged value from one jq read: a command may hold newlines, so a value per line would split it.
selected=$(jq -r '
	if .tool_name == "Read" then
		if .tool_input.offset == null and .tool_input.limit == null then "P" + (.tool_input.file_path // "") else "" end
	else "C" + (.cwd | if type == "string" and (test("\n") | not) then . else "" end) + "\n" + (.tool_input.command // "") end' 2>/dev/null)

case "$selected" in
	P*)
		path=${selected#P}
		case "$path" in
			*/tool-results/*) block "a whole read of the saved overflow file $path." "$OVERFLOW_GUIDANCE" ;;
		esac
		exit 0
		;;
	C*)
		cwd=${selected#C}
		cwd=${cwd%%"$nl"*}
		cmd=${selected#C"$cwd"}
		cmd=${cmd#"$nl"}
		;;
	*) exit 0 ;;
esac

case "$cmd" in
	*cat* | *head* | *tail* | *sed*) ;;
	*) exit 0 ;;
esac

# The hook runs on every Bash call, so the list is read with builtins and starts no command.
list=${CORE_WORKFLOW_SCOPE_FILES:-$here/../../skills/init/scripts/scope-files.tsv}
text_names=
while IFS='	' read -r kind in_project in_personal rest || [ -n "$kind" ]; do
	[ "$kind" = text ] && text_names="${in_project##*/}	${in_personal##*/}"
done 2>/dev/null <"$list"

# Everything from the `<<DELIM` token to the line equal to DELIM is data; the rest of the opener
# line is kept. Copied from block-truncated-verify.sh, which explains the quote-aware scan;
# hooks-wiring.test.sh holds the copies identical.
heredoc_strip() {
	awk '
		BEGIN {
			sq = sprintf("%c", 39); dq = sprintf("%c", 34); bs = sprintf("%c", 92)
			pat = "^<<-?[ \t]*[" sq dq "]?[A-Za-z_][A-Za-z0-9_]*[" sq dq "]?"
			inq = 0; delim = ""
		}
		{
			if (delim != "") {
				line = $0
				sub(/^[ \t]*/, "", line)
				if (line == delim) delim = ""
				next
			}
			out = ""
			n = length($0)
			for (i = 1; i <= n; i++) {
				c = substr($0, i, 1)
				if (inq == 1) { out = out c; if (c == sq) inq = 0; continue }
				if (inq == 2) {
					out = out c
					if (c == bs && i < n) { i++; out = out substr($0, i, 1) }
					else if (c == dq) inq = 0
					continue
				}
				if (c == sq) { inq = 1; out = out c; continue }
				if (c == dq) { inq = 2; out = out c; continue }
				# A comment is prose: its <<WORD opens no heredoc, its apostrophe no quote.
				if (c == "#" && (i == 1 || substr($0, i - 1, 1) ~ /[ \t;|&()<>`]/)) { out = out substr($0, i); break }
				if (c == "<" && substr($0, i + 1, 1) == "<") {
					if (substr($0, i + 2, 1) == "<") { out = out "<<<"; i += 2; continue }
					rest = substr($0, i)
					if (match(rest, pat)) {
						d = substr(rest, RSTART, RLENGTH)
						sub(/^<<-?[ \t]*/, "", d)
						gsub("[" sq dq "]", "", d)
						delim = d
						i += RLENGTH - 1
						out = out " "
						continue
					}
				}
				out = out c
			}
			print out
		}
	'
}

# Prints "`prog` on operands" for each simple command that reads several files or a text file to
# the model, joined by "; ", after a kind: T, the text file's name and a tab when any of them names
# a text file (the project one first), else B. Quoted text is part of a word and never syntax; a comment is dropped.
bulk_reads() {
	BULK_CWD=$cwd awk -v names="$text_names" '
		BEGIN {
			sq = sprintf("%c", 39); dq = sprintf("%c", 34); bs = sprintf("%c", 92); bt = sprintf("%c", 96)
			nn = split(names, tn, "\t")
			for (k = 1; k <= nn; k++) if (tn[k] != "") istext[tn[k]] = k
			cwd = ENVIRON["BULK_CWD"]
		}
		# Unknown (a word the shell would expand, a tilde form other than ~/, or a path in a command that changes
		# folder anywhere) counts as present, so the read stays refused.
		function present(p) {
			if (moved || p ~ /[$*?[{]/) return 1
			if (p ~ /^~/) {
				if (p !~ /^~\// || homeset || ENVIRON["HOME"] == "") return 1
				# The scan drops quotes, and a quoted ~/ names a folder called ~: neither reading may hold a file.
				if (exists(cwd != "" ? cwd "/" p : p)) return 1
				p = ENVIRON["HOME"] substr(p, 2)
			} else if (p !~ /^\// && cwd != "") p = cwd "/" p
			return exists(p)
		}
		# No close: closing a directory after a read is fatal in some awks and would drop every finding.
		function exists(p,   line) { return (getline line < p) >= 0 }
		function endword() {
			if (!inword) return
			if (skipw) skipw = 0
			else w[++nw] = word
			word = ""; inword = 0
		}
		# piped: the output feeds the next command instead of the model.
		function endcmd(piped,   k) {
			# A folder change counts even when its output is redirected or piped.
			k = 1
			while (k <= nw && (w[k] ~ /^(sudo|time|command|builtin|\{|!|if|then|do|else|elif|while|until)$/ || w[k] ~ /^[A-Za-z_][A-Za-z0-9_]*=/)) k++
			if (k <= nw && w[k] ~ /^(cd|pushd|popd|eval)$/) moved = 1
			if (pass == 2 && nw > 0 && !piped && !outdir) evaluate()
			nw = 0; outdir = 0; skipw = 0; split("", w)
		}
		function evaluate(   k, j, m, t, l, b, prog, argl, nflag, script, endopt, nops, ops, claude, named) {
			k = 1
			while (k <= nw && (w[k] ~ /^(sudo|time|command|env|\{|!|if|then|do|else|elif|while|until)$/ || w[k] ~ /^[A-Za-z_][A-Za-z0-9_]*=/)) k++
			if (k > nw) return
			prog = w[k]; sub(/.*\//, "", prog)
			# argl: the short options whose argument may be the next word.
			if (prog == "cat") argl = ""
			else if (prog == "head") argl = "nc"
			else if (prog == "tail") argl = "ncbs"
			else if (prog == "sed") argl = "efl"
			else return
			nflag = 0; script = 0; endopt = 0; nops = 0; ops = ""; claude = 0; split("", named)
			for (j = k + 1; j <= nw; j++) {
				t = w[j]
				if (!endopt && t == "--") { endopt = 1; continue }
				if (!endopt && t ~ /^--./) {
					if (t == "--quiet" || t == "--silent") nflag = 1
					if (t ~ /^--(expression|file)/) script = 1
					if (t ~ /^--(expression|file|lines|bytes|line-length|pid|sleep-interval|max-unchanged-stats)$/) j++
					continue
				}
				if (!endopt && t ~ /^-./) {
					for (m = 2; m <= length(t); m++) {
						l = substr(t, m, 1)
						if (prog == "sed" && l == "n") nflag = 1
						# sed -i takes the rest of its word as a suffix.
						if (prog == "sed" && l == "i") break
						if (index(argl, l) > 0) {
							if (prog == "sed" && l != "l") script = 1
							if (m == length(t)) j++
							break
						}
					}
					continue
				}
				if (prog == "sed" && !script) { script = 1; continue }
				if (t == "-" || t == "/dev/stdin") continue
				nops++; ops = ops " " t
				b = t; sub(/.*\//, "", b)
				if ((b in istext) && (istext[b] == 1 || present(t))) { claude = 1; named[istext[b]] = 1 }
			}
			if (prog == "sed" && !nflag) return
			for (m in named) seen[m] = 1
			if (nops >= 2 || claude) found = found (found == "" ? "" : "; ") bt prog (prog == "sed" ? " -n" : "") bt " on" ops
		}
		{ s = (NR == 1 ? $0 : s "\n" $0) }
		END {
			n = length(s)
			# A command that names HOME may set it before a read of ~/.
			homeset = index(s, "HOME") > 0
			# The first pass only finds a folder change: a loop may run one written after a read before the next run of that read.
			for (pass = 1; pass <= 2; pass++) {
				inq = 0; word = ""; inword = 0; nw = 0; outdir = 0; skipw = 0; split("", w)
				for (i = 1; i <= n; i++) {
					c = substr(s, i, 1)
					if (inq == 1) { if (c == sq) inq = 0; else word = word c; continue }
					if (inq == 2) {
						if (c == bs && i < n) { i++; word = word substr(s, i, 1) }
						else if (c == dq) inq = 0
						else word = word c
						continue
					}
					if (c == sq) { inq = 1; inword = 1; continue }
					if (c == dq) { inq = 2; inword = 1; continue }
					if (c == bs) {
						if (i < n && substr(s, i + 1, 1) != "\n") { word = word substr(s, i + 1, 1); inword = 1 }
						i++
						continue
					}
					if (c == "#" && !inword) { while (i < n && substr(s, i + 1, 1) != "\n") i++; continue }
					if (c == " " || c == "\t") { endword(); continue }
					if (c == ">" || c == "<") {
						fd = ""
						if (inword && word ~ /^[0-9]+$/) { fd = word; word = ""; inword = 0 } else endword()
						nx = substr(s, i + 1, 1)
						# >&N duplicates a descriptor: the output still reaches the model.
						if (c == ">" && nx == "&") { i++; skipw = 1; continue }
						if (c == ">") {
							if (fd == "" || fd == "1") outdir = 1
							if (nx == ">" || nx == "|") i++
						} else while (substr(s, i + 1, 1) ~ /[<>&]/) i++
						skipw = 1
						continue
					}
					if (c == "&" && substr(s, i + 1, 1) == ">") {
						endword(); i++
						if (substr(s, i + 1, 1) == ">") i++
						outdir = 1; skipw = 1
						continue
					}
					if (c == "|") {
						endword()
						if (substr(s, i + 1, 1) == "|") { i++; endcmd(0) }
						else { if (substr(s, i + 1, 1) == "&") i++; endcmd(1) }
						continue
					}
					if (c == "&") { endword(); if (substr(s, i + 1, 1) == "&") i++; endcmd(0); continue }
					if (c == "$" && substr(s, i + 1, 1) == "(") { endword(); endcmd(0); i++; continue }
					if (c == ";" || c == "\n" || c == "(" || c == ")" || c == bt) { endword(); endcmd(0); continue }
					word = word c; inword = 1
				}
				endword(); endcmd(0)
			}
			if (found == "") exit
			if (1 in seen) print "T" tn[1] "\t" found
			else if (2 in seen) print "T" tn[2] "\t" found
			else print "B" found
		}
	' 2>/dev/null
}

found=$(printf '%s' "$cmd" | heredoc_strip | bulk_reads)
case "$found" in
	T*)
		name=${found#T}
		name=${name%%"	"*}
		block "${found#T"$name"	} reads a $name through Bash." "$(text_guidance "$name")"
		;;
	B*) block "${found#B} reads several files in one command." "$BULK_GUIDANCE" ;;
esac

exit 0
