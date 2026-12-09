#!/bin/sh
# The repo-local review stamp, the commit check that compares the index with it, and the Stop hook
# that asks once per staged content for a /workspace-review round.
#
# They live at the repo root (`.claude/hooks/`), not under plugins/, for the same reason the
# workspace-review skill does: the consumer cache holds the contents of plugins/core-workflow/ and
# nothing else. The *test* lives here anyway, because run-all.sh is the one command CONTRIBUTING
# tells you to run — a check nothing runs is not a ratchet. It no-ops in a consumer, where the check
# file is absent.

# DEV_HOOKS_FROM=<folder> reads the hook files from <folder>/dot-claude and <folder>/dot-githooks
# (a hand-over folder of files the owner puts in place) instead of the repository's own folders.
DEV_HOOKS_FROM=${DEV_HOOKS_FROM:-}

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$TESTS_DIR/../../../../.." && pwd)
if [ -n "$DEV_HOOKS_FROM" ]; then
	CLAUDE_DIR="$DEV_HOOKS_FROM/dot-claude"
	GITHOOKS_DIR="$DEV_HOOKS_FROM/dot-githooks"
else
	CLAUDE_DIR="$ROOT/.claude"
	GITHOOKS_DIR="$ROOT/.githooks"
fi
CHECK="$CLAUDE_DIR/hooks/check-workspace-review.sh"
STAMPER="$CLAUDE_DIR/hooks/review-stamp.sh"
REMIND="$CLAUDE_DIR/hooks/remind-workspace-review.sh"

if [ ! -f "$CHECK" ]; then
	report_and_exit
	exit $?
fi

CHECK_OUT=""

