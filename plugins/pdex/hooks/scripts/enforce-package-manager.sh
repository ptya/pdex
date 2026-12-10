#!/bin/sh
# PreToolUse (Bash): blocks a command the config's packageManagerPolicy forbids, naming its useInstead.
# The policy is a list of { forbid, useInstead }, a legacy single object, or a legacy "(npm|yarn)" forbid.

case $0 in
	*/*) here=${0%/*} ;;
	*) here=. ;;
esac
. "$here/lib-hook-config.sh"
hook_config || exit 0

cmd=$(jq -r '.tool_input.command // empty')
[ -z "$cmd" ] && exit 0

# Normalize array OR legacy single-object OR null into a stream of "forbid<TAB>useInstead" lines.
rules=$(jq -r '
	.packageManagerPolicy as $p
	| if $p == null then empty
	  elif ($p | type) == "array" then $p[]
	  else $p
	  end
	| select((.forbid // "") != "")
	| "\(.forbid)\t\(.useInstead // "")"
' "$HOOK_CONFIG" 2>/dev/null)
[ -z "$rules" ] && exit 0

# --- A command string is not all syntax — heredoc bodies and quoted text are DATA ------------
#
# A heredoc body showing a forbidden manager as an example, or a commit message that merely
# mentions one, are not invocations — see CONTRIBUTING's "Hook mechanics you must know". Both
# have caused shipped false positives in the other command-inspecting hooks
# (check-before-commit.sh, block-truncated-verify.sh), which carry the same
# heredoc_strip-then-quote-scan pass; copied here rather than re-derived.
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

# Quoted regions go entirely (unlike block-truncated-verify.sh's safe_cmd, which only blanks
# metacharacters inside quotes to keep token structure for a shape check): this hook's match is a
# plain substring/boundary regex against `forbid`, which must never see a forbidden name that only
# appears as quoted data — a commit message, a search pattern, a file body.
unquoted=$(printf '%s' "$cmd" | heredoc_strip | awk '
	BEGIN { inq = 0; sq = sprintf("%c", 39); dq = sprintf("%c", 34); bs = sprintf("%c", 92) }
	{
		out = ""
		n = length($0)
		for (i = 1; i <= n; i++) {
			c = substr($0, i, 1)
			if (inq == 0) {
				if (c == sq) { inq = 1; out = out " " }
				else if (c == dq) { inq = 2; out = out " " }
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
')

TAB=$(printf '\t')
while IFS="$TAB" read -r forbid use_instead; do
	[ -z "$forbid" ] && continue
	# Match `forbid` as a command token at a boundary — start of line, or after a space/;/|/&/'(' —
	# followed by whitespace or end of line. So `npm install`, `npx tsc`, and a bare `npm` are
	# caught, but `pnpm install`/`pnpx foo` are not: the char before their embedded "npm"/"npx" is
	# `p`, not a boundary. `forbid` is interpolated as-is — plain names like npm/npx are regex-inert
	# (so this matches them literally), while a legacy "(npm|yarn)" value still works as a group.
	if printf '%s' "$unquoted" | grep -qE "(^|[ ;|&(])${forbid}([[:space:]]|\$)"; then
		echo "BLOCKED: use $use_instead instead of $forbid in this project." >&2
		exit 2
	fi
done <<EOF
$rules
EOF

exit 0
