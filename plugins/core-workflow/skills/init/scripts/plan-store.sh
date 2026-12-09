#!/bin/sh
# plan-store.sh — creates and reports the plan store of one repository: a folder under the home
# folder that holds plan documents kept out of git. `--help` is the contract.
#
# POSIX sh only; git is used when present. Invocable as `sh plan-store.sh …`, so it does not depend on
# the executable bit surviving a marketplace install.

PROG=$(basename "$0")
. "$(dirname "$0")/_repo-key.sh"

# ── Exit codes ───────────────────────────────────────────────────────────────────────────
EX_OK=0        # done, or (inspect) reported
EX_USAGE=2     # bad subcommand or flag, --project-root missing, HOME unset or empty
EX_NOROOT=3    # --project-root is not a directory
EX_FS=5        # a path in the way is the wrong kind, or the store or the README could not be created

usage() {
	cat <<EOF
Usage:
  $PROG inspect --project-root <dir>
  $PROG apply   --project-root <dir>
  $PROG --help

Creates and reports the plan store of one repository. Writes nothing inside the project root,
whatever sits there.

  --project-root <dir>   The project. Resolved to an absolute physical path (cd + pwd -P).

The store is <store root>/<key>/tasks. The store root is a folder under HOME, absolute and
single-slashed. <key> is the project's identity path with every character outside [A-Za-z0-9]
replaced by '-'. The identity path is the main worktree's top level when the project is in a git
repository, plus the project root's path below that top when it is a subdirectory (so a linked
worktree shares the store of the main checkout, and two projects in one repository do not); else
the project root itself. key_source says which.

inspect   Writes nothing, ever. Prints, one per line and in this order:
  store_root: <path>                    the store root
  store: <path>                         the store directory
  store_present: yes|no                 whether it exists as a directory
  key_source: git-common-dir|git-toplevel|project-root
                                        how the identity path was found

apply     Idempotent. Creates the store when absent, and README.md in the store root when absent;
          an existing README.md is never rewritten, whatever it holds. Every refusal is decided
          before the first write: the store root, <store root>/<key> or the store exists and is
          not a directory, or README.md exists and is not a regular file. Prints, in this order:
  store_root: <path>                    the store root
  store_path: <path>                    the store directory
  store: created|present
  readme: created|present
  A second apply prints present twice and changes nothing.

Exit | Meaning
  $EX_OK    done, or (inspect) reported
  $EX_USAGE    usage: a bad subcommand or flag, --project-root missing, or HOME unset or empty
  $EX_NOROOT    --project-root is not a directory
  $EX_FS    a path in the way is the wrong kind, or the store or the README could not be created;
       one stderr line names the path, and a wrong kind creates nothing
EOF
}

readme_text() {
	cat <<'EOF'
# Plan store

Plan documents kept out of git, one folder per repository: `<repository key>/tasks/`. The
core-workflow plugin for Claude Code writes them here for a repository whose workflow config
records `docs.tasks` as `uncommitted`. A repository key is the repository's path with every
character outside letters and digits replaced by a dash.

Deleting a folder deletes that repository's plans. Nothing else is stored here.
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }

# ── Arguments ────────────────────────────────────────────────────────────────────────────
subcommand=""
root_arg=""
root_given=0

while [ $# -gt 0 ]; do
	case "$1" in
		--help|-h) usage; exit $EX_OK ;;
		--project-root)
			[ $# -ge 2 ] || { err "--project-root needs a value"; usage >&2; exit $EX_USAGE; }
			root_arg="$2"; root_given=1; shift 2 ;;
		-*) err "unknown option: $1"; usage >&2; exit $EX_USAGE ;;
		*)
			if [ -n "$subcommand" ]; then
				err "unexpected argument: $1"; usage >&2; exit $EX_USAGE
			fi
			subcommand="$1"
			shift
			;;
	esac
done

case "$subcommand" in
	inspect|apply) ;;
	"") err "no subcommand"; usage >&2; exit $EX_USAGE ;;
	*) err "unknown subcommand: $subcommand"; usage >&2; exit $EX_USAGE ;;
esac

[ "$root_given" -eq 1 ] || { err "--project-root is required"; usage >&2; exit $EX_USAGE; }

[ -d "$root_arg" ] || { err "--project-root is not a directory: $root_arg"; exit $EX_NOROOT; }
root=$(cd "$root_arg" && pwd -P) || { err "cannot enter --project-root: $root_arg"; exit $EX_NOROOT; }

repo_store_root || { err "HOME is unset or empty; cannot place the store"; exit $EX_USAGE; }
repo_identity "$root"
repo_key
KEY_DIR="$store_root/$key"
STORE="$KEY_DIR/tasks"
README="$store_root/README.md"

# printf, never echo: dash's echo rewrites a backslash inside a path.
if [ "$subcommand" = "inspect" ]; then
	if [ -d "$STORE" ]; then present="yes"; else present="no"; fi
	printf '%s\n' "store_root: $store_root"
	printf '%s\n' "store: $STORE"
	printf '%s\n' "store_present: $present"
	printf '%s\n' "key_source: $key_source"
	exit $EX_OK
fi

# ── apply ────────────────────────────────────────────────────────────────────────────────
# -L as well as -e: a dangling link is in the way too.
for p in "$store_root" "$KEY_DIR" "$STORE"; do
	if { [ -e "$p" ] || [ -L "$p" ]; } && [ ! -d "$p" ]; then
		err "not a directory: $p"
		exit $EX_FS
	fi
done
if { [ -e "$README" ] || [ -L "$README" ]; } && [ ! -f "$README" ]; then
	err "not a regular file: $README"
	exit $EX_FS
fi

printf '%s\n' "store_root: $store_root"
printf '%s\n' "store_path: $STORE"

if [ -d "$STORE" ]; then
	printf '%s\n' "store: present"
else
	mkdir -p "$STORE" 2>/dev/null || { err "could not create the store: $STORE"; exit $EX_FS; }
	printf '%s\n' "store: created"
fi

if [ -f "$README" ]; then
	printf '%s\n' "readme: present"
else
	# noclobber: a README that appears meanwhile is not overwritten, and is not a failure.
	if (set -C; readme_text >"$README") 2>/dev/null; then
		printf '%s\n' "readme: created"
	elif [ -f "$README" ]; then
		printf '%s\n' "readme: present"
	else
		err "could not create the README: $README"; exit $EX_FS
	fi
fi
exit $EX_OK
