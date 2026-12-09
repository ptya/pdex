#!/bin/sh
# PreToolUse (Read): caps the images one subagent may view, in a project with a config.
# Pipes the payload and the config's path to screenshot-cap.mjs, which decides.

payload=$(cat)

# The main session's payload has no `agent_id`; it starts no other command on its every call.
case $payload in
	*'"agent_id"'*) ;;
	*) exit 0 ;;
esac

case $0 in
	*/*) here=${0%/*} ;;
	*) here=. ;;
esac
. "$here/lib-hook-config.sh"
hook_config || exit 0
hook_runner_ready node || exit 0
set -f
printf '%s' "$payload" | $HOOK_RUNNER node "$here/screenshot-cap.mjs" "$HOOK_CONFIG"
