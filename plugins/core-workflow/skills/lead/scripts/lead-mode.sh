#!/bin/sh
# lead-mode.sh — prints the lead mode the lead skill sets. Writes nothing: the lead-gate hook keeps the mode.
# `--help` is the contract.

PROG=$(basename "$0")

case $#:${1:-} in
1:on | 1:off)
	printf 'lead mode: %s\n' "$1"
	exit 0
	;;
1:--help)
	cat <<EOF
Usage:
  $PROG on|off
  $PROG --help

Prints one line, "lead mode: on" or "lead mode: off", and writes nothing.

The plugin's lead-gate hook keeps the mode. When the main session's Bash command is exactly
"sh <dir>/skills/lead/scripts/lead-mode.sh on", alone or beside this script's --help call, the
hook creates the session's lead mode marker
under core-workflow-lead/ in the temp dir; with "off", it removes the marker. While the marker
exists, the hook refuses a main-session command that runs commands.check, commands.test, an entry
of hooks.leadCommands or the plugin's validator. A subagent's call changes no mode. With the switch
hooks.lead-gate set to false, or without a config, the hook does nothing.
In a project without a config the hook keeps no mode, whatever this script prints.

Exit | Meaning
  0    printed the line, or this help
  2    usage: no argument, more than one, or one other than on, off or --help
EOF
	exit 0
	;;
esac
printf 'usage: %s on|off\n' "$PROG" >&2
exit 2
