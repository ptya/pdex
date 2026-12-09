#!/bin/sh
# PermissionRequest hook for eval runs: allows a file_path inside $CLAUDE_PROJECT_DIR/.claude/ by
# physical path, and prints nothing for any other, so the session's own rules decide.
set -u

allow() {
	printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}'
	exit 0
}

path=$(jq -r '.tool_input.file_path // empty' 2>/dev/null) || exit 0
[ -n "$path" ] && [ -n "${CLAUDE_PROJECT_DIR:-}" ] || exit 0
case "$path" in /*) ;; *) exit 0 ;; esac
proj=$(cd -P "$CLAUDE_PROJECT_DIR" 2>/dev/null && pwd -P) || exit 0

# Walk up to the nearest existing directory; the part not yet created is kept as text.
dir=${path%/*} rest=${path##*/}
while [ -n "$dir" ] && [ ! -d "$dir" ]; do
	rest="${dir##*/}/$rest"
	dir=${dir%/*}
done
[ -n "$dir" ] || dir=/
# A . or .. in the part not yet created cannot be resolved physically.
case "/$rest/" in */../* | */./*) exit 0 ;; esac
phys=$(cd -P "$dir" 2>/dev/null && pwd -P) || exit 0

case "${phys%/}/$rest" in "$proj/.claude/"*) allow ;; esac
exit 0
