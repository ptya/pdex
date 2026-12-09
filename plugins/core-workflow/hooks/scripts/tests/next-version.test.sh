#!/bin/sh
# tools/release/next-version.sh — the next version computed from the changes since the last tag.
#
# What this file pins:
#   * MINOR WHEN A FILE init RENDERS CHANGED SINCE THE TAG, ELSE PATCH, with the two exemptions
#     (a configVersion-only schema edit, slot wording without formatVersion); each decision is
#     mutation-tested against a broken copy of the script.
#   * --minor FORCES AT LEAST A MINOR, --version SETS A GREATER VERSION, compared number by number.
#   * --write CHANGES EXACTLY FOUR FILES, one line each, and commits and tags nothing; the ESLint
#     rule's VERSION is a fifth only when the rule's installed copy changed since the tag.
#   * THE PRINTED COMMIT CARRIES THE WAIVER LINES the repository's commit checks accept.
#   * A MISSING, MISPLACED OR EMPTY "## Unreleased" IS REFUSED, and so is a moved version.
# It no-ops where the tool is absent, as in a consumer's copy of the plugin.
# Run directly: sh hooks/scripts/tests/next-version.test.sh

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$TESTS_DIR/../../../../.." && pwd -P)
TOOL="$ROOT/tools/release/next-version.sh"

if [ ! -f "$TOOL" ]; then
	report_and_exit
	exit $?
fi