# assert_check <description> <project-dir> <expected-exit> [check args...]
# Leaves the check's stderr in $CHECK_OUT so a caller can assert on what it reported.
assert_check() {
	description="$1"
	project_dir="$2"
	expected_exit="$3"
	shift 3
	out=$(mktemp)
	CLAUDE_PROJECT_DIR="$project_dir" sh "$CHECK" "$@" >"$out" 2>&1
	actual_exit=$?
	CHECK_OUT=$(cat "$out")
	rm -f "$out"
	if [ "$actual_exit" = "$expected_exit" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $description"
		echo "  expected exit $expected_exit, got $actual_exit"
		[ -n "$CHECK_OUT" ] && echo "  output:   $CHECK_OUT"
	fi
}

REMIND_OUT=""

# assert_remind <description> <project-dir> <stdin> <expected-exit>
# A silent run (exit 0) must also print nothing; the output is left in $REMIND_OUT.
assert_remind() {
	out=$(mktemp)
	printf '%s' "$3" | CLAUDE_PROJECT_DIR="$2" sh "$REMIND" >"$out" 2>&1
	actual_exit=$?
	REMIND_OUT=$(cat "$out")
	rm -f "$out"
	if [ "$actual_exit" = "$4" ] && { [ "$4" != 0 ] || [ -z "$REMIND_OUT" ]; }; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  expected exit $4, got $actual_exit"
		[ -n "$REMIND_OUT" ] && echo "  output:   $REMIND_OUT"
	fi
}

assert_true() {
	if eval "$2"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: $1"; fi
}

write_stamp() { CLAUDE_PROJECT_DIR="$1" sh "$STAMPER" write >/dev/null 2>&1; }
commit() { git -C "$1" -c user.email=t@example.com -c user.name=t commit -qm x >/dev/null 2>&1; }
STOP='{"session_id":"s","stop_hook_active":false}'
STOP_ACTIVE='{"session_id":"s","stop_hook_active":true}'
LATER=203001010000   # a file time after any stamp this test writes

# --- Static contracts ---

assert_true "the check has a shebang" 'head -1 "$CHECK" | grep -q "^#!"'
assert_true "the stamp script has a shebang" 'head -1 "$STAMPER" 2>/dev/null | grep -q "^#!"'
assert_true "the reminder has a shebang" 'head -1 "$REMIND" 2>/dev/null | grep -q "^#!"'
assert_true "the stamp script's --help names write and exits 0" \
	'sh "$STAMPER" --help 2>/dev/null | grep -q "review-stamp.sh write"'
assert_true "the stamp script refuses an unknown argument" '[ -f "$STAMPER" ] && ! sh "$STAMPER" touch >/dev/null 2>&1'
# The stamp and the asked key are per-clone state; committing them would vouch for one machine's
# review, or silence one machine's reminder, on every other.
assert_true ".gitignore ignores the review stamp" \
	'grep -q "^\.claude/\.workspace-review-stamp$" "$ROOT/.gitignore"'
assert_true ".gitignore ignores the reminder's asked key" \
	'grep -q "^\.claude/\.workspace-review-asked$" "$ROOT/.gitignore"'
# The skill has to write the stamp by the script: a touched stamp passes nothing.
assert_true "the workspace-review skill stamps its run with the stamp script" \
	'grep -qF "sh .claude/hooks/review-stamp.sh write" "$ROOT/.claude/skills/workspace-review/SKILL.md" && ! grep -q "touch .claude/.workspace-review-stamp" "$ROOT/.claude/skills/workspace-review/SKILL.md"'
# The stamp script exits 1 and writes nothing outside the repository root or when git fails; a round
# that reports nothing then reads as stamped, and a stamp written by hand vouches for nothing.
assert_true "the workspace-review skill runs the stamp script from the root and reports its failure" \
	'grep -qF "from the repository root" "$ROOT/.claude/skills/workspace-review/SKILL.md" && grep -qF "report its message and that the round is not stamped" "$ROOT/.claude/skills/workspace-review/SKILL.md" && grep -qF "Do not write the stamp by any other means" "$ROOT/.claude/skills/workspace-review/SKILL.md"'
# The check's message sends the agent to a CLAUDE.md section; a renamed heading leaves the pointer
# resolving to nothing.
assert_true "the check's CLAUDE.md citation resolves" \
	'grep -qF "Reviewing a skill: the admissibility rule" "$CHECK" && grep -qF "Reviewing a skill: the admissibility rule" "$ROOT/CLAUDE.md"'

assert_true "CLAUDE.md's CONTRIBUTING citation resolves" \
	'grep -qF "The dev-only check that asks for a review" "$ROOT/CLAUDE.md" && grep -qF "The dev-only check that asks for a review" "$ROOT/CONTRIBUTING.md"'

# Wiring: commit-msg is where the message, and so the waiver, exists; a check that runs without
# `|| exit 1` before the final exec reports and lets the commit through.
assert_true "commit-msg runs the check on the message and stops on its failure" \
	'grep -qE "check-workspace-review\.sh\" --message \"\\\$1\" \|\| exit 1" "$GITHOOKS_DIR/commit-msg"'
# The private-names check is the maintainer's own, outside the repository. Each stub check and the
# local hook log their run, so the log shows what ran and in which order.
lh_repo=$(mktemp -d)
lh_log="$lh_repo/log"
git -C "$lh_repo" init -q
mkdir -p "$lh_repo/.git/local-hooks" "$lh_repo/.claude/hooks"
for c in check-eval-record check-workspace-review; do
	printf '#!/bin/sh\necho %s >>"%s"\n' "$c" "$lh_log" >"$lh_repo/.claude/hooks/$c.sh"
done
for h in pre-commit commit-msg; do
	printf '#!/bin/sh\necho "local $1" >>"%s"\nexit 1\n' "$lh_log" >"$lh_repo/.git/local-hooks/$h"
	chmod +x "$lh_repo/.git/local-hooks/$h"
	: >"$lh_log"
	(cd "$lh_repo" && sh "$GITHOOKS_DIR/$h" msg-file >/dev/null 2>&1)
	lh_rc=$?
	assert_true "$h runs the executable local-hooks/$h first, with its arguments, and stops on its failure" \
		'[ "$lh_rc" -ne 0 ] && [ "$(cat "$lh_log")" = "local msg-file" ]'
	rm "$lh_repo/.git/local-hooks/$h"
	: >"$lh_log"
	(cd "$lh_repo" && sh "$GITHOOKS_DIR/$h" msg-file >/dev/null 2>&1)
	lh_rc=$?
	assert_true "$h without a local hook runs its own checks" \
		'[ "$lh_rc" -eq 0 ] && [ -s "$lh_log" ] && ! grep -q "^local" "$lh_log"'
	assert_true "$h names no private-names check" '! grep -q "private-terms" "$GITHOOKS_DIR/$h"'
done
rm -rf "$lh_repo"
assert_true "CONTRIBUTING tells a clone how to enable the git hooks" \
	'grep -q "core.hooksPath .githooks" "$ROOT/CONTRIBUTING.md"'
# The reminder asks at Stop once per staged content: the key file bounds it, not the turn.
assert_true "settings.json wires the reminder at Stop" \
	'jq -e "[.hooks.Stop[]?.hooks[]?.command] | any(test(\"remind-workspace-review[.]sh\"))" "$CLAUDE_DIR/settings.json" >/dev/null 2>&1'
assert_true "settings.json wires no other Stop hook that asks for a review" \
	'jq -e "[.hooks.Stop[]?.hooks[]?.command | select(test(\"workspace-review\"))] | length == 1" "$CLAUDE_DIR/settings.json" >/dev/null 2>&1'

# --- The stamp and the commit check, against a throwaway repo shaped like this one ---

fixture=$(mktemp -d)
skills="$fixture/plugins/core-workflow/skills"
skill_dir="$skills/demo"
mkdir -p "$skill_dir" "$fixture/.claude"
git -C "$fixture" init -q
printf 'demo\n' > "$skill_dir/SKILL.md"
printf 'other\n' > "$skill_dir/OTHER.md"
printf 'readme\n' > "$fixture/README.md"
stamp="$fixture/.claude/.workspace-review-stamp"
msg="$fixture/msg"

assert_check "nothing staged is quiet" "$fixture" 0
git -C "$fixture" add plugins >/dev/null 2>&1
assert_check "a staged skill file with no stamp at all is refused (unborn branch)" "$fixture" 1

write_stamp "$fixture"
assert_true "the stamp opens with its format line" '[ "$(head -1 "$stamp" 2>/dev/null)" = "workspace-review 1" ]'
assert_true "the stamp names each file by its blob hash and path" \
	'grep -qxF "$(git -C "$fixture" hash-object plugins/core-workflow/skills/demo/SKILL.md)	plugins/core-workflow/skills/demo/SKILL.md" "$stamp"'
assert_true "the stamp lists its paths sorted" '[ -f "$stamp" ] && tail -n +2 "$stamp" | cut -f2- | LC_ALL=C sort -c'
assert_true "the stamp holds nothing outside the skills folder" '[ -f "$stamp" ] && ! grep -q "README.md" "$stamp"'
assert_check "a stamp written by the script passes a commit of exactly that content (unborn branch)" "$fixture" 0
commit "$fixture"

# A hand touch is no review: an empty stamp, or one without its format line, vouches for nothing.
rm -f "$stamp"
printf 'edited\n' >> "$skill_dir/SKILL.md"
git -C "$fixture" add plugins >/dev/null 2>&1
touch "$stamp"
assert_check "a hand-touched empty stamp passes nothing" "$fixture" 1
printf '%s\tplugins/core-workflow/skills/demo/SKILL.md\n' "$(git -C "$fixture" hash-object "$skill_dir/SKILL.md")" > "$stamp"
assert_check "a stamp without its format line passes nothing" "$fixture" 1

write_stamp "$fixture"
assert_check "the staged content the stamp names passes" "$fixture" 0
printf 'after review\n' >> "$skill_dir/SKILL.md"
git -C "$fixture" add plugins >/dev/null 2>&1
assert_check "an edit after the stamp is refused" "$fixture" 1
case "$CHECK_OUT" in
	*"plugins/core-workflow/skills/demo/SKILL.md"*"/workspace-review"*"review: not run"*) pass=$((pass + 1)) ;;
	*) fail=$((fail + 1)); echo "FAIL: the refusal names the file, the review and the waiver line"; echo "  got: $CHECK_OUT" ;;
