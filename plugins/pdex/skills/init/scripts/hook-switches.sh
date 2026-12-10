#!/bin/sh
# hook-switches.sh — lists the hook switch names and checks a config's `hooks` block against them.
# Writes nothing. `--help` is the contract.
#
# POSIX sh; jq for `check` only. Invocable as `sh hook-switches.sh …`, so it does not depend on the
# executable bit surviving a marketplace install.

PROG=$(basename "$0")

# ── Exit codes ───────────────────────────────────────────────────────────────────────────
EX_OK=0
EX_USAGE=2
EX_CONFIG=2
EX_NOJQ=3
EX_HOOKS=5

usage() {
	cat <<EOF
Usage:
  $PROG list  [--hooks-dir <dir>]
  $PROG check --config <file> [--hooks-dir <dir>]
  $PROG --help

Writes nothing, ever.

A switch name is the file name without .sh of every *.sh directly inside the hooks dir that is a
file (a symbolic link to a file counts), whose name does not start with lib- and holds no line
break, and that holds a line whose first non-blank token is . and that names lib-hook-config.sh.

  --hooks-dir <dir>   Default: hooks/scripts of the plugin this script sits in, found through
                      a symbolic link to the script.
  --config <file>     The config to check; a symbolic link is read through.

list      One switch name per line, in LC_ALL=C sort order. Needs no jq.

check     Needs jq. Prints, in this order:
  missing: <name>       each switch name that is no key of hooks, in list order
  unknown: <key>        each key of hooks whose value is a boolean and that is no switch name,
                        in LC_ALL=C sort order; capExemptAgentTypes and leadCommands are
                        never unknown; a key holding a line break is printed as its JSON string
  exempt: present       hooks has the key capExemptAgentTypes, whatever its value
  exempt: absent        it does not
  A key counts as present whatever its value (false, "false", null). A config with no hooks key
  prints every name as missing, then exempt: absent.

Every refusal prints one stderr line and nothing on stdout. When two hold, the first in this
list wins: usage, jq missing, the hooks dir, the config.

Exit | Meaning
  $EX_OK    listed, or (check) the config was read; the lines are the result
  $EX_USAGE    usage: no subcommand, an unknown subcommand or option, an extra argument, an option
       given twice or without its value, --config given to list, check without --config;
       or (check) the config is missing, a directory, unreadable, not exactly one JSON value,
       not an object, or has a hooks value that is not an object
  $EX_NOJQ    (check) jq is not installed
  $EX_HOOKS    the hooks dir is missing or unreadable, holds a candidate *.sh it cannot read, or
       yields no name
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }

# ── Arguments ────────────────────────────────────────────────────────────────────────────
subcommand=""
hooks_dir=""
hooks_given=0
config=""
config_given=0

while [ $# -gt 0 ]; do
	case "$1" in
		--help)
			usage
			exit $EX_OK
			;;
		--hooks-dir)
			[ "$hooks_given" -eq 0 ] || { err "--hooks-dir given twice"; exit $EX_USAGE; }
			[ $# -ge 2 ] || { err "--hooks-dir needs a value"; exit $EX_USAGE; }
			hooks_dir=$2
			hooks_given=1
			shift 2
			;;
		--config)
			[ "$config_given" -eq 0 ] || { err "--config given twice"; exit $EX_USAGE; }
			[ $# -ge 2 ] || { err "--config needs a value"; exit $EX_USAGE; }
			config=$2
			config_given=1
			shift 2
			;;
		-*)
			err "unknown option: $1"
			exit $EX_USAGE
			;;
		*)
			[ -z "$subcommand" ] || { err "unexpected argument: $1"; exit $EX_USAGE; }
			subcommand=$1
			shift
			;;
	esac
done

case "$subcommand" in
	list)
		[ "$config_given" -eq 0 ] || { err "--config is not an option of list"; exit $EX_USAGE; }
		;;
	check)
		[ "$config_given" -eq 1 ] || { err "check needs --config <file>"; exit $EX_USAGE; }
		;;
	"")
		err "no subcommand; use list or check"
		exit $EX_USAGE
		;;
	*)
		err "unknown subcommand: $subcommand"
		exit $EX_USAGE
		;;
esac

if [ "$subcommand" = "check" ] && ! command -v jq >/dev/null 2>&1; then
	err "jq is not installed; check needs it"
	exit $EX_NOJQ
fi

# ── Switch names ─────────────────────────────────────────────────────────────────────────
if [ "$hooks_given" -eq 0 ]; then
	self=$0
	while [ -L "$self" ]; do
		link=$(readlink "$self") || break
		case "$link" in
			/*) self=$link ;;
			*) self="$(dirname "$self")/$link" ;;
		esac
	done
	hooks_dir="$(dirname "$self")/../../../hooks/scripts"
fi
[ -d "$hooks_dir" ] || { err "hooks dir not found: $hooks_dir"; exit $EX_HOOKS; }
{ [ -r "$hooks_dir" ] && [ -x "$hooks_dir" ]; } || { err "hooks dir is unreadable: $hooks_dir"; exit $EX_HOOKS; }

names=""
for f in "$hooks_dir"/*.sh; do
	[ -f "$f" ] || continue
	name=${f##*/}
	name=${name%.sh}
	case "$name" in lib-* | *"
"*) continue ;; esac
	[ -r "$f" ] || { err "cannot read $f"; exit $EX_HOOKS; }
	if grep -Eq '^[[:blank:]]*\.[[:blank:]].*lib-hook-config\.sh' "$f"; then
		names="$names$name
"
	fi
done
[ -n "$names" ] || { err "hooks dir yields no switch name: $hooks_dir"; exit $EX_HOOKS; }
names=$(printf '%s' "$names" | LC_ALL=C sort)

if [ "$subcommand" = "list" ]; then
	printf '%s\n' "$names"
	exit $EX_OK
fi

# ── check ────────────────────────────────────────────────────────────────────────────────
# -e follows links, so a dangling link is a missing config.
[ -e "$config" ] || { err "config not found: $config"; exit $EX_CONFIG; }
[ ! -d "$config" ] || { err "config is a directory: $config"; exit $EX_CONFIG; }
[ -r "$config" ] || { err "config is unreadable: $config"; exit $EX_CONFIG; }

# The first output line is the verdict; the lines after "ok" are the result.
# jq can exit on a bad config before it reads the names, so printf's write error is not reported.
result=$(printf '%s\n' "$names" 2>/dev/null | jq -R -r -s --slurpfile doc "$config" '
	(split("\n") | map(select(length > 0))) as $names
	| if ($doc | length) != 1 then "not exactly one JSON value"
	elif ($doc[0] | type) != "object" then "not a JSON object"
	elif ($doc[0] | has("hooks")) and ($doc[0].hooks | type) != "object" then "hooks is not an object"
	else
		($doc[0].hooks // {}) as $h
		| "ok",
		($names[] | select(. as $n | $h | has($n) | not) | "missing: " + .),
		($h | keys[]
			| select(. != "capExemptAgentTypes" and . != "leadCommands")
			| select(($h[.] | type) == "boolean")
			| select(. as $k | $names | any(. == $k) | not)
			| "unknown: " + (if test("\n") then tojson else . end)),
		(if $h | has("capExemptAgentTypes") then "exempt: present" else "exempt: absent" end)
	end' 2>/dev/null) || { err "config is not exactly one JSON value: $config"; exit $EX_CONFIG; }

case "$result" in
	"ok
"*)
		printf '%s\n' "${result#ok
}"
		exit $EX_OK
		;;
	*)
		err "config $result: $config"
		exit $EX_CONFIG
		;;
esac
