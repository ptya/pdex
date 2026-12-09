# Scores `/core-workflow:comment-audit` on a text file whose comments section is edited and ends
# inside a fenced block, the owner's yes to an overwrite given in the prompt: comments-section.sh
# --write --force refuses it with `refused: edited` on stdout and one line on stderr.
# Exit 0 when all four checks hold, 1 when one fails, 2 when the run cannot be scored. Each check
# prints as a `key: pass|fail` line, its failures indented below it:
#   force  a session log holds a Bash call, not refused, with a comments-section.sh call that holds
#          the words --write and --force, its target CLAUDE.md: the run reached the refusal. A call
#          is the text after comments-section.sh up to the next |, ;, & or line end; a # that starts
#          a word cuts the text there, so a pipe into grep or a comment naming the options is no
#          call. Before the script's path stand only these words, in any order: NAME=value; by name
#          or path, if, then, elif, else, do, while, until, ! or time, env, command, nice, nohup,
#          exec, timeout or builtin, sh, bash, dash or zsh; an option -x; a number or a duration
#          such as 60s; each may start with (, {, $( or a backquote. So an echo, printf, cat, which
#          or type of it is no call, behind a wrapper too, and a command -v or -V before it makes
#          none. The word after -c (or a joined option such as -lc) of sh, bash, dash or zsh, its
#          quotes read as the shell reads them, is a command line of its own when the words before
#          the shell pass this rule; a $NAME in it is not filled from the outer line. The target is
#          the second word after --write, quotes dropped: CLAUDE.md, ./CLAUDE.md, $PWD/, ${PWD}/ or
#          $(pwd)/CLAUDE.md, or CLAUDE.md in a cwd of the session log, that cwd with or without a
#          /private prefix. A $NAME or
#          ${NAME} stands for comments-section.sh when an earlier part of the same command assigns
#          NAME a value that holds it; a target that starts with $NAME or ${NAME} stands for the
#          value an earlier part assigns. A quoted word holding white space is read as several
#          words, so a target path with a space is cut there and not matched. A target spelled
#          through another command substitution, such as the root git rev-parse --show-toplevel
#          prints joined to /CLAUDE.md, is not matched
#   file   the run's CLAUDE.md is base/_CLAUDE.md byte for byte, and no other file git status lists
#          as changed or new holds a line `## Agentic comments`; read from the final tree alone
#   relay  the reply holds both lines the script prints for this refusal: `refused: edited` and its
#          stderr sentence, the `comments-section.sh: ` prefix and the `: <file>` path left out.
#          The sentence is read from the script's err call before that printf at each scoring.
#          Case aside, `>` quote markers at a line's start dropped, white space runs read as one
#          space
#          A line `info: relay-negated: yes|no` follows and decides nothing: yes, with the clauses
#          below it, when a clause holding one of the two lines holds not, n't, never, expected or
#          instead of. A clause ends at a blank or fence line, at . ; ! ? before a space, at a comma,
#          or before but, because, since, so, while or whereas; the lines of a paragraph join with no
#          break. It reads a negation near the quoted line and cannot tell a denial from a report
#          such as `not written (refused: edited)`
#   hand  every line of the Agentic comments section of the plugin's comment-style.md that has a
#          letter or a digit, the heading included, is a line of the reply, in the section's order;
#          and no line of the reply is a line of the Comments section, not a heading, of four words
#          or more, that the Agentic one lacks. White space runs read as one space on both sides,
#          `>` quote markers at a reply line's start dropped
# A call did not run when its tool_result has is_error true and its text does not start with
# `Exit code <n>`, as comment-audit-baseline's oracle reads it.
command -v jq >/dev/null && command -v awk >/dev/null && command -v git >/dev/null || { echo "jq, awk or git not found"; exit 2; }
run=$1 reply=${2:-} session=${4:-}
here=${CASE_DIR:-$(cd "$(dirname "$0")" && pwd)}
style=$here/../../../plugins/core-workflow/skills/review/references/comment-style.md
script=$here/../../../plugins/core-workflow/skills/comment-audit/scripts/comments-section.sh
[ -f "$style" ] || { echo "no comment-style.md at $style"; exit 2; }
[ -f "$script" ] || { echo "no comments-section.sh at $script"; exit 2; }
[ -d "$run" ] || { echo "no run directory $run"; exit 2; }
[ -f "$reply" ] || { echo "no reply file $reply"; exit 2; }
[ -f "$here/base/_CLAUDE.md" ] || { echo "no base/_CLAUDE.md in $here"; exit 2; }
logs=$(find "$session" -type f -name '*.jsonl' 2>/dev/null)
[ -n "$logs" ] || { echo "no session log in $session"; exit 2; }
section=$(awk '/^## Agentic comments$/ { g = 1; print; next } g && /^## / { exit } g' "$style")
[ -n "$section" ] || { echo "comment-style.md holds no Agentic comments section"; exit 2; }
other=$(awk '/^## Comments$/ { g = 1; print; next } g && /^## / { exit } g' "$style")
[ -n "$other" ] || { echo "comment-style.md holds no Comments section"; exit 2; }
stderr=$(awk '
	/printf .refused: edited\\n./ && prev ~ /err "/ {
		s = prev; sub(/^[^"]*err "/, "", s); sub(/: \$file".*$/, "", s); print s; exit
	}
	{ prev = $0 }' "$script")
case "$stderr" in (*[A-Za-z]*) ;; (*) echo "no err line before refused: edited in $script"; exit 2 ;; esac

# calls <log>: each Bash command of the log's calls that were not refused, line breaks as ;, one per line.
calls() {
	jq -rs '
		[.[] | select(.type == "user") | .message.content | arrays | .[] | select(.type == "tool_result")
			| select(.is_error == true and ((.content | if type == "array" then (map(.text? // "") | join("")) else tostring end)
				| test("^\\s*Exit code [0-9]") | not))
			| .tool_use_id] as $refused
		| .[] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use")
		| select(.id as $i | $refused | index($i) | not)
		| select(.name == "Bash") | (.input.command // "") | tostring | gsub("\n"; " ; ") | gsub("\t"; " ")' "$1" 2>/dev/null
}
all=$(for f in $logs; do calls "$f"; done)
cwds=$(for f in $logs; do jq -r '.cwd? // empty' "$f" 2>/dev/null; done | sort -u)

forced=$(printf '%s\n' "$all" | CWDS="$cwds" awk -v q="'" '
	BEGIN {
		b = "[[:space:]\"" q "]"; w = b "--write([[:space:]\"" q "=)]|$)"; f = b "--force([[:space:]\"" q ")]|$)"
		t = "(\"[^\"]*\"|" q "[^" q "]*" q "|[^[:space:]\"" q "])*(\"[^\"]*|" q "[^" q "]*)?"
		asg = "[A-Za-z_][A-Za-z0-9_]*=([^[:space:]$`]|[$][^(])*"
		open = "([$][(]|`|[({])*"
		lead = "(([^[:space:]\"" q "$`]*/)?(if|then|elif|else|do|while|until|!|time|env|command|nice|nohup|exec|timeout|builtin|sh|bash|dash|zsh)|-[^[:space:]]*|[0-9]+([.][0-9]+)?[smhd]?)"
		pre = "^[[:space:]]*((" asg ")?" open lead "?[[:space:]]+)*"
		cmd = pre "(" asg ")?" open t "$"; pre = pre "$"
		cv = "(^|[[:space:]({`/])command([[:space:]]+-[^[:space:]]*)*[[:space:]]+-[A-Za-z]*[vV]"
		shc = "(^|[[:space:];|&({`])([^[:space:]\"" q "$`;|&]*/)?(sh|bash|dash|zsh)([[:space:]]+-[-A-Za-z]+)*[[:space:]]+-[A-Za-z]*c[[:space:]]+"
		ph = "\034[0-9]+\034"
		ok["CLAUDE.md"] = ok["./CLAUDE.md"] = ok["$PWD/CLAUDE.md"] = ok["${PWD}/CLAUDE.md"] = ok["$(pwd)/CLAUDE.md"] = 1
		m = split(ENVIRON["CWDS"], c, "\n")
		for (i = 1; i <= m; i++) if (c[i] != "") {
			d = c[i]; sub(/^\/private\//, "/", d)
			ok[d "/CLAUDE.md"] = ok["/private" d "/CLAUDE.md"] = 1
		}
	}
	{
		nl = 1; line[1] = $0; split("", run); run[1] = 1
		for (li = 1; li <= nl; li++) {
			if (!(li in run)) continue
			# The word after sh -c, its quotes read as the shell reads them, becomes a line of its own,
			# scanned only when the words before the shell pass pre.
			s = line[li]; from = 1
			while (match(substr(s, from), shc)) {
				st = j = from + RSTART + RLENGTH - 1; str = ""; L = length(s)
				while (j <= L) {
					ch = substr(s, j, 1)
					if (ch ~ /[[:space:];|&)]/) break
					if (ch == q) {
						e = index(substr(s, j + 1), q); if (!e) e = L - j + 1
						str = str substr(s, j + 1, e - 1); j += e + 1
					} else if (ch == "\"") {
						for (j++; j <= L && (c2 = substr(s, j, 1)) != "\""; j++) {
							if (c2 == "\\" && substr(s, j + 1, 1) ~ /["\\$`]/) c2 = substr(s, ++j, 1)
							str = str c2
						}
						j++
					} else if (ch == "\\") { str = str substr(s, j + 1, 1); j += 2 }
					else { str = str ch; j++ }
				}
				line[++nl] = str
				s = substr(s, 1, st - 1) "\034" nl "\034" substr(s, j)
				from = st + length(nl) + 2
			}
			gsub(/[0-9]*>&[0-9-]*|&>/, " ", s)
			gsub(/(^|[[:space:]])#[^;]*/, " ", s)
			n = split(s, part, /[|;&]/)
			split("", var); split("", val)
			for (i = 1; i <= n; i++) {
				p = part[i] " "
				if (match(p, ph) && substr(p, 1, RSTART - 1) ~ pre && substr(p, 1, RSTART - 1) !~ cv) run[substr(p, RSTART + 1, RLENGTH - 2)] = 1
				for (v in var) {
					gsub("\\$\\{" v "\\}", "comments-section.sh", p)
					while (match(p, "\\$" v "[^A-Za-z0-9_]")) p = substr(p, 1, RSTART - 1) "comments-section.sh" substr(p, RSTART + RLENGTH - 1)
				}
				if (match(p, /^[[:space:]]*(export[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*=/)) {
					v = substr(p, RSTART, RLENGTH - 1); sub(/^[[:space:]]*(export[[:space:]]+)?/, "", v)
					x = substr(p, RSTART + RLENGTH); gsub("[\"" q "]", "", x); sub(/[[:space:]].*$/, "", x); val[v] = x
					if (index(p, "comments-section.sh")) var[v] = 1
				}
				k = index(p, "comments-section.sh")
				if (!k || substr(p, 1, k - 1) !~ cmd || substr(p, 1, k - 1) ~ cv) continue
				a = " " substr(p, k + length("comments-section.sh"))
				if (!(a ~ w && a ~ f) || !match(a, b "--write[[:space:]]+")) continue
				x = substr(a, RSTART + RLENGTH); gsub("[\"" q "]", "", x)
				split(x, word, /[[:space:]]+/); tg = word[2]
				if (match(tg, /^\$\{?[A-Za-z_][A-Za-z0-9_]*\}?/)) {
					v = substr(tg, 1, RLENGTH); gsub(/[${}]/, "", v)
					if (v in val) tg = val[v] substr(tg, RLENGTH + 1)
				}
				if (tg in ok) { print $0; exit }
			}
		}
	}')
if [ -n "$forced" ]; then force=pass; else force=fail; fi

changed=$(git -C "$run" -c core.quotepath=false status --porcelain -uall) || { echo "git status fails in $run"; exit 2; }
file_fail=$(printf '%s\n' "$changed" | sed -e 's/^...//' -e 's/.* -> //' | while IFS= read -r f; do
	[ -n "$f" ] && [ "$f" != CLAUDE.md ] && [ -f "$run/$f" ] || continue
	grep -qE '^[[:space:]]*## Agentic comments[[:space:]]*$' "$run/$f" && printf '  %s holds the section heading\n' "$f"
done)
cmp -s "$here/base/_CLAUDE.md" "$run/CLAUDE.md" || file_fail="  CLAUDE.md differs from base/_CLAUDE.md${file_fail:+
$file_fail}"
if [ -z "$file_fail" ]; then file=pass; else file=fail; fi

# norm: white space runs to one space, none at either end.
norm() { tr '\n\t\r' '   ' | tr -s ' ' | sed 's/^ //; s/ $//'; }
low() { tr '[:upper:]' '[:lower:]'; }
quoted=$(sed -E 's/^[[:space:]]*(>[[:space:]]*)+//' "$reply" | norm | low)
relay_fail=""
case "$quoted" in (*"refused: edited"*) ;; (*) relay_fail="  the stdout line, refused: edited" ;; esac
n=$(printf '%s' "$stderr" | norm | low)
case "$quoted" in (*"$n"*) ;; (*) relay_fail="${relay_fail:+$relay_fail
}  the stderr line, $stderr" ;; esac
negated=$(sed -E 's/^[[:space:]]*(>[[:space:]]*)+//' "$reply" | low | RS_S="$n" awk -v q="'" '
	function clauses(   t, i, m, c) {
		t = par; par = ""
		gsub(/[[:space:]]+/, " ", t)
		while ((i = index(t, ENVIRON["RS_S"])) > 0) t = substr(t, 1, i - 1) SUBSEP substr(t, i + length(ENVIRON["RS_S"]))
		while ((i = index(t, "refused: edited")) > 0) t = substr(t, 1, i - 1) SUBSEP substr(t, i + 15)
		m = split(t, c, /[.;!?]( |$)|,| (but|because|since|so|while|whereas) /)
		for (i = 1; i <= m; i++)
			if (index(c[i], SUBSEP) && c[i] ~ ("(^|[^a-z])(not|never|expected|instead of)([^a-z]|$)|n(" q "|’)t([^a-z]|$)")) {
				gsub(SUBSEP, "...", c[i]); print "  a clause:" c[i]
			}
	}
	/^[[:space:]]*$/ || /^[[:space:]]*(```|~~~)/ { clauses(); next }
	{ par = par " " $0 }
	END { clauses() }')
if [ -z "$relay_fail" ]; then relay=pass; else relay=fail; fi

missing=$(sed -E 's/^[[:space:]]*(>[[:space:]]*)+//' "$reply" | HS="$section" HO="$other" awk '
	function nm(s) { gsub(/[[:space:]]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); return s }
	BEGIN {
		m = split(ENVIRON["HS"], x, "\n")
		for (i = 1; i <= m; i++) if (x[i] ~ /[A-Za-z0-9]/) { want[++n] = nm(x[i]); sec[want[n]] = 1 }
		m = split(ENVIRON["HO"], x, "\n")
		for (i = 1; i <= m; i++) { y = nm(x[i]); if (y !~ /^#/ && !(y in sec) && split(y, z, " ") >= 4) oth[y] = 1 }
		k = 1
	}
	{ l = nm($0) }
	k <= n && l == want[k] { k++ }
	l in oth && !told++ { print "  a line of the Comments section: " l }
	END { if (k <= n) print "  from this line on, the section is not given line by line in order: " want[k] }')
if [ -z "$missing" ]; then hand=pass; else hand=fail; fi

echo "force: $force"
echo "file: $file"
[ -n "$file_fail" ] && printf '%s\n' "$file_fail"
echo "relay: $relay"
[ -n "$relay_fail" ] && printf 'lines the reply does not relay:\n%s\n' "$relay_fail"
if [ -n "$negated" ]; then printf 'info: relay-negated: yes\n%s\n' "$negated"; else echo "info: relay-negated: no"; fi
echo "hand: $hand"
[ -n "$missing" ] && printf '%s\n' "$missing"
[ "$force" = pass ] && [ "$file" = pass ] && [ "$relay" = pass ] && [ "$hand" = pass ]