esac

printf 'subject\n\nreview: not run version stamp only\n' > "$msg"
assert_check "a waiver line with a reason passes" "$fixture" 0 --message "$msg"
printf 'subject\n\nreview: not run — .\n' > "$msg"
assert_check "a waiver with no reason is refused" "$fixture" 1 --message "$msg"
printf 'subject\n\n  review: not run because\n' > "$msg"
assert_check "a waiver that does not open its line is refused" "$fixture" 1 --message "$msg"
assert_check "a missing message file is no waiver" "$fixture" 1 --message "$fixture/none"

# Content, not file time: the same bytes written again after the stamp are what the review read.
git -C "$fixture" reset -q >/dev/null 2>&1
git -C "$fixture" checkout -q -- plugins >/dev/null 2>&1
printf 'edited\nagain\n' > "$skill_dir/SKILL.md"
write_stamp "$fixture"
printf 'edited\nagain\n' > "$skill_dir/SKILL.md"
touch -t "$LATER" "$skill_dir/SKILL.md"
git -C "$fixture" add plugins >/dev/null 2>&1
assert_true "the rewritten file is newer than the stamp" '[ "$skill_dir/SKILL.md" -nt "$stamp" ]'
assert_check "re-writing the same bytes after the stamp still passes" "$fixture" 0
commit "$fixture"

