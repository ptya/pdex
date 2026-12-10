#!/bin/sh
# PreToolUse (Bash), in a project with a config — block commands whose real
# result would be hidden: a verification command's from the PostToolUse
# verify-summarize-gate (cases 1-3), or a quiet check's from the model, by the
# harness itself (case 4).
#
# Four distinct ways this can happen, all closed here:
#   1. Piped through tail/head/sed -n/awk/grep — replaces the real exit code
#      with the filter's (this harness doesn't set pipefail). Only a pipe on the
#      verification command's own segment counts: in `pnpm check && grep x log |
#      tail` the filter is grep's. A segment that closes a group is read with the
#      whole command's keywords, as a redirect on one is.
#   2. Redirected to a file instead of left on stdout — the gate can only
#      summarize what the harness captures; a file needs a SEPARATE read
#      that won't go through this gate at all. Only the verification command's
#      own redirect counts: in `printf x > f && tsc -p f` the `>` is printf's.
#      A redirect after a closing `)`, `}`, done, fi or esac covers its group.
#   3. Followed by another command via ';', '||' or a new line (e.g. '; true',
#      '|| true', '; cat out.txt') — only the LAST command's exit code is reported to
#      the harness, discarding the verification command's real one. '&&' is
#      NOT treated as risky here — it only ever runs its right side after the
#      left side succeeds, so it never masks a genuine failure.
#   4. Ending in a command that prints nothing and reports only through an exit
#      status the harness reinterprets (`grep -q`, `test -f`) — for ANY command,
#      keyword or not, since a Verification line is usually one of these.
#
# THREE VIEWS of the command are built, because those questions need different ones:
#
#   no_heredoc — heredoc BODIES removed. In `cat > f <<'EOF' … EOF`, the body is
#       data being written to a file: its `>` is no redirect and its `pnpm check`
#       no command.
#   safe_cmd   — no_heredoc with the five metacharacters blanked out inside
#       quoted regions. Quoted text is data, never syntax (a commit message must
#       not be misread as a pipe). Used for the risky-SHAPE checks, where token
#       structure has to survive.
#   kw_cmd     — no_heredoc reduced to the words that name a tool being run. Used
#       for one question only: is a verification command being run here at all?
#
# BOTH also drop what follows an unquoted `#` at a word start: a shell COMMENT is
# prose, so its keyword names no run and its `> out.txt` is no redirect.
#
# kw_cmd drops, because the keyword list matches substrings and none of these runs a tool:
#   - quoted regions, redirect targets and command-position assignments;
#   - path-like tokens: `sh tests/record-check-pass.test.sh`;
#   - options: `git log --format=%B`, `git log --grep=check`, `git diff --stat`;
#   - a LOOKUP's arguments: the shell's lookup builtin, `which tsc`, `type tsc`, `whereis tsc`,
#     in command position, up to the lookup's own `;`, `|` or `&`, or the `)` or
#     backtick closing it;
#   - the arguments of a program that runs no scripts: `grep -rn check .`,
#     `git checkout test` and `rm -rf build` name no tool, `pnpm check` does;
#   - every word of a command run with `--write` or `--fix`, which writes
#     files and verifies nothing: `prettier --write .`, `eslint --fix src`. A
#     command ends at an unquoted `;`, `|`, `&`, `(`, `)`, backtick or newline.
#
# The trade-off is anything NAMED BY PATH OR BY OPTION, run by a program off the
# runner list, or carrying a write option: a script whose filename contains a
# keyword, a tool invoked through its path (`./node_modules/.bin/vitest run | tail`),
# a runner named only in a flag (`node --test | tail`), and `dotnet test | tail`. What still gets caught is a tool named as a bare word —
# `vitest run`, `tsc --noEmit`, `eslint .` — or as a runner's argument: `pnpm check`,
# `mise exec -- pnpm check`, `pnpm --filter x vitest run`. Reach for
# `set -o pipefail` to run one of the other forms and keep its exit code.

KEYWORDS='\b(vitest|pytest|test|playwright|eslint|lint|tsc|typecheck|svelte-check|prettier|format|build|check)\b'

