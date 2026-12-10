#!/bin/sh
# resolve-config.sh — the one lookup of a project's config: which file, in which scope, where its
# plans live, which ticket keys its tracker takes, which comment mode it writes in, and where each
# kind of file goes in each scope.
# `--help` is the contract.
#
# POSIX sh only. `--config-only` starts no external command unless the root is inside a linked git
# worktree and holds neither config file: everything before and in the lookup uses builtins only.

PROG=${0##*/}
case "$0" in
	*/*) HERE=${0%/*} ;;
	*) HERE=. ;;
esac

# ── Exit codes ───────────────────────────────────────────────────────────────────────────
EX_OK=0       # done, a none result included
EX_USAGE=2    # bad flag, root, kind, name or scope, or --path on none without --scope
EX_NONE=3     # --require and no config in either scope
EX_PLANS=4    # the config exists but docs.tasks cannot be read, or docs.tracker or comments is invalid; every other line is printed

usage() {
	cat <<EOF
Usage:
  $PROG --project-root <dir> [--config-only] [--require]
  $PROG --project-root <dir> --path <kind> [--name <name>] [--scope project|personal] [--require]
  $PROG --help

Finds a project's config and reports it. Writes nothing.

  --project-root <dir>   The project. Resolved to an absolute physical path.
  --config-only          Print the scope:, config: and main: lines only. Reads no JSON, and starts no
                         external command unless the root is inside a linked git worktree and
                         holds neither config file.
  --require              Exit $EX_NONE when no config is found in either scope.
  --path <kind>          Print the path of one kind of file, relative to the project root, and
                         nothing else. The kinds are the first column of the list file. Without
                         --scope, when the lookup would print a main: line and the path is absent
                         from the root but present below the main: folder, print that path,
                         absolute.
  --name <name>          Replaces <name> in that path. Required when the path holds <name>; only
                         letters, digits, dot, underscore and dash, and not a first dot or dash.
  --scope <scope>        project or personal. Default: the resolved scope; required when it is none.

The list file is scope-files.tsv beside this script, or the file CORE_WORKFLOW_SCOPE_FILES names: one
line per kind, four tab-separated fields: kind, project-scope path, personal-scope path, copy|keep.
The row of kind config names the two config files.

Lookup: <root>/<project config>; else <root>/<personal config>; else, when the root is inside a
linked git worktree, the personal config at the same path below the main checkout's top.
A linked worktree of a submodule or of a bare repository, and one whose main checkout has moved,
has no fallback.

Report, one per line, in this order, each line only when it applies:
  scope: project|personal|none
  config: <path>              the config file, absolute; absent on none
  main: <dir>                 the main checkout's project root, when the config was found there
  ignored: <path>             the personal config, when both files sit in the root
  plans: <dir>|none           none for no config or a docs.tasks of null or absent; the value as
                              written for any other non-empty string with no control character, but the
                              string none as ./none;
                              the tasks folder of this repository's store under the home folder,
                              <store root>/<key>/tasks/, for exactly uncommitted
  tracker: <pattern>|none|invalid
                              the verdict of tracker.jq beside this script: none for no config or a
                              docs.tracker of null or absent; the keyPattern as written for a valid
                              docs.tracker that grep -E accepts; invalid for any other config that
                              jq reads, with exit $EX_PLANS
  comments: default|agentic|invalid
                              the verdict of comments.jq beside this script: default for no config,
                              a comments of null or absent, or a valid comments whose style is
                              null, absent or default; agentic for a valid comments whose style is
                              agentic, its publicEntries never printed; invalid for any other
                              config that jq reads, with exit $EX_PLANS
  key: <key>                  the repository's key: its identity path with every character outside
                              [A-Za-z0-9] replaced by '-'
  key_source: git-common-dir|git-toplevel|project-root
                              how the identity path was found

Exit | Meaning
  $EX_OK    done, a none result included
  $EX_USAGE    usage: an unknown flag, a missing or non-directory --project-root, an unknown kind or
       scope, a missing --name for a path that holds <name>, a name with a character outside
       letters, digits, dot, underscore and dash or a first dot or dash, --path on a none
       result without --scope, or an unreadable list file; also a resolved project root, a main:
       folder or a store root that holds a line break, or a missing or unreadable file
       _repo-key.sh or _tracker-pattern.sh beside this script: one stderr line, no stdout
  $EX_NONE    --require, and no config in either scope
  $EX_PLANS    the config exists but plans: cannot be read, or tracker: is invalid, or
       comments: is invalid. None of the three is read when jq is not on PATH, the file cannot be read or
       jq cannot parse it, and tracker: or comments: is not read when its filter, tracker.jq or
       comments.jq, cannot be run (then only that line is omitted): each line not read is
       omitted and one line on stderr says why. A file jq parses that is not one JSON value
       (empty, only white space, or two or more values) omits plans: and prints tracker: invalid
       and comments: invalid, with one stderr line for the three.
       plans: is not read when docs.tasks is not a string, docs.tasks is empty,
       docs.tasks holds a line break or another control character, or HOME is not set for a
       docs.tasks of uncommitted. tracker: is invalid when the config or docs is not an
       object, or docs.tracker is not an object or null, lacks a non-empty string keyPattern or
       read, holds a keyPattern of exactly none or invalid, holds a create that is
       neither a string nor null, holds a key other than the three, holds a line break or another
       control character in one of its strings, or when grep -E rejects the keyPattern.
       comments: is invalid when the config is not an object, or comments is not an object or
       null, holds a style other than default, agentic or null, a publicEntries that is not a
       list or null or an item of it that is not a non-empty string free of control characters,
       or a key other than style and publicEntries. Each line not read is omitted, and each
       invalid tracker: or comments: line printed, with one line on stderr saying why; every
       other line is printed
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }
usage_error() { err "$1"; usage >&2; exit $EX_USAGE; }

# ── Arguments ────────────────────────────────────────────────────────────────────────────
root_arg=""
root_given=0
config_only=0
require=0
path_kind=""
path_given=0
path_name=""
name_given=0
path_scope=""

need_value() {
	[ "$1" -ge 2 ] || usage_error "$2 needs a value"
}

while [ $# -gt 0 ]; do
	case "$1" in
		--help|-h) usage; exit $EX_OK ;;
		--project-root) need_value $# "--project-root"; root_arg="$2"; root_given=1; shift 2 ;;
		--config-only) config_only=1; shift ;;
		--require) require=1; shift ;;
		--path) need_value $# "--path"; path_kind="$2"; path_given=1; shift 2 ;;
		--name) need_value $# "--name"; path_name="$2"; name_given=1; shift 2 ;;
		--scope) need_value $# "--scope"; path_scope="$2"; shift 2 ;;
		*) usage_error "unknown argument: $1" ;;
	esac
done

[ "$root_given" -eq 1 ] || usage_error "--project-root is required"
if [ "$path_given" -eq 1 ]; then
	[ "$config_only" -eq 0 ] || usage_error "--path and --config-only cannot be combined"
	case "$path_scope" in
		""|project|personal) ;;
		*) usage_error "--scope must be project or personal, got: $path_scope" ;;
	esac
	if [ "$name_given" -eq 1 ]; then
		case "$path_name" in
			"") usage_error "--name is empty" ;;
			*[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-]*|.*|-*) usage_error "--name may hold only letters, digits, dot, underscore and dash, and must not start with a dot or dash, got: $path_name" ;;
		esac
	fi
else
	[ "$name_given" -eq 0 ] && [ -z "$path_scope" ] || usage_error "--name and --scope need --path"
fi

# ── The sourced files ────────────────────────────────────────────────────────────────────
# A shell's own error on a failed `.` differs by shell in text and exit, and no reader can tell it.
for lib in _repo-key.sh _tracker-pattern.sh; do
	[ -f "$HERE/$lib" ] && [ -r "$HERE/$lib" ] || { err "cannot read $HERE/$lib, a file of this script"; exit $EX_USAGE; }
done
. "$HERE/_repo-key.sh"
. "$HERE/_tracker-pattern.sh"

# ── The list ─────────────────────────────────────────────────────────────────────────────
TAB='	'
list="${CORE_WORKFLOW_SCOPE_FILES:-$HERE/scope-files.tsv}"
[ -f "$list" ] && [ -r "$list" ] || usage_error "cannot read the list file: $list"
cfg_project=""
cfg_personal=""
kind_found=0
kind_project=""
kind_personal=""
while IFS="$TAB" read -r l_kind l_project l_personal l_mode || [ -n "$l_kind" ]; do
	if [ "$l_kind" = "config" ]; then
		cfg_project=$l_project
		cfg_personal=$l_personal
	fi
	if [ "$path_given" -eq 1 ] && [ "$l_kind" = "$path_kind" ]; then
		kind_found=1
		kind_project=$l_project
		kind_personal=$l_personal
	fi
done <"$list"
[ -n "$cfg_project" ] && [ -n "$cfg_personal" ] || usage_error "the list file has no config row: $list"
[ "$path_given" -eq 0 ] || [ "$kind_found" -eq 1 ] || usage_error "unknown kind: $path_kind"

# ── The root ─────────────────────────────────────────────────────────────────────────────
[ -d "$root_arg" ] || usage_error "--project-root is not a directory: $root_arg"
# A relative root is entered as ./<value>, so a directory named - is not the previous directory.
case "$root_arg" in
	/*) root_enter=$root_arg ;;
	*) root_enter=./$root_arg ;;
esac
root=$(cd -P -- "$root_enter" && pwd) || usage_error "cannot enter --project-root: $root_arg"

# no_break <what> <path> — a path with a line break is never printed: one stderr line, exit 2.
NL='
'
no_break() {
	case "$2" in
		*"$NL"*) err "$1 holds a line break and cannot be reported"; exit $EX_USAGE ;;
	esac
}
no_break "the project root" "$root"

# ── The lookup ───────────────────────────────────────────────────────────────────────────
scope="none"
config=""
main=""
ignored=""
identity_known=0

# in_linked_worktree — succeeds when the nearest .git at or above the root is a file whose first
# line is `gitdir: <path>` with <path> ending in /worktrees/<one segment>. Builtins only.
in_linked_worktree() {
	lw_dir=$root
	while [ ! -e "$lw_dir/.git" ] && [ ! -L "$lw_dir/.git" ]; do
		[ -n "$lw_dir" ] || return 1
		lw_dir=${lw_dir%/*}
	done
	[ -f "$lw_dir/.git" ] && [ -r "$lw_dir/.git" ] || return 1
	lw_line=""
	IFS= read -r lw_line <"$lw_dir/.git"
	case "$lw_line" in
		"gitdir: "*) lw_path=${lw_line#gitdir: } ;;
		*) return 1 ;;
	esac
	[ -n "${lw_path##*/}" ] || return 1
	case "${lw_path%/*}" in
		*/worktrees) return 0 ;;
	esac
	return 1
}

