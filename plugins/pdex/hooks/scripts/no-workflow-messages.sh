#!/bin/sh
# PreToolUse (SendMessage): blocks a message to an agent a workflow spawned, in a project with a config.
# Pipes the payload to no-workflow-messages.mjs, which decides.

payload=$(cat)

case $0 in
	*/*) here=${0%/*} ;;
	*) here=. ;;
esac
. "$here/lib-hook-config.sh"
hook_config || exit 0
hook_runner_ready node || exit 0
set -f
printf '%s' "$payload" | $HOOK_RUNNER node "$here/no-workflow-messages.mjs"