case $0 in
	*/*) here=${0%/*} ;;
	*) here=. ;;
esac
. "$here/lib-hook-config.sh"
hook_config || exit 0

cmd=$(jq -r '.tool_input.command // empty')
[ -z "$cmd" ] && exit 0

# Safe to run before the views because every view is built by deleting or blanking text, never by
# adding any: kw_cmd's bytes are a subset of these, so a keyword absent here is absent there too.
# QUIET_PROGRAMS is the same kind of prefilter for case 4 below.
QUIET_PROGRAMS='grep|rg|test|git|\['
printf '%s' "$cmd" | grep -qiE "$KEYWORDS|$QUIET_PROGRAMS" || exit 0

# ─── view 1: drop heredoc bodies ────────────────────────────────────────────
# Everything from the `<<DELIM` token to the line equal to DELIM is data. The
# rest of the opener line is kept, so `cat <<EOF > out.txt` keeps its redirect.
#
# The scan is QUOTE-AWARE, because a `<<WORD` that is itself inside a quoted
# string is prose, not an opener — and mistaking one for an opener is worse here
# than anywhere else in this hook: it sets a delimiter that never arrives, so
# every LATER line gets dropped as body, and a genuinely masked
# `pnpm check | tail` two lines down sails through. (`echo "the <<EOF form"` on
# line 1 did exactly that.) Same reason `<<<` is stepped over explicitly: it's a
# herestring, and reading it as `<<` + `<x` set a delimiter of `x`.
#
# Being quote-aware also means an opener inside a quoted region — the
# `git commit -m "$(cat <<'EOF' … )"` form — keeps its body, which is correct:
# views 2 and 3 already treat that body as the quoted data it is.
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

no_heredoc=$(printf '%s' "$cmd" | heredoc_strip)

# ─── view 2: safe_cmd — neutralize metacharacters inside quoted regions ─────
# Mirror the shell: walk the command and blank out the five metacharacters
# wherever they fall inside a single- or double-quoted region. Metacharacters
# OUTSIDE quotes — the ones that actually mask a failure — are untouched, so a
# genuine `vitest run | tail`, `tsc --noEmit > out.txt`, or `pnpm check || true`
# still blocks exactly as before.
safe_cmd=$(printf '%s' "$no_heredoc" | awk '
	BEGIN { inq = 0; sq = sprintf("%c", 39); dq = sprintf("%c", 34); bs = sprintf("%c", 92); out = "" }
	NR > 1 { out = out "\n" }   # awk strips the record separator; put it back
	{
		n = length($0)
		for (i = 1; i <= n; i++) {
			c = substr($0, i, 1)
			if (inq == 0) {
				# An unquoted # at a word start comments out the rest of the LINE, so nothing
				# after it is syntax — a note mentioning `> out.txt` is not a redirect. `inq`
				# survives the break correctly: a comment can only begin outside quotes.
				if (c == "#" && (i == 1 || substr($0, i - 1, 1) == " " || substr($0, i - 1, 1) == "\t")) break
				# A backslash outside quotes escapes the next character: `\"` opens no quoted region.
				if (c == bs) { out = out c substr($0, i + 1, 1); i++; continue }
				if (c == sq) inq = 1
				else if (c == dq) inq = 2
				out = out c
			} else if (inq == 1) {
				# single quotes: no escaping; only the closing quote ends it
				if (c == sq) { inq = 0; out = out c }
				else if (c == "|" || c == "<" || c == ">" || c == ";" || c == "&") out = out " "
				else out = out c
			} else {
				# double quotes: a backslash escapes the next char (so \" does not close)
				if (c == bs) { out = out c; i++; if (i <= n) out = out substr($0, i, 1) }
				else if (c == dq) { inq = 0; out = out c }
				else if (c == "|" || c == "<" || c == ">" || c == ";" || c == "&") out = out " "
				else out = out c
			}
		}
	}
	END { printf "%s", out }
')

# ─── view 3: kw_cmd — what is actually being RUN ─────────────────────────────
# The first pass drops quoted regions, and a redirect with its target (`git diff > build` writes a
# file named build), and stands an unquoted ; | & ( ) or backtick apart, because the shell ends a
# word there: `pnpm test>out.txt` runs test, and `cat a.test.sh;` names a file. The second pass
# keeps the words that name a tool (see header). verify-parity.test.sh holds this view to
# lib-verify-summarize.mjs's classify.
kw_view() {
	awk '
		BEGIN { inq = 0; sq = sprintf("%c", 39); dq = sprintf("%c", 34); bs = sprintf("%c", 92); bt = sprintf("%c", 96) }
		{
			out = ""
			n = length($0)
			for (i = 1; i <= n; i++) {
				c = substr($0, i, 1)
				if (inq == 0) {
					if (c == bs) { out = out c substr($0, i + 1, 1); i++ }
					else if (c == "#" && (i == 1 || substr($0, i - 1, 1) ~ /[ \t;|&()<>`]/)) { out = out " " substr($0, i); break }
					else if (c == sq) { inq = 1; out = out " " }
					else if (c == dq) { inq = 2; out = out " " }
					else if (c == "<" || c == ">" || (c == "&" && substr($0, i + 1, 1) == ">")) {
						# The operator (a herestring included), then blanks, then the target word.
						while (i <= n && substr($0, i, 1) ~ /[<>&]/) i++
						if (substr($0, i, 1) == "|") i++
						while (i <= n && substr($0, i, 1) ~ /[ \t]/) i++
						while (i <= n && substr($0, i, 1) !~ /[ \t;|&()<>`]/) {
							c = substr($0, i, 1)
							if (c == sq || c == dq) { i++; while (i <= n && substr($0, i, 1) != c) { if (c == dq && substr($0, i, 1) == bs) i++; i++ } }
							else if (c == bs) i++
							i++
						}
						i--
						out = out " "
					}
					else if (c ~ /[;|&()]/ || c == bt) out = out " " c " "
					else out = out c
				} else if (inq == 1) {
					if (c == sq) { inq = 0; out = out " " }
				} else {
					if (c == bs) { i++ }
					else if (c == dq) { inq = 0; out = out " " }
				}
			}
			print out
		}
	' | awk '
		function view(line,    n, t, i, j, k, w, wr, tok, out, cmdpos, lookup, bq, runner, assign, prefix, isprog) {
			n = split(line, t, /[ \t]+/)
			for (i = 1; i <= n; i = j + 1) {
				w = 0
				for (j = i; j <= n && t[j] !~ /^[;|&()`]+$/ && substr(t[j], 1, 1) != "#"; j++)
					if (t[j] ~ /^(--write|--fix)$/) w = 1
				for (k = i; k < j; k++) wr[k] = w
			}
			out = ""; cmdpos = 1; lookup = 0; bq = 0; runner = 0
			for (i = 1; i <= n; i++) {
				tok = t[i]
				if (tok == "") continue
				if (substr(tok, 1, 1) == "#") break                                 # a comment: the rest of the line is prose
				# A lookup names tools without running them; its arguments end at its own command.
				if (lookup) {
					if (!match(tok, /[;|&)`]/)) continue
					lookup = 0
					tok = substr(tok, RSTART)
				}
				w = tok
				if (w ~ /^[;|&]/) { cmdpos = 1; sub(/^[;|&]+/, "", w) }
				if (w ~ /^(\$?\(|`)/) cmdpos = 1
				sub(/^(\$?\(|[{!`])+/, "", w)
				if (cmdpos && (w == "which" || w == "type" || w == "whereis" || (w == "command" && t[i + 1] ~ /^-[A-Za-z]*[vV]/))) {
					lookup = 1; cmdpos = 0; continue
				}
				if (tok == "`") bq = !bq                                            # an opening backtick starts a command
				assign = (cmdpos && w ~ /^[A-Za-z_][A-Za-z0-9_]*=/)
				prefix = (w ~ /^(then|do|else|elif|if|while|until|time|sudo)$/)
				isprog = (cmdpos && w != "" && !assign && !prefix)
				cmdpos = (tok ~ /[;|&({]$/ || tok ~ /^[({!]+$/ || (tok == "`" && bq) || prefix || assign)
				if (assign) continue                                                # an assignment: its value is data
				# Only a program that runs scripts names a tool in its arguments: `grep -rn check .` runs grep.
				# lib-verify-summarize.mjs RUNNER carries the same list.
				if (isprog) runner = (w ~ /^(pnpm|npm|yarn|bun|bunx|npx|pnpx|deno|vite|make|just|task|turbo|nx|cargo|go|mise|env|nohup|nice|timeout|xargs|command|python|python3|uv|poetry|pipenv)$/)
				else if (!runner && w != "") continue
				if (index(tok, "/") > 0) continue                                   # a path, not a tool name
				if (tok ~ /\.(sh|mjs|cjs|js|ts|tsx|json|md|txt|log|ya?ml)$/) continue # a filename, not a tool name
				if (substr(tok, 1, 1) == "-") continue                              # an option, not a tool name
				if (wr[i]) continue                                                 # a write: names no verification run
				out = out " " tok
			}
			return out
		}
		# A continued line is one command with the next. The trailing backslash of a comment continues
		# nothing: the shell drops the comment, backslash included.
		/(^|[ \t])#/ { print view(held $0); held = ""; next }
		sub(/\\$/, "") { held = held $0 " "; next }
		{ print view(held $0); held = "" }
		END { if (held != "") print view(held) }
	'
}

kw_cmd=$(printf '%s' "$no_heredoc" | kw_view)

# segments [chain] — safe_cmd one command per line, split at `&&`, `||`, `;` and unquoted newlines. A pipe
# is not a split: a filter or a redirect anywhere in a pipeline covers the verification in it. Each
# line is prefixed `G ` when it closes a group (`)`, `}`, done/fi/esac outside quotes), whose
# pipe or redirect covers commands on earlier lines, else `S `. With `chain`, `&&` does not split.
segments() {
	awk -v chain="${1:-}" '
		BEGIN { inq = 0; sq = sprintf("%c", 39); dq = sprintf("%c", 34); bs = sprintf("%c", 92); seg = ""; uq = "" }
		function emit() {
			print ((uq ~ /[)}]/ || uq ~ /(^|[ \t])(done|fi|esac)([^A-Za-z0-9_]|$)/) ? "G " : "S ") seg
			seg = ""; uq = ""
		}
		{
			n = length($0); cont = 0
			for (i = 1; i <= n; i++) {
				c = substr($0, i, 1)
				if (inq == 1) { seg = seg c; uq = uq " "; if (c == sq) inq = 0; continue }
				if (inq == 2) {
					seg = seg c; uq = uq " "
					if (c == bs && i < n) { i++; seg = seg substr($0, i, 1) }
					else if (c == dq) inq = 0
					continue
				}
				if (c == bs) {
					if (i == n) { cont = 1; break }
					seg = seg c substr($0, i + 1, 1); uq = uq "  "; i++; continue
				}
				if (c == sq) inq = 1
				else if (c == dq) inq = 2
				two = substr($0, i, 2)
				if (two == "&&" && chain != "") { seg = seg two; uq = uq two; i++; continue }
				if (two == "&&" || two == "||") { emit(); i++; continue }
				if (c == ";") { emit(); continue }
				seg = seg c; uq = uq c
			}
			if (cont || inq) { seg = seg " "; uq = uq " " } else emit()
		}
		END { if (seg != "") emit() }
	'
}

# piped / redirected <segment> — the segment filters its output through tail/head/sed -n/awk/grep,
# or writes it to a file. A redirect to /dev/null discards, so only one left after removing those counts.
piped() {
	printf '%s\n' "$1" | grep -qE '\|[[:space:]]*(tail|head|sed -n|awk|grep)\b'
}
redirected() {
	printf '%s\n' "$1" | sed -E 's#(&|[0-9]*)>>?[[:space:]]*/dev/null([^A-Za-z0-9_./-]|$)#\2#g' |
		grep -qE '[0-9]?>{1,2}[[:space:]]*[^&[:space:]]'
}