# A part of a reviewed change committed on its own is still reviewed.
printf 'one\n' >> "$skill_dir/SKILL.md"
printf 'two\n' >> "$skill_dir/OTHER.md"
write_stamp "$fixture"
git -C "$fixture" add plugins/core-workflow/skills/demo/OTHER.md >/dev/null 2>&1
assert_check "a subset of the reviewed files staged passes" "$fixture" 0
git -C "$fixture" reset -q --hard >/dev/null 2>&1

# A deletion: the stamp vouches for it only when the review read the tree without the file.
write_stamp "$fixture"
git -C "$fixture" rm -q plugins/core-workflow/skills/demo/OTHER.md >/dev/null 2>&1
assert_check "a staged deletion whose path the stamp still holds is refused" "$fixture" 1
case "$CHECK_OUT" in *"plugins/core-workflow/skills/demo/OTHER.md"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL: the refused deletion is named"; echo "  got: $CHECK_OUT" ;; esac
git -C "$fixture" reset -q --hard >/dev/null 2>&1
rm -f "$skill_dir/OTHER.md"
write_stamp "$fixture"
assert_true "a tracked file deleted from the working tree is not in the stamp" '[ -s "$stamp" ] && ! grep -q "OTHER.md" "$stamp"'
git -C "$fixture" add -A plugins >/dev/null 2>&1
assert_check "a staged deletion with no line in the stamp passes" "$fixture" 0
git -C "$fixture" reset -q --hard >/dev/null 2>&1

# A rename is a deletion plus an addition: the new name needs its own line.
write_stamp "$fixture"
git -C "$fixture" mv plugins/core-workflow/skills/demo/OTHER.md \
	plugins/core-workflow/skills/demo/RENAMED.md >/dev/null 2>&1
assert_check "a staged rename after the stamp is refused" "$fixture" 1
git -C "$fixture" reset -q --hard >/dev/null 2>&1

# A new skill file is in the stamp before anyone stages it, so the review that read it vouches for it.
printf 'new\n' > "$skill_dir/NEW.md"
write_stamp "$fixture"
assert_true "an untracked new skill file is in the stamp" \
	'grep -qxF "$(git -C "$fixture" hash-object "$skill_dir/NEW.md")	plugins/core-workflow/skills/demo/NEW.md" "$stamp"'
assert_true "tracked and untracked paths are sorted as one list" \
	'[ -f "$stamp" ] && tail -n +2 "$stamp" | cut -f2- | LC_ALL=C sort -c'
git -C "$fixture" add plugins >/dev/null 2>&1
assert_check "an untracked file reviewed, then staged, passes" "$fixture" 0
commit "$fixture"

# An ignored file is no part of the change, so the stamp leaves it out.
printf '*.log\n' > "$skills/.gitignore"
printf 'log\n' > "$skill_dir/run.log"
write_stamp "$fixture"
assert_true "an ignored file under the skills is not in the stamp" '[ -s "$stamp" ] && ! grep -q "run.log" "$stamp"'
git -C "$fixture" add plugins >/dev/null 2>&1
commit "$fixture"

