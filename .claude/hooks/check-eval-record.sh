#!/bin/sh
# Dev-only check for THIS repo, never shipped. It holds
# CONTRIBUTING's "Run it before you believe it": a change to a skill carries the
# results record of a run of a case that names it, or the commit message says why no run was needed.
#
# Usage: check-eval-record.sh [--staged] [--message <file>] [--notice]
#   default    HEAD vs the working tree, untracked files included (run-all.sh); a non-empty
#              EVAL_NOT_RUN stands in for the message line the commit will carry
#   --staged   HEAD vs the index, every file read from the index (.githooks/)
#   --message  a commit message: a line opening with `eval: not run <reason>` waives the record
#   --notice   print what a failure would print, exit 0: pre-commit runs before the message exists
#
# A configVersion-only edit of init's config-schema.md (the release stamp) is not a skill change.
#
# Exit 0: no skill changed, each changed one has its record, or the waiver holds.
# Exit 1: a changed skill has no record; the message names each.

root=${CLAUDE_PROJECT_DIR:-$(pwd)}
plugin=plugins/core-workflow

[ -d "$root/$plugin" ] || exit 0
[ -d "$root/evals/cases" ] || exit 0
# -e, not -d: in a worktree `.git` is a file.
[ -e "$root/.git" ] || exit 0
git -C "$root" rev-parse --verify -q HEAD >/dev/null 2>&1 || exit 0

mode=tree message="" notice=0
while [ $# -gt 0 ]; do
	case "$1" in
		--staged) mode=staged ;;
		--message) message=${2:-}; [ $# -gt 1 ] && shift ;;
		--notice) notice=1 ;;
	esac
	shift
done

if [ "$mode" = staged ]; then
	changed() { git -C "$root" diff --cached --name-only --no-renames -z "$@" HEAD | tr '\0' '\n'; }
	read_file() { git -C "$root" show ":$1" 2>/dev/null; }
	case_files() { git -C "$root" ls-files -z -- 'evals/cases/*/case.json' | tr '\0' '\n'; }
else
	changed() {
		git -C "$root" diff --name-only --no-renames -z "$@" HEAD | tr '\0' '\n'
		git -C "$root" ls-files --others --exclude-standard -z | tr '\0' '\n'
	}
	read_file() { cat "$root/$1" 2>/dev/null; }
	case_files() { (cd "$root" && set +f && for f in evals/cases/*/case.json; do [ -f "$f" ] && printf '%s\n' "$f"; done); }
fi

skill_of() { read_file "evals/cases/$1/case.json" | jq -r '.skill // empty' 2>/dev/null; }

# A line opening with the phrase, then a reason that is more than spaces and separators.
waived_by_message() {
	[ -n "$message" ] && [ -f "$message" ] || return 1
	LC_ALL=C grep -E '^eval: not run([^[:alnum:]]|$)' "$message" |
		LC_ALL=C sed -e 's/^eval: not run//' -e 's/—//g' -e 's/–//g' -e 's/[[:space:]:;,.()-]//g' | grep -q .
}

# True when every added or removed content line of $1's diff against HEAD names configVersion.
stamp_only() {
	if [ "$mode" = staged ]; then d=$(git -C "$root" diff --cached HEAD -- "$1"); else d=$(git -C "$root" diff HEAD -- "$1"); fi
	lines=$(printf '%s\n' "$d" | grep -E '^[-+]' | grep -Ev '^(\+\+\+|---) ')
	[ -n "$lines" ] && ! printf '%s\n' "$lines" | grep -qv 'configVersion'
}

# Word-split on newlines only, and never glob: a changed path may hold spaces or a `*`.
set -f
IFS='
'
needs=""
for path in $(changed); do
	[ "$path" = "$plugin/skills/init/references/config-schema.md" ] && stamp_only "$path" && continue
	case "$path" in
		"$plugin"/skills/*/*) name=${path#"$plugin"/skills/}; name=${name%%/*} ;;
		*) continue ;;
	esac
	printf '%s\n' "$needs" | grep -qxF "$name" || needs="$needs
$name"
done
[ -n "$needs" ] || exit 0

recorded=""
for path in $(changed --diff-filter=AM); do
	case "$path" in evals/results/*.md) ;; *) continue ;; esac
	case "${path#evals/results/}" in */*) continue ;; esac
	case_name=$(read_file "$path" | head -n 1 | LC_ALL=C sed -n 's/^# \([^/ ][^/ ]*\) — [0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\}$/\1/p')
	[ -n "$case_name" ] || continue
	recorded="$recorded
$(skill_of "$case_name")"
done

missing=""
for name in $needs; do
	printf '%s\n' "$recorded" | grep -qxF "$name" || missing="$missing
$name"
done
unset IFS
[ -n "$missing" ] || exit 0

waived_by_message && exit 0
if [ "$mode" = tree ] && [ -n "${EVAL_NOT_RUN:-}" ]; then
	echo "eval-record: EVAL_NOT_RUN is set; the commit message must carry an \`eval: not run <reason>\` line." >&2
	exit 0
fi

{
	echo "eval-record: these skills changed with no results record of a case that names them:"
	IFS='
'
	for name in $missing; do
		cases=""
		for f in $(case_files); do
			c=${f#evals/cases/}; c=${c%/case.json}
			[ "$(skill_of "$c")" = "$name" ] && cases="$cases${cases:+, }sh evals/run.sh $c"
		done
		echo "  $name: ${cases:-no case names it yet; add one}"
	done
	unset IFS
	echo "  Run the case and include its evals/results/ record in this commit, or put a line"
	echo "  \`eval: not run <reason>\` in the commit message — CONTRIBUTING's \"Run it before you believe it\"."
} >&2
[ "$notice" -eq 1 ] && exit 0
exit 1