# verification_segment <piped|redirected> — a segment that runs a verification command has that
# shape. Only the verification's own segment counts: in `cat > f <<EOF … EOF` then `tsc -p f`, the
# `>` is cat's.
verification_segment() {
	printf '%s\n' "$safe_cmd" | segments | {
		while IFS= read -r line; do
			seg=${line#??}
			"$1" "$seg" || continue
			case "$line" in
				G*) view=$kw_cmd ;;
				*) view=$(printf '%s\n' "$seg" | kw_view) ;;
			esac
			printf '%s\n' "$view" | grep -qiE "$KEYWORDS" && exit 0
		done
		exit 1
	}
}

# ─── case 4: the command's only report is an exit status the harness hides ───
# The harness reads a nonzero exit from grep, rg, test, [ and git diff as an answer ("no match",
# "false", "differs") and shows it as a silent success. A quiet one of these that ends the line
# therefore reports nothing either way, and a failing `grep -q` Verification reads as a pass.
# Measured: cmp -s is reported as the failure it is, and `… && echo pass` shows exit 1 on failure.
quiet=$(printf '%s\n' "$safe_cmd" | awk '{ gsub(/[0-9]*>&[0-9-]+/, ""); gsub(/&&|\|\||[;|&]/, "\n"); print }' |
	awk 'NF { last = $0 } END { print last }' | awk '
	{
		n = split($0, t, /[ \t]+/); i = 1
		while (i <= n && (t[i] == "" || t[i] ~ /^[({!]+$/ || t[i] ~ /^[A-Za-z_][A-Za-z0-9_]*=/)) i++
		if (i > n) exit
		p = t[i]; sub(/^[({!]+/, "", p); sub(/.*\//, "", p)
		if (p == "test" || p == "[" || p == "[[") { print p; exit }
		if (p ~ /^[ef]?grep$/ || p == "rg")
			for (j = i + 1; j <= n; j++)
				if (t[j] ~ /^-[A-Za-z]*q[A-Za-z]*$/ || t[j] == "--quiet" || t[j] == "--silent") { print p " " t[j]; exit }
		if (p == "git")
			for (j = i + 1; j <= n; j++) {
				if (t[j] == "diff") d = 1
				if (d && t[j] == "--quiet") { print "git diff --quiet"; exit }
			}
	}')
if [ -n "$quiet" ]; then
	echo "BLOCKED: \`$quiet\` ends the command and reports only through its exit status, which this harness shows as a silent success when it is nonzero — a failure would read as a pass. Append \` && echo pass\`: a failure then shows its exit code, a success prints pass." >&2
	exit 2
fi

# pipefail makes a pipe's exit code trustworthy again — the escape hatch we
# suggest below, so don't block it.
echo "$safe_cmd" | grep -qi 'pipefail' && exit 0

echo "$kw_cmd" | grep -qiE "$KEYWORDS" || exit 0

reason=""

if verification_segment piped; then
	reason="piped through tail/head/sed/awk/grep, which replaces the command's real exit code with the filter's"
elif verification_segment redirected; then
	reason="redirected to a file instead of left on stdout — the gate can only summarize what the harness captures, and a later separate read of that file won't go through it at all"
elif last_segment=$(printf '%s\n' "$safe_cmd" | segments chain |
	awk '{
		s = substr($0, 3); r = s; closers = ""
		for (;;) {
			sub(/^[ \t]+/, "", r)
			if (r ~ /^[)}]/) { closers = closers " " substr(r, 1, 1); r = substr(r, 2) }
			else if (match(r, /^(done|fi|esac)/) && substr(r, RLENGTH + 1, 1) !~ /[A-Za-z0-9_]/) { closers = closers " " substr(r, 1, RLENGTH); r = substr(r, RLENGTH + 1) }
			else if (closers != "" && match(r, /^([0-9]*>>?|[0-9]*<|&>>?)(&[0-9-]+|[ \t]*[^ \t|]+)/)) r = substr(r, RLENGTH + 1)
			else break
		}
		if (s !~ /[^ \t]/) next
		if (s ~ /^[ \t]*(else|elif)([ \t(]|$)/) branch = 1
		ends_if = (closers == " fi")
		if (!(closers != "" && (r == "" || r ~ /^(\||&&)/))) { last = s; ends_if = 0 }
	} END { if (branch && ends_if) exit 1; print last }'); then
	# The last `&&` chain owns the exit code; closers followed only by redirects, a pipe or `&&` run no command.
	# A command ending in the fi of an if with else or elif skips this: its last branch is unknown.
	if ! printf '%s\n' "$last_segment" | kw_view | grep -qiE "$KEYWORDS"; then
		reason="followed by another command after ';', '||' or a new line (e.g. '; true', '|| true') — only the LAST command's exit code is reported, discarding the verification command's real one"
	fi
fi

if [ -n "$reason" ]; then
	echo "BLOCKED: verification command $reason, which can mask a real failure from the verify-summarize hook. Run the bare command and let the hook summarize it directly." >&2
	exit 2
fi

exit 0
