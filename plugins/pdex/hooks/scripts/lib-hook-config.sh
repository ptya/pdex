# Sourced by a hook wrapper, never run: whether the hook acts, and what may start its worker.
# The switch is hooks.<name>, <name> being the sourcing wrapper's file name ($0) without .sh.

# hook_config — 0 when the hook acts, with HOOK_CONFIG the config's path and HOOK_RUNNER its runner
# (empty without one); 1 when it stops. Prints nothing.
hook_config() {
	HOOK_CONFIG=
	HOOK_RUNNER=
	_hc_nl='
'
	case ${CLAUDE_PROJECT_DIR:-} in
	'' | *"$_hc_nl"*) return 1 ;;
	esac
	case $0 in
	*/*) _hc_here=${0%/*} ;;
	*) _hc_here=. ;;
	esac
	_hc_found=$(sh "$_hc_here/../../skills/init/scripts/resolve-config.sh" --config-only \
		--project-root "$CLAUDE_PROJECT_DIR" 2>/dev/null) || return 1
	case $_hc_found in
	*"${_hc_nl}config: "*) ;;
	*) return 1 ;;
	esac
	_hc_config=${_hc_found#*"${_hc_nl}config: "}
	_hc_config=${_hc_config%%"$_hc_nl"*}
	_hook_installed jq || return 1
	_hc_name=${0##*/}
	_hc_name=${_hc_name%.sh}
	# The first 3 characters are "on " or "off", the runner follows; a config jq cannot read is on.
	_hc_state=$(jq -rn --arg name "$_hc_name" '
		input | (if type == "object" then . else {} end) as $c
		| (if ($c.hooks | type) == "object" and $c.hooks[$name] == false then "off" else "on " end)
			+ ($c.runner | if type == "string" then . else "" end)' "$_hc_config" 2>/dev/null) || _hc_state="on "
	case $_hc_state in
	off*) return 1 ;;
	esac
	HOOK_CONFIG=$_hc_config
	HOOK_RUNNER=${_hc_state#on }
	return 0
}

# hook_main <dir> — 0 when the config lookup for <dir> reports scope personal and a main: line, with
# HOOK_MAIN that line's folder; 1 otherwise, with HOOK_MAIN empty. Prints nothing.
hook_main() {
	HOOK_MAIN=
	_hm_nl='
'
	case $0 in
	*/*) _hm_here=${0%/*} ;;
	*) _hm_here=. ;;
	esac
	_hm_found=$(sh "$_hm_here/../../skills/init/scripts/resolve-config.sh" --config-only \
		--project-root "$1" 2>/dev/null) || return 1
	case "$_hm_nl$_hm_found$_hm_nl" in
	*"${_hm_nl}scope: personal$_hm_nl"*"${_hm_nl}main: "*) ;;
	*) return 1 ;;
	esac
	_hm_main=${_hm_found#*"${_hm_nl}main: "}
	HOOK_MAIN=${_hm_main%%"$_hm_nl"*}
	return 0
}

# hook_runner_ready <command> — 0 when `$HOOK_RUNNER <command>` can start: the runner's first word is
# installed, or with no runner, <command> is. Prints nothing.
hook_runner_ready() {
	_hr_command=$1
	case $- in
	*f*) _hr_glob= ;;
	*) _hr_glob=1 && set -f ;;
	esac
	set -- $HOOK_RUNNER
	[ -n "$_hr_glob" ] && set +f
	[ "$#" -gt 0 ] || set -- "$_hr_command"
	_hook_installed "$1"
}

# Installed: the path naming the word, a slash in it, is a regular file with the execute bit; a builtin, keyword or function is not.
_hook_installed() {
	case $1 in
	*/*) _hi_path=$1 ;;
	*) _hi_path=$(command -v "$1" 2>/dev/null) || return 1 ;;
	esac
	case $_hi_path in
	*/*) [ -f "$_hi_path" ] && [ -x "$_hi_path" ] && return 0 ;;
	*) # dash names a file found through an empty PATH entry without a slash, as it does a builtin.
		(PATH=/dev/null && command -v "$1") >/dev/null 2>&1 && return 1 ;;
	esac
	case $1 in
	*/*) return 1 ;;
	esac
	# dash's command -v names the first file on PATH even without the execute bit, yet runs the first executable one.
	_hi_rest=${PATH-}:
	while [ -n "$_hi_rest" ]; do
		_hi_dir=${_hi_rest%%:*}
		_hi_rest=${_hi_rest#*:}
		[ -f "${_hi_dir:-.}/$1" ] && [ -x "${_hi_dir:-.}/$1" ] && return 0
	done
	return 1
}
