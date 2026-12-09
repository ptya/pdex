# _repo-key.sh — sourced, never run: the per-repository key and the plan store's root.
# Defines functions only; nothing runs at source time.

# repo_identity <physical-root> — sets identity and key_source.
# The main worktree's top level: the parent of git-common-dir. `--path-format=absolute` needs git
# 2.31; an older git rejects it and the plain form (relative to the root) is made absolute here. A
# common dir that is not named `.git` (a bare or unusual layout) falls back to --show-toplevel.
repo_identity() {
	identity="$1"
	key_source="project-root"
	common=$(unset GIT_DIR GIT_WORK_TREE; git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
	if [ -z "$common" ]; then
		common=$(unset GIT_DIR GIT_WORK_TREE; git -C "$1" rev-parse --git-common-dir 2>/dev/null)
		if [ -n "$common" ]; then
			case "$common" in
				/*) ;;
				*) common=$(cd "$1/$common" 2>/dev/null && pwd -P) ;;
			esac
		fi
	fi
	if [ -n "$common" ]; then
		# A project root below the repository's top (a monorepo's `repo/app`) keeps its own key: the
		# path below the top is carried over onto the main worktree's top, so `main/app` and a linked
		# worktree's `wt/app` share one key while `main/app` and `main/other` do not.
		top=$(unset GIT_DIR GIT_WORK_TREE; git -C "$1" rev-parse --show-toplevel 2>/dev/null)
		below=""
		case "$1" in
			"$top") ;;
			"$top"/*) below=${1#"$top"} ;;
		esac
		if [ "$(basename "$common")" = ".git" ]; then
			identity="$(dirname "$common")$below"
			key_source="git-common-dir"
		elif [ -n "$top" ]; then
			identity="$top$below"
			key_source="git-toplevel"
		fi
	fi
}

# repo_key — sets key from identity. LC_ALL=C: the same key whatever the caller's locale.
repo_key() {
	key=$(printf '%s' "$identity" | LC_ALL=C tr -c 'A-Za-z0-9' '-')
}

# repo_store_root — sets store_root to $HOME/.claude-core-workflow, absolute and single-slashed;
# returns 1 when HOME is unset or empty.
repo_store_root() {
	[ -n "${HOME:-}" ] || return 1
	store_root="$HOME/.claude-core-workflow"
	case "$store_root" in
		/*) ;;
		*) store_root="$(pwd -P)/$store_root" ;;
	esac
	store_root=$(printf '%s' "$store_root" | sed -e 's#//*#/#g' -e 's#/\./#/#g' -e 's#/\.$##' -e 's#\(.\)/$#\1#')
}