lookup() {
	if [ -f "$root/$cfg_project" ]; then
		scope="project"
		config="$root/$cfg_project"
		[ -f "$root/$cfg_personal" ] && ignored="$root/$cfg_personal"
	elif [ -f "$root/$cfg_personal" ]; then
		scope="personal"
		config="$root/$cfg_personal"
	elif in_linked_worktree; then
		# Only the personal file falls back to the main checkout: the project file travels with git.
		repo_identity "$root"
		identity_known=1
		if [ "$key_source" = "git-common-dir" ] && [ "$identity" != "$root" ] \
			&& [ -f "$identity/$cfg_personal" ]; then
			scope="personal"
			config="$identity/$cfg_personal"
			main="$identity"
		fi
	fi
	no_break "the main checkout" "$main"
}

# ── --path ───────────────────────────────────────────────────────────────────────────────
if [ "$path_given" -eq 1 ]; then
	if [ -z "$path_scope" ] || [ "$require" -eq 1 ]; then
		lookup
		if [ "$scope" = "none" ] && [ "$require" -eq 1 ]; then
			err "no config in either scope"
			exit $EX_NONE
		fi
	fi
	path_resolved=0
	[ -n "$path_scope" ] || { path_scope=$scope; path_resolved=1; }
	case "$path_scope" in
		project) template=$kind_project ;;
		personal) template=$kind_personal ;;
		*) usage_error "no config in either scope; --path needs --scope" ;;
	esac
	out=""
	rest=$template
	while :; do
		case "$rest" in
			*"<name>"*)
				[ "$name_given" -eq 1 ] || usage_error "--path $path_kind needs --name"
				out=$out${rest%%"<name>"*}$path_name
				rest=${rest#*"<name>"}
				;;
			*) out=$out$rest; break ;;
		esac
	done
	# With --scope the path stays below the root, where a caller that writes the file wants it.
	if [ "$path_resolved" -eq 1 ] && [ -n "$main" ] && [ ! -e "$root/$out" ] && [ ! -L "$root/$out" ] \
		&& { [ -e "$main/$out" ] || [ -L "$main/$out" ]; }; then
		out=$main/$out
	fi
	printf '%s\n' "$out"
	exit $EX_OK
