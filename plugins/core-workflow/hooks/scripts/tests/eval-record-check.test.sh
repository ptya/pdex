#!/bin/sh
# The dev-only check behind CONTRIBUTING's "Run it before you believe it", tested here because
# run-all.sh is the one command that gets run; it no-ops in a consumer, where the script is absent.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$TESTS_DIR/../../../../.." && pwd)
CHECK="$ROOT/.claude/hooks/check-eval-record.sh"

if [ ! -f "$CHECK" ]; then
	report_and_exit
	exit $?
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/eval-record-check-test.XXXXXX") || exit 1
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

ok() { if [ "$1" -eq 0 ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: $2"; fi; }

CHECK_ERR=""
ENR=""
CHECK_LC=""

# run_check <expected-exit> <description> <repo-dir> [check args…] — EVAL_NOT_RUN is $ENR, stderr
# lands in CHECK_ERR; a non-empty $CHECK_LC is passed as LC_ALL.
run_check() {
	expected=$1 description=$2 repo=$3
	shift 3
	CHECK_ERR=$(env ${CHECK_LC:+"LC_ALL=$CHECK_LC"} CLAUDE_PROJECT_DIR="$repo" EVAL_NOT_RUN="$ENR" sh "$CHECK" "$@" 2>&1 >/dev/null)
	rc=$?
	if [ "$rc" = "$expected" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $description"
		echo "  expected exit $expected, got $rc"
		[ -n "$CHECK_ERR" ] && echo "  stderr:   $CHECK_ERR"
	fi
}

# --- Wiring ---

[ -x "$CHECK" ]; ok $? "the check script is executable (chmod 755)"
head -1 "$CHECK" | grep -q '^#!'; ok $? "the check script has a shebang"
grep -q 'check-eval-record\.sh.*--staged --message' "$ROOT/.githooks/commit-msg"
ok $? ".githooks/commit-msg runs the check with --staged --message"
grep -q 'check-eval-record\.sh.*--staged --notice' "$ROOT/.githooks/pre-commit"
ok $? ".githooks/pre-commit runs the check with --staged --notice"
awk '/^## Run it before you believe it/ { on = 1; next } /^## / { on = 0 } on' "$ROOT/CONTRIBUTING.md" | grep -q 'eval: not run'
ok $? "CONTRIBUTING's \"Run it before you believe it\" names the eval: not run message line"
grep -qF '## Run it before you believe it' "$ROOT/CONTRIBUTING.md"
ok $? "the CONTRIBUTING section the check's message cites exists"
grep -n 'sh -c' "$CHECK" >/dev/null
check 1 "$?" "the check never hands a string to sh -c"

# --- Behavior, against a throwaway repo shaped like this one; the space in its path is deliberate ---

R="$WORK/repo one"
P="$R/plugins/core-workflow"
mkdir -p "$P/skills/alpha/references" "$P/skills/init/references" "$P/skills/beta" "$P/commands" "$P/hooks" "$R/evals/results"
git -C "$R" init -q

commit_all() {
	git -C "$R" add -A >/dev/null 2>&1
	git -C "$R" -c user.email=t@example.com -c user.name=t commit -qm "$1" >/dev/null 2>&1
}
reset_tree() { git -C "$R" reset -q --hard >/dev/null 2>&1; git -C "$R" clean -qfd >/dev/null 2>&1; }
stage() { git -C "$R" add -A >/dev/null 2>&1; }
add_case() { mkdir -p "$R/evals/cases/$1"; printf '{ "prompt": "p", "skill": "%s" }\n' "$2" >"$R/evals/cases/$1/case.json"; }
# record <case> <file-basename> — a results record as evals/run.sh writes it.
record() { printf '# %s — 2026-11-10\n\n- **Repo:** abc1234\n' "$1" >"$R/evals/results/$2.md"; }
edit_alpha() { printf 'edited\n' >>"$P/skills/alpha/references/notes file.md"; }

printf 'alpha\n' >"$P/skills/alpha/SKILL.md"
printf 'notes\n' >"$P/skills/alpha/references/notes file.md"
printf 'beta\n' >"$P/skills/beta/SKILL.md"
printf 'gamma\n' >"$P/commands/gamma.md"
printf '  "configVersion": "0.1.0",\n  "other": 1\n' >"$P/skills/init/references/config-schema.md"
printf 'hook\n' >"$P/hooks/x.sh"
printf 'readme\n' >"$R/README.md"
add_case alpha-case alpha
add_case beta-case beta
record alpha-case 2026-01-01-alpha-case

stage
run_check 0 "staged: the first commit, with skill files staged and no HEAD, is quiet" "$R" --staged
commit_all init

run_check 0 "a clean tree is quiet" "$R"

edit_alpha
record alpha-case 2026-11-10-alpha-case
stage
run_check 0 "staged: a skill change with a staged record of a case of that skill passes" "$R" --staged
printf '# beta-case — 2026-11-10\n' >"$R/evals/results/2026-11-10-alpha-case.md"
run_check 0 "staged: the record is read from the index, not the working tree" "$R" --staged
reset_tree

edit_alpha
stage
run_check 1 "staged: a skill change with no record fails" "$R" --staged
check_contains "alpha" "$CHECK_ERR" "…and the message names the skill"
check_contains "sh evals/run.sh alpha-case" "$CHECK_ERR" "…and names the run that would make its record"
check_contains "eval: not run <reason>" "$CHECK_ERR" "…and names the commit-message line"
check_contains "Run it before you believe it" "$CHECK_ERR" "…and cites CONTRIBUTING's section"

msg="$WORK/msg"
printf 'Fix a typo in alpha\n\neval: not run - a typo fix changes no instruction\n' >"$msg"
run_check 0 "staged: an eval: not run line with a reason passes" "$R" --staged --message "$msg"
printf 'Fix a typo in alpha\n\neval: not run\n' >"$msg"
run_check 1 "staged: eval: not run with nothing after it fails" "$R" --staged --message "$msg"
printf 'Fix a typo in alpha\n\neval: not run: \n' >"$msg"
run_check 1 "staged: eval: not run with only a separator after it fails" "$R" --staged --message "$msg"
printf 'Fix a typo in alpha\n\nSee eval: not run - a reason, mid-line\n' >"$msg"
run_check 1 "staged: eval: not run that does not open its line fails" "$R" --staged --message "$msg"
printf 'Fix a typo in alpha\n\neval: not run typo in caf\351\n' >"$msg"
CHECK_LC=en_US.UTF-8
run_check 0 "staged: a waiver reason holding a non-UTF-8 byte passes under a UTF-8 locale" "$R" --staged --message "$msg"
CHECK_LC=""
reset_tree

edit_alpha
record beta-case 2026-11-10-beta-case
stage
run_check 1 "staged: a record of a case of another skill fails" "$R" --staged
reset_tree

edit_alpha
printf '# alpha-case\n' >"$R/evals/results/2026-11-10-alpha-case.md"
stage
run_check 1 "staged: a record whose first line lacks the date fails" "$R" --staged
reset_tree

edit_alpha
printf 'a later note\n' >>"$R/evals/results/2026-01-01-alpha-case.md"
stage
run_check 0 "staged: a modified record counts" "$R" --staged
reset_tree

edit_alpha
git -C "$R" rm -q "$R/evals/results/2026-01-01-alpha-case.md"
stage
run_check 1 "staged: a deleted record does not count" "$R" --staged
reset_tree

git -C "$R" rm -q "$P/skills/alpha/references/notes file.md"
run_check 1 "staged: a deleted skill file needs a record too" "$R" --staged
reset_tree

sed 's/0\.1\.0/0.1.1/' "$P/skills/init/references/config-schema.md" >"$WORK/cs" && cat "$WORK/cs" >"$P/skills/init/references/config-schema.md"
stage
run_check 0 "staged: a configVersion-only edit of config-schema.md needs no record" "$R" --staged
run_check 0 "tree: a configVersion-only edit of config-schema.md needs no record" "$R"
sed 's/"other": 1/"other": 2/' "$P/skills/init/references/config-schema.md" >"$WORK/cs" && cat "$WORK/cs" >"$P/skills/init/references/config-schema.md"
stage
run_check 1 "staged: config-schema.md with another changed line needs a record" "$R" --staged
check_contains "init" "$CHECK_ERR" "…and the message names init"
reset_tree

printf 'more\n' >>"$P/hooks/x.sh"
printf 'more\n' >>"$R/README.md"
stage
run_check 0 "staged: a change outside skills/ passes" "$R" --staged
reset_tree

printf 'more\n' >>"$P/commands/gamma.md"
stage
run_check 0 "staged: a change under commands/ with no record passes" "$R" --staged
reset_tree

edit_alpha
stage
record alpha-case 2026-11-10-alpha-case
run_check 1 "staged: a record in the working tree but not staged fails" "$R" --staged
reset_tree

edit_alpha
printf 'more\n' >>"$P/skills/beta/SKILL.md"
record alpha-case 2026-11-10-alpha-case
stage
run_check 1 "staged: two skills changed and one record fails" "$R" --staged
check_contains "beta" "$CHECK_ERR" "…and the message names the uncovered skill"
check_absent "alpha" "$CHECK_ERR" "…and not the covered one"
reset_tree

edit_alpha
record alpha-case 2026-11-10-alpha-case
run_check 0 "tree: an untracked record counts" "$R"
reset_tree

edit_alpha
run_check 1 "tree: a skill change with no record fails" "$R"
ENR=1
run_check 0 "tree: with EVAL_NOT_RUN set, it passes" "$R"
check_contains "eval: not run" "$CHECK_ERR" "…and reminds that the commit message must carry the eval: not run line"
stage
run_check 1 "--staged ignores EVAL_NOT_RUN" "$R" --staged
ENR=""
CHECK_LC=""
run_check 0 "--notice: a skill change with no record exits 0" "$R" --staged --notice
check_contains "alpha" "$CHECK_ERR" "…and prints the failure text"
check_contains "eval: not run <reason>" "$CHECK_ERR" "…the remedies included"
reset_tree

rm -rf "$R/evals/cases"
edit_alpha
commit_all "no cases"
edit_alpha
run_check 0 "a repo with no evals/cases/ is quiet" "$R"

# --- The live check: this tree, right now, with the caller's EVAL_NOT_RUN ---
# This makes the rule hold for a clone that never ran `git config core.hooksPath .githooks`.
ENR=${EVAL_NOT_RUN:-}
run_check 0 "THIS tree's skill changes carry an eval record (or EVAL_NOT_RUN is set)" "$ROOT"

require_min_assertions 46
report_and_exit
