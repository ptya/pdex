#!/bin/sh
# PreToolUse (Read|Grep|Bash), in a project with a config — refuse any attempt to
# read the CONTENTS of a .env / .envrc secret file, which may hold proprietary
# credentials that must not enter the model's context.
#
# Covers the three tools that can surface a file's contents to the model:
#   • Read — .tool_input.file_path
#   • Grep — .tool_input.path, when it points directly at the file (a targeted
#            read of it). Directory scans are out of scope: ripgrep honors
#            .gitignore, where .env files almost always live.
#   • Bash — any path-shaped token in .tool_input.command that names one of
#            these files. We don't enumerate commands (cat/less/head/tail/grep/
#            source/xxd/…) — we simply refuse when a protected filename appears
#            as an argument, whatever the command is. A path token starts after
#            whitespace, a quote, `/`, `=`, `<` or another shell separator; a
#            `.env` right after an identifier character, `$` or `)` is member
#            access (`process.env.X`, `$.env.set`, `f().env.x`) and is not one.
#
# Protected: `.env`, `.envrc`, and secret-bearing variants like `.env.local`,
# `.env.production`. NOT protected: the conventional non-secret templates
# (`.env.example`, `.env.sample`, `.env.template`, `.env.dist`, `.env.defaults`)
# — agents routinely and safely read those to learn a project's expected config.
#
# Scope note: matches only the dotfile forms (`.env*`, `.envrc`). Undotted names
# some projects use for secrets (e.g. `production.env`) are NOT caught — extend
# the token regex and is_protected() below if your project needs them.

case $0 in
	*/*) here=${0%/*} ;;
	*) here=. ;;
esac
. "$here/lib-hook-config.sh"
hook_config || exit 0

# is_protected <path> — exit 0 if <path>'s basename is a protected env file.
is_protected() {
	base=${1##*/} # strip any directory prefix
	case "$base" in
		.env | .envrc) return 0 ;;
		.env.*)
			case "${base#.env.}" in
				example | sample | template | templates | dist | defaults) return 1 ;;
				*) return 0 ;;
			esac
			;;
		*) return 1 ;;
	esac
}

block() {
	cat >&2 <<EOF
BLOCKED: reading $1 is not allowed — .env/.envrc files may hold proprietary
credentials that must not enter the model's context. If you need a value from it,
ask the user for it, or read a committed template like .env.example instead.
EOF
	exit 2
}

# Which field matters is a function of .tool_name, so jq branches and returns ONE tagged value —
# and one read of stdin. Adding a second `jq` here means buffering the pipe first (`input=$(cat)`),
# or it reads empty: stdin is drained by the first one.
#
# A single value rather than a line per field, because `.tool_input.command` may contain newlines
# and a line-oriented read would split a command into fragments that name nothing.
selected=$(jq -r '
	if   .tool_name == "Read" then "P" + (.tool_input.file_path // "")
	elif .tool_name == "Grep" then "P" + (.tool_input.path // "")
	elif .tool_name == "Bash" then "C" + (.tool_input.command // "")
	else "" end')

case "$selected" in
	P*)
		path=${selected#P}
		[ -n "$path" ] && is_protected "$path" && block "$path"
		;;
	C*)
		cmd=${selected#C}
		# No ".env" anywhere in the text means no token can carry it either, so the scan below
		# has nothing to find.
		case "$cmd" in *.env*) ;; *) exit 0 ;; esac
		# Pull every path-shaped token that contains ".env" and test each one. The
		# character class stops the token at shell separators/quotes/$, so a token
		# like `"$HOME/.env"` yields `$HOME/.env` — basename `.env`, still caught.
		# One leading `$` or `)` is kept so the member-access case (header) can be
		# told apart; an identifier before `.env` is already inside the token.
		tokens=$(printf '%s' "$cmd" | grep -oE '[$)]?[^[:space:]'\''"=;|&<>()$]*\.env[A-Za-z0-9._-]*' 2>/dev/null)
		for tok in $tokens; do
			case "$tok" in
				'$.env'* | ').env'*) continue ;;
			esac
			is_protected "$tok" && block "$tok"
		done
		;;
esac

exit 0