fi

# ── The report ───────────────────────────────────────────────────────────────────────────
lookup
if [ "$scope" = "none" ] && [ "$require" -eq 1 ]; then
	err "no config in either scope"
	exit $EX_NONE
fi

# emit <line> — lines are held until the end, so a plans: value with a line break prints nothing.
report=""
emit() { report=$report$1$NL; }
flush() { printf '%s' "$report"; }

emit "scope: $scope"
[ -n "$config" ] && emit "config: $config"
[ -n "$main" ] && emit "main: $main"
if [ "$config_only" -eq 1 ]; then flush; exit $EX_OK; fi
[ -n "$ignored" ] && emit "ignored: $ignored"

[ "$identity_known" -eq 1 ] || repo_identity "$root"
repo_key

status=$EX_OK
if [ -z "$config" ]; then
	emit "plans: none"
	emit "tracker: none"
	emit "comments: default"
elif ! command -v jq >/dev/null 2>&1; then
	err "plans:, tracker: and comments: not read, jq is not on PATH"
	status=$EX_PLANS
elif [ ! -r "$config" ]; then
	err "plans:, tracker: and comments: not read, $config cannot be read"
	status=$EX_PLANS
else
	# The plans line: one letter, then the value for S. tracker.jq answers the tracker line, and
	# comments.jq the comments line.
	tasks=$(jq -r -s '
		def ctl: explode | any(. < 32 or . == 127);
		if length != 1 then "M"
		else .[0] |
			if type != "object" then "X"
			elif .docs == null then "N"
			elif (.docs | type) != "object" then "X"
			elif .docs.tasks == null then "N"
			elif (.docs.tasks | type) != "string" then "X"
			elif .docs.tasks == "" then "E"
			elif (.docs.tasks | ctl) then "L"
			else "S" + .docs.tasks end
		end' "$config" 2>/dev/null)
	if [ $? -ne 0 ]; then
		err "plans:, tracker: and comments: not read, jq cannot parse $config"
		status=$EX_PLANS
	else
		case "$tasks" in
			M)
				err "plans: not read, tracker: and comments: invalid, $config is not one JSON value"
				status=$EX_PLANS
				;;
			N) emit "plans: none" ;;
			E)
				err "plans: not read, docs.tasks in $config is empty"
				status=$EX_PLANS
				;;
			L)
				err "plans: not read, docs.tasks in $config holds a line break or another control character"
				status=$EX_PLANS
				;;
			Suncommitted)
				if repo_store_root; then
					no_break "the plans value" "$store_root"; emit "plans: $store_root/$key/tasks/"
				else
					err "plans: not read, HOME is not set"
					status=$EX_PLANS
				fi
				;;
			Snone) emit "plans: ./none" ;;
			S*) emit "plans: ${tasks#S}" ;;
			*)
				err "plans: not read, docs.tasks in $config is not a string"
				status=$EX_PLANS
				;;
		esac
		# A set pattern holds no control character, so the line is one line. It is printed as data and
		# reaches grep as one argument, never a shell string.
		tracker=$(jq -r -s -f "$HERE/tracker.jq" "$config" 2>/dev/null)
		if [ $? -ne 0 ]; then
			err "tracker: not read, $HERE/tracker.jq could not be run"
			status=$EX_PLANS
		else
			case "$tracker" in
				none) emit "tracker: none" ;;
				"set$TAB"*)
					tracker=${tracker#"set$TAB"}
					if tracker_pattern_refused "$tracker"; then
						emit "tracker: invalid"
						err "tracker: invalid, docs.tracker in $config: $(tracker_pattern_reason)"
						status=$EX_PLANS
					else
						emit "tracker: $tracker"
					fi
					;;
				*)
					emit "tracker: invalid"
					# A file of not one value already has its stderr line, shared with plans.
					[ "$tasks" = M ] || err "tracker: invalid, docs.tracker in $config: ${tracker#"invalid$TAB"}"
					status=$EX_PLANS
					;;
			esac
		fi
		# The globs of an agentic comments stay in the filter's output: no reader of this line needs them.
		comments=$(jq -r -s -f "$HERE/comments.jq" "$config" 2>/dev/null)
		if [ $? -ne 0 ]; then
			err "comments: not read, $HERE/comments.jq could not be run"
			status=$EX_PLANS
		else
			case "$comments" in
				default) emit "comments: default" ;;
				"agentic$TAB"*) emit "comments: agentic" ;;
				*)
					emit "comments: invalid"
					# A file of not one value already has its stderr line, shared with plans and tracker.
					[ "$tasks" = M ] || err "comments: invalid, comments in $config: ${comments#"invalid$TAB"}"
					status=$EX_PLANS
					;;
			esac
		fi
	fi
fi

emit "key: $key"
emit "key_source: $key_source"
flush
exit $status