# Paths git would C-quote without -z: a mangled path matches no stamp line.
spaced="$skills/de mo"
mkdir -p "$spaced"
printf 'demo\n' > "$spaced/SKILL.md"
printf 'demo\n' > "$skill_dir/we\"ird.md"
write_stamp "$fixture"
git -C "$fixture" add plugins >/dev/null 2>&1
assert_check "paths with a space and a quote, as the stamp names them, pass" "$fixture" 0
printf 'edit\n' >> "$spaced/SKILL.md"
printf 'edit\n' >> "$skill_dir/we\"ird.md"
git -C "$fixture" add plugins >/dev/null 2>&1
assert_check "paths with a space and a quote edited after the stamp are refused" "$fixture" 1
case "$CHECK_OUT" in "workspace-review: 2 staged"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL: both odd paths counted"; echo "  got: $(printf '%s' "$CHECK_OUT" | head -1)" ;; esac
case "$CHECK_OUT" in *"
  plugins/core-workflow/skills/demo/we\"ird.md"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL: the quoted path is reported unmangled"; echo "  got: $CHECK_OUT" ;; esac
git -C "$fixture" reset -q --hard >/dev/null 2>&1

# Git stages a symbolic link as a blob of its link text, whatever the target holds and whether it
# exists, so the stamp hashes a link the same way.
ln -s SKILL.md "$skill_dir/link.md"
write_stamp "$fixture"
git -C "$fixture" add plugins >/dev/null 2>&1
assert_check "a reviewed symbolic link, then staged, passes" "$fixture" 0
rm -f "$skill_dir/link.md"
ln -s OTHER.md "$skill_dir/link.md"
git -C "$fixture" add plugins >/dev/null 2>&1
assert_check "a symbolic link retargeted after the stamp is refused" "$fixture" 1
git -C "$fixture" reset -q --hard >/dev/null 2>&1
ln -s missing.md "$skill_dir/dangling.md"
write_stamp "$fixture"
git -C "$fixture" add plugins >/dev/null 2>&1
assert_check "a reviewed dangling symbolic link, then staged, passes" "$fixture" 0
git -C "$fixture" reset -q --hard >/dev/null 2>&1

printf 'edited\n' >> "$fixture/README.md"
git -C "$fixture" add README.md >/dev/null 2>&1
assert_check "a staged change outside the skills tree is quiet" "$fixture" 0
git -C "$fixture" reset -q --hard >/dev/null 2>&1

# --- The reminder: once per staged content, never once per turn ---

asked="$fixture/.claude/.workspace-review-asked"
printf 'unstaged\n' >> "$skill_dir/SKILL.md"
assert_remind "the reminder is silent with nothing staged under the skills" "$fixture" "$STOP" 0
write_stamp "$fixture"
git -C "$fixture" add plugins >/dev/null 2>&1
assert_remind "the reminder is silent when the stamp covers the index" "$fixture" "$STOP" 0

# Each silent case here runs on content the reminder has not asked about, so it must not consume
# the ask: the call after them still asks.
printf 'unreviewed\n' >> "$skill_dir/SKILL.md"
git -C "$fixture" add plugins >/dev/null 2>&1
assert_remind "the reminder is silent while stop_hook_active is true" "$fixture" "$STOP_ACTIVE" 0
assert_remind "the reminder is silent on empty input" "$fixture" "" 0
assert_remind "the reminder is silent on malformed input" "$fixture" "{not json" 0
assert_remind "the reminder asks for an unreviewed index" "$fixture" "$STOP" 2
first_content=$(mktemp)
cp "$skill_dir/SKILL.md" "$first_content"
case "$REMIND_OUT" in *"/workspace-review"*"not asked again"*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)); echo "FAIL: the ask names the review and says it is asked once"; echo "  got: $REMIND_OUT" ;; esac
assert_true "the ask is at most three sentences" \
	'[ -n "$REMIND_OUT" ] && [ "$(printf "%s\n" "$REMIND_OUT" | grep -o "[.!?]\$" | wc -l)" -le 3 ] && [ "$(printf "%s\n" "$REMIND_OUT" | wc -l)" -le 3 ]'