T=$(mktemp -d "${TMPDIR:-/tmp}/next-version-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT HUP INT TERM
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@localhost GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@localhost
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

OUT=""
RC=0
# run <repo> <tool> [args...] — sets OUT (stdout and stderr) and RC.
run() {
	repo=$1; tool=$2; shift 2
	OUT=$(cd "$repo" && sh "$tool" "$@" 2>&1) && RC=0 || RC=$?
}
first_line() { printf '%s\n' "$OUT" | sed -n 1p; }

# ── --help and usage ──────────────────────────────────────────────────────────────────────────
OUT=$(sh "$TOOL" --help 2>&1) && RC=0 || RC=$?
check "0 Usage:" "$RC $(printf '%s\n' "$OUT" | sed -n 1p)" "--help exits 0 and prints the usage first"
check_contains "Exit codes:" "$OUT" "--help documents the exit codes"
OUT=$(sh "$TOOL" --bogus 2>&1) && RC=0 || RC=$?
check 1 "$RC" "an unknown argument is a usage error"

# ── Fixture: a repository shaped like this one, released as v0.5.0 ────────────────────────────
R="$T/repo"
P="$R/plugins/core-workflow"
mkdir -p "$P/.claude-plugin" "$P/skills/init/stacks" "$P/skills/init/references/slots" "$P/hooks" \
	"$P/skills/review" "$P/skills/personal-setup/references" "$P/tools/eslint" "$R/.claude"
git -C "$R" init -q
printf '{\n\t"name": "core-workflow",\n\t"version": "0.5.0"\n}\n' >"$P/.claude-plugin/plugin.json"
printf '```json\n{\n\t"configVersion": "0.5.0",\n\t"runner": ""\n}\n```\n- a note about runner\n' \
	>"$P/skills/init/references/config-schema.md"
printf '{\n\t"configVersion": "0.3.0",\n\t"runner": ""\n}\n' >"$R/.claude/workflow.config.json"
printf -- '---\npaths: ["src/**"]\n---\n- [ ] a rule\n' >"$P/skills/init/stacks/demo.md"
printf '## Workflow\n\ntext\n' >"$P/skills/init/references/claude-md-sections.md"
printf 'block template\n' >"$P/skills/init/references/workflow-block.md"
printf '{ "hooks": {} }\n' >"$P/hooks/hooks.json"
printf 'imprint\n' >"$P/skills/personal-setup/references/imprint.md"
printf 'formatVersion: 1\n\nTemplate wording.\n' >"$P/skills/init/references/slots/demo.md"
printf 'skill body\n' >"$P/skills/review/SKILL.md"
printf "const VERSION = '0.4.0';\n// why: a note\nexport const a = 1;\n" >"$P/tools/eslint/agentic-comments.mjs"
printf '# Changelog\n\nIntro.\n\n## Unreleased\n\n## 0.5.0\n\nOld notes.\n' >"$R/CHANGELOG.md"
git -C "$R" add -A && git -C "$R" commit -qm release && git -C "$R" tag v0.5.0
release=$(git -C "$R" rev-parse HEAD)

# change <message> <file> — appends a line to a fixture file and commits it.
change() { printf '%s\n' "$1" >>"$R/$2" && git -C "$R" add -A && git -C "$R" commit -qm "$1"; }
# edit <sed-expr> <file> — edits a fixture file in place and commits it.
edit() { sed "$1" "$R/$2" >"$T/edit" && cat "$T/edit" >"$R/$2" && git -C "$R" add -A && git -C "$R" commit -qm edit; }
# back — returns the fixture to the release commit, with one Unreleased line.
back() {
	git -C "$R" reset -q --hard "$release" && git -C "$R" clean -qfd
	awk '{ print } /^## Unreleased$/ { print ""; print "- a change" }' "$R/CHANGELOG.md" >"$T/cl"
	cat "$T/cl" >"$R/CHANGELOG.md" && git -C "$R" commit -qam notes
}

# ── The digit ─────────────────────────────────────────────────────────────────────────────────
back
run "$R" "$TOOL"
check "0 0.5.1" "$RC $(first_line)" "a changelog-only change since the tag is a patch"
check_contains "since v0.5.0" "$OUT" "the reason names the tag compared with"

back; change 'more' plugins/core-workflow/skills/review/SKILL.md
run "$R" "$TOOL"
check "0 0.5.1" "$RC $(first_line)" "a skill-only change is a patch"

back; change '- [ ] another rule' plugins/core-workflow/skills/init/stacks/demo.md
run "$R" "$TOOL"
check "0 0.6.0" "$RC $(first_line)" "a stack pack change is a minor"
check_contains "plugins/core-workflow/skills/init/stacks/demo.md" "$OUT" "the reason names the rendered file"

for f in skills/init/references/claude-md-sections.md skills/init/references/workflow-block.md \
	hooks/hooks.json skills/personal-setup/references/imprint.md; do
	back; change 'more' "plugins/core-workflow/$f"
	run "$R" "$TOOL"
	check "0 0.6.0" "$RC $(first_line)" "a change to $f is a minor"
done

back; printf 'new\n' >"$P/skills/init/stacks/newpack.md" && git -C "$R" add -A && git -C "$R" commit -qm new
run "$R" "$TOOL"
check "0 0.6.0" "$RC $(first_line)" "a new stack pack file is a minor"

back; edit 's/"configVersion": "0.5.0"/"configVersion": "0.5.9"/' plugins/core-workflow/skills/init/references/config-schema.md
run "$R" "$TOOL"
check "0 0.5.1" "$RC $(first_line)" "a configVersion-only schema edit is a patch"
back; edit 's/"runner": ""/"runner": "pnpm"/' plugins/core-workflow/skills/init/references/config-schema.md
run "$R" "$TOOL"
check "0 0.6.0" "$RC $(first_line)" "a schema default change is a minor"
back; change '- another note' plugins/core-workflow/skills/init/references/config-schema.md
run "$R" "$TOOL"
check "0 0.6.0" "$RC $(first_line)" "a schema edit made of list items counts"

back; change 'Reworded.' plugins/core-workflow/skills/init/references/slots/demo.md
run "$R" "$TOOL"
check "0 0.5.1" "$RC $(first_line)" "slot template wording is a patch"
back; edit 's/formatVersion: 1/formatVersion: 2/' plugins/core-workflow/skills/init/references/slots/demo.md
run "$R" "$TOOL"
check "0 0.6.0" "$RC $(first_line)" "a slot formatVersion change is a minor"

# A rendered change reverted before the release is no change.
back; change 'tmp' plugins/core-workflow/skills/init/stacks/demo.md
git -C "$R" revert --no-edit HEAD >/dev/null
run "$R" "$TOOL"
check "0 0.5.1" "$RC $(first_line)" "a rendered change reverted since the tag is a patch"

# An uncommitted change is not part of the release.
back; printf 'x\n' >>"$P/skills/init/stacks/demo.md"
run "$R" "$TOOL"
check "0 0.5.1" "$RC $(first_line)" "an uncommitted rendered change does not count"

# ── --since and --major ───────────────────────────────────────────────────────────────────────
back; change '- [ ] another rule' plugins/core-workflow/skills/init/stacks/demo.md
mid=$(git -C "$R" rev-parse HEAD)
change 'more' plugins/core-workflow/skills/review/SKILL.md
run "$R" "$TOOL" --since "$mid"
check "0 0.5.1" "$RC $(first_line)" "--since compares with the given commit"
run "$R" "$TOOL" --since nope
check 2 "$RC" "--since an unknown ref is refused"
run "$R" "$TOOL" --major
check 2 "$RC" "--major before 1.0.0 is refused"

# ── --minor and --version ─────────────────────────────────────────────────────────────────────
back
run "$R" "$TOOL" --minor
check "0 0.6.0" "$RC $(first_line)" "--minor makes a changelog-only change a minor"
check_contains "asked with --minor" "$OUT" "the reason names --minor"
back; change '- [ ] another rule' plugins/core-workflow/skills/init/stacks/demo.md
run "$R" "$TOOL" --minor
check "0 0.6.0" "$RC $(first_line)" "--minor on a change that is a minor already stays one minor"
run "$R" "$TOOL" --version 1.0.0
check "0 1.0.0" "$RC $(first_line)" "--version 1.0.0 gives 1.0.0"
check_contains "set with --version" "$OUT" "the reason names --version"
run "$R" "$TOOL" --version 0.10.0
check "0 0.10.0" "$RC $(first_line)" "--version compares number by number: 0.10.0 is greater than 0.5.0"
run "$R" "$TOOL" --version 0.5.0
check 2 "$RC" "--version equal to the current version is refused"
run "$R" "$TOOL" --version 0.4.9
check 2 "$RC" "--version below the current version is refused"
run "$R" "$TOOL" --version 1.0
check 1 "$RC" "--version that is not x.y.z is a usage error"
run "$R" "$TOOL" --version 01.0.0
check 1 "$RC" "--version with a leading zero is a usage error"
run "$R" "$TOOL" --version 1.0.0 --minor
check 1 "$RC" "--version with --minor is a usage error"
run "$R" "$TOOL" --major --version 1.0.0
check 1 "$RC" "--version with --major is a usage error"

# ── Refusals ──────────────────────────────────────────────────────────────────────────────────
back; edit 's/"version": "0.5.0"/"version": "0.5.1"/' plugins/core-workflow/.claude-plugin/plugin.json
run "$R" "$TOOL"
check 2 "$RC" "a plugin.json version that moved since the tag is refused"

git -C "$R" reset -q --hard "$release"
run "$R" "$TOOL"
check 2 "$RC" "an empty ## Unreleased is refused"
check_contains "empty" "$OUT" "the refusal says the section is empty"
edit '/^## Unreleased$/d' CHANGELOG.md
run "$R" "$TOOL"
check 2 "$RC" "a missing ## Unreleased is refused"
back; edit 's/^## Unreleased$/## Pending/' CHANGELOG.md
run "$R" "$TOOL"
check 2 "$RC" "a first heading other than ## Unreleased is refused"

# ── --write ───────────────────────────────────────────────────────────────────────────────────
back; change '- [ ] another rule' plugins/core-workflow/skills/init/stacks/demo.md
head_before=$(git -C "$R" rev-parse HEAD)
run "$R" "$TOOL"
check "" "$(git -C "$R" status --porcelain)" "without --write nothing is written"

run "$R" "$TOOL" --write
check "0 0.6.0" "$RC $(first_line)" "--write prints the version it wrote"
check "$(printf '%s\n' .claude/workflow.config.json CHANGELOG.md plugins/core-workflow/.claude-plugin/plugin.json \
	plugins/core-workflow/skills/init/references/config-schema.md)" \
	"$(git -C "$R" diff --name-only | LC_ALL=C sort)" "--write changes exactly the four files"
check "1 1 1 1 1 1 1 1" "$(git -C "$R" diff --numstat | awk '{ printf "%s%s %s", sep, $1, $2; sep = " " }')" \
	"--write changes one line in each"
check 0.6.0 "$(jq -r .version "$P/.claude-plugin/plugin.json")" "plugin.json holds the new version"
check 0.6.0 "$(jq -r .configVersion "$R/.claude/workflow.config.json")" "the repository's config holds it"
grep -q '"configVersion": "0.6.0"' "$P/skills/init/references/config-schema.md"
check 0 $? "the schema example holds it"
check "## 0.6.0" "$(sed -n '/^## /{p;q;}' "$R/CHANGELOG.md")" "the Unreleased heading became the version"
grep -q '^## Unreleased' "$R/CHANGELOG.md"
check 1 $? "no ## Unreleased heading is left"
check "$head_before" "$(git -C "$R" rev-parse HEAD)" "--write commits nothing"
check "v0.5.0" "$(git -C "$R" tag)" "--write tags nothing"

check "const VERSION = '0.4.0';" "$(sed -n 1p "$P/tools/eslint/agentic-comments.mjs")" \
	"--write leaves the ESLint rule's VERSION when the rule did not change"

back
run "$R" "$TOOL" --version 1.0.0 --write
check "0 1.0.0 1.0.0" "$RC $(first_line) $(jq -r .version "$P/.claude-plugin/plugin.json")" "--version with --write writes that version"

back; printf 'x\n' >>"$P/skills/review/SKILL.md"
run "$R" "$TOOL" --write
check 2 "$RC" "--write on a work tree with uncommitted tracked changes is refused"
check " M plugins/core-workflow/skills/review/SKILL.md" "$(git -C "$R" status --porcelain)" \
	"a refused --write leaves the files as they were"

# ── The ESLint rule's VERSION ─────────────────────────────────────────────────────────────────
back; edit 's/a = 1/a = 2/' plugins/core-workflow/tools/eslint/agentic-comments.mjs
run "$R" "$TOOL"
check_contains "sets its VERSION to 0.5.1" "$OUT" "a changed rule copy: the print says its VERSION moves"
run "$R" "$TOOL" --write
check "const VERSION = '0.5.1';" "$(sed -n 1p "$P/tools/eslint/agentic-comments.mjs")" \
	"--write sets a changed rule's VERSION to the new version"
check 5 "$(git -C "$R" diff --name-only | wc -l | tr -d ' ')" "--write on a changed rule changes five files"
back; edit 's#// why: a note#// why: another note#' plugins/core-workflow/tools/eslint/agentic-comments.mjs
run "$R" "$TOOL" --write
check "const VERSION = '0.4.0';" "$(sed -n 1p "$P/tools/eslint/agentic-comments.mjs")" \
	"a comment-only rule change moves no VERSION: install-rule.sh writes the copy without comments"
check "" "$(printf '%s\n' "$OUT" | grep 'ESLint rule')" "a comment-only rule change: the print names no rule stamp"

# ── The next steps ────────────────────────────────────────────────────────────────────────────
back; change '- [ ] another rule' plugins/core-workflow/skills/init/stacks/demo.md
run "$R" "$TOOL" --since v0.5.0 --minor
check_contains "  tools/release/next-version.sh --since v0.5.0 --minor --write" "$OUT" \
	"without --write the next steps start with the same run plus --write"
# waiver <review|eval>: the waiver line inside the printed commit command in OUT.
waiver() { printf '%s\n' "$OUT" | sed -n "s/.* -m '\\($1: not run[^']*\\)'.*/\\1/p"; }
review_line=$(waiver review)
eval_line=$(waiver eval)
check 1 "$([ -n "$review_line" ] && [ -n "$eval_line" ] && echo 1)" "the printed commit carries a review and an eval waiver line"
commit_cmd=$(printf '%s\n' "$OUT" | sed -n 's/^  \(git commit .*\)$/\1/p')
run "$R" "$TOOL" --write
printf 'core-workflow 0.6.0\n\n%s\n\n%s\n' "$review_line" "$eval_line" >"$T/msg"
# The repository's own commit checks, dev-only, against the release commit's staged files plus a
# skill edit with no eval record: each must refuse without the message and pass with it.
CHECKS="$ROOT/.claude/hooks"
if [ -f "$CHECKS/check-workspace-review.sh" ] && [ -f "$CHECKS/check-eval-record.sh" ]; then
	printf 'x\n' >>"$P/skills/review/SKILL.md"
	mkdir -p "$R/evals/cases"
	git -C "$R" add -A
	(CLAUDE_PROJECT_DIR=$R sh "$CHECKS/check-workspace-review.sh" >/dev/null 2>&1)
	check 1 $? "fixture: the review check refuses the release commit without its message"
	(CLAUDE_PROJECT_DIR=$R sh "$CHECKS/check-workspace-review.sh" --message "$T/msg" >/dev/null 2>&1)
	check 0 $? "the printed review line passes the review check"
	(CLAUDE_PROJECT_DIR=$R sh "$CHECKS/check-eval-record.sh" --staged >/dev/null 2>&1)
	check 1 $? "fixture: the eval check refuses a skill edit without its message"
	(CLAUDE_PROJECT_DIR=$R sh "$CHECKS/check-eval-record.sh" --staged --message "$T/msg" >/dev/null 2>&1)
	check 0 $? "the printed eval line passes the eval check"
	git -C "$R" reset -q
	git -C "$R" checkout -q -- plugins/core-workflow/skills/review/SKILL.md
	rm -rf "$R/evals"
else
	echo "skipped: the printed waiver lines against the commit checks: no $CHECKS"
fi
(cd "$R" && eval "$commit_cmd") >/dev/null 2>&1
check "core-workflow 0.6.0|$review_line|$eval_line|" "$(git -C "$R" log -1 --format=%B | grep . | tr '\n' '|')" \
	"the printed commit command commits the stamps with those lines"
check "" "$(git -C "$R" status --porcelain --untracked-files=no)" "the printed commit command commits every stamped file"

# ── No release tag yet ────────────────────────────────────────────────────────────────────────
N="$T/untagged"
mkdir -p "$N/plugins/core-workflow/.claude-plugin" "$N/plugins/core-workflow/skills/review"
git -C "$N" init -q
git -C "$R" show "$release:plugins/core-workflow/.claude-plugin/plugin.json" >"$N/plugins/core-workflow/.claude-plugin/plugin.json"
printf 'skill body\n' >"$N/plugins/core-workflow/skills/review/SKILL.md"
printf '# Changelog\n\n## Unreleased\n\n- first\n' >"$N/CHANGELOG.md"
git -C "$N" add -A && git -C "$N" commit -qm first
run "$N" "$TOOL"
check "0 0.5.1" "$RC $(first_line)" "no tag yet: the whole history counts, and nothing rendered is a patch"
check_contains "no v* tag" "$OUT" "the reason says there is no tag"
git -C "$R" tag -d v0.5.0 >/dev/null
back
run "$R" "$TOOL"
check "0 0.6.0" "$RC $(first_line)" "no tag yet: a rendered file anywhere in the history is a minor"

# ── At and after 1.0.0 ────────────────────────────────────────────────────────────────────────
edit 's/"version": "0.5.0"/"version": "1.2.3"/' plugins/core-workflow/.claude-plugin/plugin.json
git -C "$R" tag v1.2.3
change '- more' CHANGELOG.md
run "$R" "$TOOL" --major
check "0 2.0.0" "$RC $(first_line)" "--major at 1.2.3 gives 2.0.0"
run "$R" "$TOOL"
check "0 1.2.4" "$RC $(first_line)" "after 1.0.0 an unrendered change is still a patch"
run "$R" "$TOOL" --minor
check "0 1.3.0" "$RC $(first_line)" "--minor at 1.2.3 gives 1.3.0"

# ── Mutations: each broken copy must change a decision the cases above pin ────────────────────
git -C "$R" tag -d v1.2.3 >/dev/null
git -C "$R" tag v0.5.0 "$release"
# mutant <sed-expr> — writes a broken copy of the tool and checks the edit took.
mutant() {
	sed "$1" "$TOOL" >"$T/mutant.sh"
	cmp -s "$TOOL" "$T/mutant.sh" && { fail=$((fail + 1)); echo "FAIL: mutation '$1' changed nothing"; }
}
back; change '- [ ] another rule' plugins/core-workflow/skills/init/stacks/demo.md
mutant 's/^elif \[ -n "\$hits" \]; then$/elif false; then/'
run "$R" "$T/mutant.sh"
check "0 0.5.1" "$RC $(first_line)" "mutation: ignoring the rendered hits turns the pack minor into a patch"
mutant 's#^rendered="\$plugin/skills/init/stacks/|$#rendered="$plugin/skills/none/|#'
run "$R" "$T/mutant.sh"
check "0 0.5.1" "$RC $(first_line)" "mutation: dropping the stacks entry turns the pack minor into a patch"
back; edit 's/"configVersion": "0.5.0"/"configVersion": "0.5.9"/' plugins/core-workflow/skills/init/references/config-schema.md
mutant 's/config-schema.md|!configVersion$/config-schema.md|/'
run "$R" "$T/mutant.sh"
check "0 0.6.0" "$RC $(first_line)" "mutation: without the configVersion exemption the stamp edit is a minor"
back; change 'Reworded.' plugins/core-workflow/skills/init/references/slots/demo.md
mutant 's/slots\/|formatVersion"$/slots\/|"/'
run "$R" "$T/mutant.sh"
check "0 0.6.0" "$RC $(first_line)" "mutation: without the formatVersion filter slot wording is a minor"
back
mutant 's/n == 1 \&\& NF/n == 1/'
git -C "$R" reset -q --hard "$release"
run "$R" "$T/mutant.sh"
check 0 "$RC" "mutation: without the emptiness test an empty ## Unreleased passes"

back
mutant 's/--minor) MINOR=1 ;;/--minor) ;;/'
run "$R" "$T/mutant.sh" --minor
check "0 0.5.1" "$RC $(first_line)" "mutation: ignoring --minor turns its minor into a patch"
mutant 's/version_gt "\$SET" "\$current" ||/true ||/'
run "$R" "$T/mutant.sh" --version 0.5.0
check "0 0.5.0" "$RC $(first_line)" "mutation: without the comparison an equal --version passes"
back; edit 's#// why: a note#// why: another note#' plugins/core-workflow/tools/eslint/agentic-comments.mjs
mutant "s/'moves == 1 || \$1 != skip'/1/"
run "$R" "$T/mutant.sh" --write
check "const VERSION = '0.5.1';" "$(sed -n 1p "$P/tools/eslint/agentic-comments.mjs")" \
	"mutation: stamping the rule always moves its VERSION on a comment-only change"
back; edit 's/a = 1/a = 2/' plugins/core-workflow/tools/eslint/agentic-comments.mjs
mutant '/^\$rule|/d; s/^\(CHANGELOG.md|.*\)$/\1"/'
run "$R" "$T/mutant.sh" --write
check "const VERSION = '0.4.0';" "$(sed -n 1p "$P/tools/eslint/agentic-comments.mjs")" \
	"mutation: without the rule's stamps line a changed rule keeps its VERSION"
back
mutant "s/ -m 'review: not run[^']*'//"
run "$R" "$T/mutant.sh"
check "" "$(waiver review)" "mutation: a commit command without the review waiver gives no review line"

require_min_assertions 80
report_and_exit
