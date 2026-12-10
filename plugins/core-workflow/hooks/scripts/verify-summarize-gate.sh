#!/bin/sh
# PostToolUse gate (Bash) for verification-output compression, in a project with a config.
#
# Cheap coarse filter that runs on EVERY Bash tool call. It does a substring
# match against the raw payload for the handful of verification command shapes
# and exits immediately — changing nothing — for everything else, so we don't
# pay Node startup on the common case.
#
# It is allowed to OVER-match (the worker re-checks with anchored patterns and
# emits nothing when the command isn't really a verification run). It must NEVER
# UNDER-match: under-matching is the only real bug. When in doubt, match.
#
# On a match it pipes the untouched payload into the worker, which is the authority for
# classification / summarization / emission.
#
# --acts, the one argument: exits 0 when the hook acts in the project, else 1; no stdin, no output.

case $0 in
	*/*) here=${0%/*} ;;
	*) here=. ;;
esac

if [ "$#" -eq 1 ] && [ "$1" = "--acts" ]; then
	[ -n "${CLAUDE_PROJECT_DIR:-}" ] || CLAUDE_PROJECT_DIR=$(pwd)
	. "$here/lib-hook-config.sh"
	hook_config </dev/null && exit 0
	exit 1
fi

payload=$(cat)

# Set by this plugin's function-hook mod (hooks/mods/verify-summarize.ts), which summarizes the same
# output in-process wherever Claude Code loads mods. Without this the output would be summarized twice.
[ "${CORE_WORKFLOW_VERIFY_MOD:-}" = "1" ] && exit 0

[ -n "${CLAUDE_PROJECT_DIR:-}" ] || exit 0

# Coarse, deliberately over-eager. Matches on any verification token appearing
# anywhere in the payload (command OR captured output). False positives are fine.
# Before the lookup: one grep is cheaper than the lookup's shell, and most calls stop here.
printf '%s' "$payload" | grep -qiE 'vitest|eslint|svelte-check|tsc|typecheck|type-check|prettier|test|lint|build|check|format' || exit 0

. "$here/lib-hook-config.sh"
hook_config || exit 0
hook_runner_ready node || exit 0
set -f
printf '%s' "$payload" | $HOOK_RUNNER node "$here/verify-summarize.mjs"

exit 0