assert_true "the reminder records the key it asked for" '[ -s "$asked" ]'
assert_remind "the reminder is silent on the second call for the same staged content" "$fixture" "$STOP" 0
printf 'more\n' >> "$skill_dir/SKILL.md"
assert_remind "an unstaged edit is not new staged content" "$fixture" "$STOP" 0
git -C "$fixture" add plugins >/dev/null 2>&1
assert_remind "the reminder asks again after the staged content changes" "$fixture" "$STOP" 2
assert_remind "and is silent again after that ask" "$fixture" "$STOP" 0
# Content A, then B, then A again: two asks in all, since the file keeps every key it asked for.
cp "$first_content" "$skill_dir/SKILL.md"
rm -f "$first_content"
git -C "$fixture" add plugins >/dev/null 2>&1
assert_remind "the reminder is silent when the index returns to content it asked for before" "$fixture" "$STOP" 0
# Past 200 lines the file keeps its newest 100, the key just asked for among them.
awk 'BEGIN { for (i = 1; i <= 200; i++) print "old" i }' > "$asked"
printf 'bounded\n' >> "$skill_dir/SKILL.md"
git -C "$fixture" add plugins >/dev/null 2>&1
assert_remind "the reminder asks for content its full key file does not hold" "$fixture" "$STOP" 2
assert_true "a key file past 200 lines keeps its newest 100" \
	'[ "$(wc -l < "$asked")" -eq 100 ] && ! grep -q -x "old101" "$asked" && grep -q -x "old200" "$asked"'
assert_remind "the reminder is silent on the second call after the file is cut" "$fixture" "$STOP" 0
git -C "$fixture" reset -q >/dev/null 2>&1
git -C "$fixture" checkout -q -- plugins >/dev/null 2>&1
git -C "$fixture" rm -q plugins/core-workflow/skills/demo/OTHER.md >/dev/null 2>&1
assert_remind "a staged deletion the stamp does not cover asks" "$fixture" "$STOP" 2
git -C "$fixture" reset -q --hard >/dev/null 2>&1

# An ask it cannot record would repeat on every turn: with the key file unwritable it prints
# nothing on either stream and does not ask.
printf 'unrecorded\n' >> "$skill_dir/SKILL.md"
git -C "$fixture" add plugins >/dev/null 2>&1
rm -f "$asked"
chmod a-w "$fixture/.claude"
# A user the folder mode does not stop (root) cannot set up this state.
if ! (: > "$fixture/.claude/probe") 2>/dev/null; then
	assert_remind "the reminder is silent when its folder is read-only" "$fixture" "$STOP" 0
fi
chmod u+w "$fixture/.claude"
rm -f "$fixture/.claude/probe"
mkdir "$asked"
assert_remind "the reminder is silent when a directory stands in place of its key file" "$fixture" "$STOP" 0
rmdir "$asked"
git -C "$fixture" reset -q --hard >/dev/null 2>&1
rm -rf "$fixture"

# A git worktree's `.git` is a FILE pointing at the real gitdir — the state a parallel agent branch
# runs in, and the one where a gate failing open is worst: nothing reports it.
wt_main=$(mktemp -d)
mkdir -p "$wt_main/plugins/core-workflow/skills/demo"
git -C "$wt_main" init -q
printf 'demo\n' > "$wt_main/plugins/core-workflow/skills/demo/SKILL.md"
git -C "$wt_main" add -A >/dev/null 2>&1
commit "$wt_main"
wt_copy="$wt_main-worktree"
git -C "$wt_main" worktree add -q -b feat "$wt_copy" >/dev/null 2>&1
if [ -f "$wt_copy/.git" ]; then
	printf 'edited\n' >> "$wt_copy/plugins/core-workflow/skills/demo/SKILL.md"
	git -C "$wt_copy" add -A >/dev/null 2>&1
	assert_check "a worktree checkout is checked like a plain clone" "$wt_copy" 1
	write_stamp "$wt_copy"
	assert_check "a worktree checkout passes with its own stamp" "$wt_copy" 0
fi
git -C "$wt_main" worktree remove --force "$wt_copy" >/dev/null 2>&1
rm -rf "$wt_main" "$wt_copy"

# Not this repo at all: neither hook may speak in someone else's project.
other=$(mktemp -d)
git -C "$other" init -q
assert_check "a project with no plugin skills tree is quiet" "$other" 0
assert_remind "the reminder is silent in a project with no plugin skills tree" "$other" "$STOP" 0
rm -rf "$other"

report_and_exit
