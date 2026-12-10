#!/bin/sh
# PreToolUse (Bash): while lead mode is on in a session, refuses (exit 2) a main-session command that runs the
# config's commands.check or commands.test, an entry of hooks.leadCommands or the plugin's validator, so a
# command-runner subagent runs it. The validator's `ownership` run passes, because the lead reads its answer at a decision point. The main session's `sh <dir>/skills/lead/scripts/lead-mode.sh on|off`, alone or beside its
# `--help` call, turns the mode on and off. lead-gate.mjs decides; any error lets the command run.
# A prefix matches whole words. A leadCommands entry's last word that ends in / also matches a word that starts with it.
# Text inside `$( )` or backticks is not parsed: a heavy command written there runs.
# So does one behind a wrapper the shared prefix-word list lacks (`env`, `exec`, `nohup`),
# or behind a prefix word with an option (`time -p`).

payload=$(cat)

# A payload whose agent_id is a non-empty string is a subagent's: it passes before another command starts.
rest=${payload#*'"agent_id"'}
if [ "$rest" != "$payload" ]; then
	while :; do
		case $rest in
		[[:space:]:]*) rest=${rest#?} ;;
		*) break ;;
		esac
	done
	case $rest in
	'""'* | null*) ;;
	'"'*) exit 0 ;;
	esac
fi

# Without a lead-mode.sh call and without a marker of any session, nothing can be refused: no lookup starts.
case $payload in
*lead-mode.sh*) ;;
*)
	tmp=${TMPDIR:-${TMP:-${TEMP:-/tmp}}}
	set -- "${tmp%/}/core-workflow-lead/"*
	[ -e "$1" ] || exit 0
	;;
esac

case $0 in
	*/*) here=${0%/*} ;;
	*) here=. ;;
esac
. "$here/lib-hook-config.sh"
hook_config || exit 0
hook_runner_ready node || exit 0
set -f
verdict=$(printf '%s' "$payload" | $HOOK_RUNNER node "$here/lead-gate.mjs" "$HOOK_CONFIG" 2>/dev/null)
[ "$verdict" = block ] || exit 0
root=$(cd "$here/../.." && pwd)
printf 'BLOCKED: While leading, hand this command to a command-runner. If you will fix and rerun, hand down the whole loop with its stop condition and a 150-word return. The switch is `hooks.lead-gate` in the workflow config. If no lead run is going on, end lead mode with: sh "%s/skills/lead/scripts/lead-mode.sh" off\n' "$root" >&2
exit 2
