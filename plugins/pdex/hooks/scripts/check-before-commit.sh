#!/bin/sh
# PreToolUse (Bash) — the commit gate.
#
# Mode comes from `commitGate` in the workflow config:
#
#   off (default) — no gate. `lead` and `debug` both run
#       `commands.check` as their definition of done, so re-running it at commit
#       time re-verifies a tree that was just verified — minutes of wall clock,
#       every commit, to repeat a result the workflow already has. When a commit
#       does need verifying, the user asks for it and the `commit` skill runs it.
#   block — run `commands.check` and refuse the commit if it fails. For projects
#       where commits are often made outside the workflow skills, or where a
#       broken commit is genuinely costly.
#
# An unrecognized value asks for confirmation rather than quietly picking a mode
# — except when there is no `commands.check` at all, since then no mode does
# anything and prompting about a field with no effect would be pure noise.
#
# A project that has left `commands.check` null gets no gate in any mode.

case $0 in
	*/*) here=${0%/*} ;;
	*) here=. ;;
esac
. "$here/lib-hook-config.sh"

# The one read of stdin; a payload without the word commit is no commit, before any lookup starts.
payload=$(cat)
case $payload in *commit*) ;; *) exit 0 ;; esac
hook_config || exit 0

cmd=$(printf '%s' "$payload" | jq -r '.tool_input.command // empty')
[ -z "$cmd" ] && exit 0

# Neither pass below can introduce the word, so its absence here settles it — and this is the
# common case on every Bash call, where the two awk passes would otherwise run to prove a negative.
case "$cmd" in *commit*) ;; *) exit 0 ;; esac

# --- Is this actually a `git commit` invocation? ------------------------------
#
# Not a substring test. `rg "git commit" docs/`, `git log --grep="git commit"`
# and a commit message that merely mentions the phrase are all NOT commits, and
# treating them as such used to run the full check command and then block a
# read-only search.
#
# Quoted text is data, never syntax (the same lesson block-truncated-verify.sh
# learned): replace every quoted region with a single placeholder token first,
# then, for each command segment, require that
#   1. the command word is `git` (after leading env assignments and
#      compound-command keywords like `then` / `{` / `(` are stepped over), and
#   2. `commit` sits in SUBCOMMAND position — the first non-option token after
#      `git`, skipping global options and the values of the six that take one.
#
# Position is what makes it correct. Accepting a bare `commit` token anywhere in
# the segment matched `git help commit`, `git log --grep commit`, and
# `git branch --contains commit` — read-only commands that under `block` would
# spend the full check duration and could then be refused.
#
# `--help`/`-h` anywhere in the segment means documentation, not a commit, which
# is what makes `git commit --help` safe.
#
# The placeholder — rather than blanking a quoted region out — is load-bearing
# for step 2. Erasing `"$(pwd)"` in `git -C "$(pwd)" commit -m x` leaves a run of
# spaces that collapses to one separator, so `-C` swallows `commit` as its value
# and the subcommand scan lands on `-m`: a real commit, silently ungated. It must
# be a token that can never be mistaken for an option, an assignment, or a
# subcommand. The subcommand scan therefore also skips the placeholder outright:
# `-c core.hooksPath="/dev/null"` is ONE argument to git but TWO tokens here
# (`-c` consumes only `core.hooksPath=`), so without the skip the placeholder
# lands in subcommand position and the commit goes ungated — which is precisely
# the bypass this gate exists to catch. A quoted region can never itself be the
# subcommand, so skipping it costs nothing.
#
# Still not detected, and deliberately so: a commit inside a command
# substitution (`echo $(git commit)`), and one behind a wrapper
# (`sudo git commit`, `time git commit`). Neither is real usage here, and the
# cost of missing one is a skipped check, not a skipped commit.
#
# Heredoc BODIES go first, for the same reason quoted text does: in
# `cat > release.md <<EOF` … `EOF`, a body line reading `git commit -m x` is
# documentation being written to a file, not a commit. Without this, writing a
# doc or script that shows a `git commit` example ran the whole check command
# under `block` and could then refuse the write. The scan is quote-aware and
# steps over `<<<`, so a stray `<<WORD` in prose can't set a delimiter that
# never arrives and swallow the real commit on a later line. An opener inside a
# quoted region keeps its body — the `git commit -m "$(cat <<'EOF' … )"` form the
# `commit` skill prescribes still resolves via the placeholder pass below, off
# `git commit` on the opener line.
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

unquoted=$(printf '%s' "$cmd" | heredoc_strip | awk '
	BEGIN { inq = 0; sq = sprintf("%c", 39); dq = sprintf("%c", 34); bs = sprintf("%c", 92) }
	{
		out = ""
		n = length($0)
		for (i = 1; i <= n; i++) {
			c = substr($0, i, 1)
			if (inq == 0) {
				# One placeholder token per quoted region, so token POSITIONS
				# survive stripping — see the header comment.
				if (c == sq) { inq = 1; out = out " __CW_Q__ " }
				else if (c == dq) { inq = 2; out = out " __CW_Q__ " }
				else out = out c
			} else if (inq == 1) {
				# single quotes: only the closing quote ends the region
				if (c == sq) { inq = 0; out = out " " }
			} else {
				# double quotes: a backslash escapes the next char, so \" does not close
				if (c == bs) { i++ }
				else if (c == dq) { inq = 0; out = out " " }
			}
		}
		print out
	}
')

is_commit=$(printf '%s' "$unquoted" | awk '
	BEGIN { found = 0 }
	{
		n = split($0, segs, /&&|\|\||[;|&]/)
		for (i = 1; i <= n; i++) {
			m = split(segs[i], t, /[ \t]+/)

			# The command word, stepping over what may legally precede it.
			k = 0
			cmdword = ""
			for (j = 1; j <= m; j++) {
				tok = t[j]
				sub(/^\(+/, "", tok)                              # (git commit …)
				if (tok == "") continue
				if (tok ~ /^[A-Za-z_][A-Za-z0-9_]*=/) continue     # VAR=x prefix
				if (tok == "{" || tok == "!" || tok == "then" || tok == "do" || tok == "else" || tok == "elif") continue
				cmdword = tok
				k = j
				break
			}
			if (k == 0) continue
			base = cmdword
			sub(/^.*\//, "", base)
			if (base != "git") continue

			# Documentation, not an invocation.
			ishelp = 0
			for (j = k; j <= m; j++) if (t[j] == "--help" || t[j] == "-h") ishelp = 1
			if (ishelp) continue

			# First non-option token after `git` is the subcommand. The six
			# global options below consume the token that follows them; the
			# `--opt=value` spelling carries its own, so it needs no skip.
			scmd = ""
			j = k + 1
			while (j <= m) {
				tok = t[j]
				if (tok == "") { j++; continue }
				if (tok == "__CW_Q__") { j++; continue }   # was a quoted region; never the subcommand
				if (substr(tok, 1, 1) == "-") {
					if (tok == "-C" || tok == "-c" || tok == "--git-dir" || tok == "--work-tree" || tok == "--namespace" || tok == "--exec-path") j++
					j++
					continue
				}
				sub(/\)+$/, "", tok)   # `(git commit)` glues the paren to the last token
				scmd = tok
				break
			}
			if (scmd == "commit") found = 1
		}
	}
	END { print found + 0 }
')
[ "$is_commit" = "1" ] || exit 0

# --- Config -------------------------------------------------------------------

check_cmd=$(jq -r '.commands.check // empty' "$HOOK_CONFIG" 2>/dev/null)
[ -z "$check_cmd" ] && exit 0
mode=$(jq -r '.commitGate // "off"' "$HOOK_CONFIG" 2>/dev/null)
[ -z "$mode" ] && mode="off"

case "$mode" in
	off)
		exit 0
		;;

	block)
		set -f
		full_cmd="${HOOK_RUNNER:+$HOOK_RUNNER }$check_cmd"
		if ! hook_runner_ready sh; then
			set -- $HOOK_RUNNER sh
			# One word left means no runner: the missing word is sh itself.
			if [ "$#" -gt 1 ]; then
				printf "BLOCKED: '%s' could not run — the config's \`runner\` starts with '%s', which is no program on PATH. \`runner\` is a program and its arguments (for example \`mise exec --\`), no shell syntax; a variable goes through \`env\` — fix before committing.\n" \
					"$full_cmd" "$1" >&2
			else
				printf "BLOCKED: '%s' could not run — '%s' is not installed — fix before committing.\n" \
					"$full_cmd" "$1" >&2
			fi
			exit 2
		fi
		# The check is the project root's, so it runs there, not in the session's current folder.
		if ! (cd -- "$CLAUDE_PROJECT_DIR") 2>/dev/null; then
			printf "BLOCKED: '%s' could not run — the project folder '%s' cannot be entered — fix before committing.\n" \
				"$full_cmd" "$CLAUDE_PROJECT_DIR" >&2
			exit 2
		fi
		# Both streams: only stderr reaches the model on exit 2, and linters write diagnostics to stdout.
		# The runner prefixes sh, so no runner word is read as shell syntax (invariant 6).
		out=$(cd -- "$CLAUDE_PROJECT_DIR" && $HOOK_RUNNER sh -c "$check_cmd" 2>&1)
		rc=$?
		[ "$rc" -eq 0 ] && exit 0
		if [ -n "$out" ]; then
			printf '%s\n' "$out" | tail -n 40 >&2
			printf "BLOCKED: '%s' failed (exit %s) — fix before committing. Above is the tail of its output.\n" \
				"$full_cmd" "$rc" >&2
		else
			# Don't point at a tail that isn't there.
			printf "BLOCKED: '%s' failed (exit %s) with no output — fix before committing.\n" \
				"$full_cmd" "$rc" >&2
		fi
		exit 2
		;;

	*)
		# A typo must not silently select a mode. Ask, naming the bad value.
		jq -cn --arg r "commitGate is set to '$mode', which is not one of off|block — fix $HOOK_CONFIG. Commit anyway?" '{
			hookSpecificOutput: {
				hookEventName: "PreToolUse",
				permissionDecision: "ask",
				permissionDecisionReason: $r
			}
		}'
		exit 0
		;;
esac
