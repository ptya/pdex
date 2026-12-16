#!/bin/sh
# PostToolUse (Edit|Write): runs the config's commands.lintFile and formatFile on the edited file, each
# for its extension list. Silent on success. When the lint command fails, its output's tail goes to
# stderr with exit 2: the model reads a PostToolUse hook's stderr on exit 2, never its exit-0 stdout.

case $0 in
	*/*) here=${0%/*} ;;
	*) here=. ;;
esac
. "$here/lib-hook-config.sh"
hook_config || exit 0

file=$(jq -r '.tool_input.file_path // empty')
[ -z "$file" ] && exit 0
[ -f "$file" ] || exit 0

jq empty "$HOOK_CONFIG" 2>/dev/null || exit 0

# A field of the wrong shape reads as absent, so a malformed config prints no jq error on every edit.
cmds='(if type == "object" then .commands else null end) | if type == "object" then . else {} end'
exts='if type == "array" then map(select(type == "string")) | join(" ") else "" end'
lint_cmd=$(jq -r "$cmds | .lintFile // empty" "$HOOK_CONFIG")
format_cmd=$(jq -r "$cmds | .formatFile // empty" "$HOOK_CONFIG")
lint_exts=$(jq -r "$cmds | .lintExtensions | $exts" "$HOOK_CONFIG")
format_exts=$(jq -r "$cmds | .formatExtensions | $exts" "$HOOK_CONFIG")

ext=".${file##*.}"

matches_ext() {
	needle="$1"
	shift
	for e in "$@"; do
		[ "$e" = "$needle" ] && return 0
	done
	return 1
}

first_word() {
	set -f
	set -- $1
	printf '%s' "${1-}"
}

lint_failed=0
# -f stays on through each run, so a glob in a command reaches it as written.
if [ -n "$lint_cmd" ] && matches_ext "$ext" $lint_exts && hook_runner_ready "$(first_word "$lint_cmd")"; then
	set -f
	set -- $HOOK_RUNNER
	for word in $lint_cmd; do
		if [ "$word" = "{file}" ]; then
			set -- "$@" "$file"
		else
			set -- "$@" "$word"
		fi
	done
	out=$("$@" 2>&1) || lint_failed=1
fi

if [ -n "$format_cmd" ] && matches_ext "$ext" $format_exts && hook_runner_ready "$(first_word "$format_cmd")"; then
	set -f
	set -- $HOOK_RUNNER
	for word in $format_cmd; do
		if [ "$word" = "{file}" ]; then
			set -- "$@" "$file"
		else
			set -- "$@" "$word"
		fi
	done
	"$@" >/dev/null 2>&1
fi

# Reported after the format command, so a failing lint still leaves the file formatted.
if [ "$lint_failed" -eq 1 ]; then
	printf 'The lint command reported problems in %s after the edit:\n' "$file" >&2
	printf '%s\n' "$out" | tail -20 >&2
	exit 2
fi

exit 0
