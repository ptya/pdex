#!/bin/sh
# tools/release/publish-forms.sh — dev's issue forms published to main between releases.
#
# What this file pins:
#   * A FORMS CHANGE ON dev ADDS EXACTLY ONE COMMIT TO main, on the old main, naming dev's commit,
#     and every path outside .github/ISSUE_TEMPLATE/ keeps its content and mode.
#   * FORMS REMOVED ON dev ARE REMOVED ON main; FORMS ALREADY EQUAL PUSH NOTHING.
#   * A REMOTE WITHOUT main OR WITHOUT dev IS REFUSED, and a rejected push leaves main unchanged.
#   * A LATER RELEASE ON TOP OF A FORMS COMMIT STILL BUILDS main FROM build-main.sh's OUTPUT.
#   * THE FORMS WORKFLOW HOLDS A READ-ONLY TOKEN, SHARES THE RELEASE CONCURRENCY GROUP AND RUNS
#     dev's COPY OF THE SCRIPT, shown by running its publish step on a branch whose own copy fails.
#   * THE CALLER'S BRANCH, HEAD, INDEX AND WORKING TREE, AND THE REMOTE'S dev, ARE UNCHANGED by any
#     run, and no temporary folder is left behind.
# It no-ops where the tool is absent, as in a consumer's copy of the plugin.
# Run directly: sh hooks/scripts/tests/publish-forms.test.sh

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$TESTS_DIR/../../../../.." && pwd -P)
TOOL="$ROOT/tools/release/publish-forms.sh"
RELEASE="$ROOT/tools/release/publish-main.sh"
BUILD="$ROOT/tools/release/build-main.sh"

if [ ! -f "$TOOL" ]; then
	report_and_exit
	exit $?
fi

record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "${3:-}" ] && echo "  $3"
	fi
}

T=$(mktemp -d "${TMPDIR:-/tmp}/publish-forms-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT HUP INT TERM
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@localhost GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@localhost
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

FORMS=.github/ISSUE_TEMPLATE
R="$T/remote.git"

# ── Fixture: an author clone that pushes dev and tags, and a caller clone that publishes ────────
git init -q --bare "$R"
A="$T/author"
mkdir -p "$A/.claude-plugin" "$A/plugins/pdex/.claude-plugin" "$A/$FORMS" "$A/tools/release"
for f in README.md LICENSE CHANGELOG.md RUNTIME-PROSE.md plugins/pdex/skill.md \
	"$FORMS/bug.yml" "$FORMS/config.yml"; do
	echo "$f" >"$A/$f"
done
echo '{}' >"$A/.claude-plugin/marketplace.json"
printf '#!/bin/sh\n' >"$A/plugins/pdex/run.sh" && chmod +x "$A/plugins/pdex/run.sh"
cp "$BUILD" "$A/tools/release/build-main.sh" && cp "$ROOT/tools/release/CONTRIBUTING-main.md" "$A/tools/release/"

# set_version <version> — writes plugin.json in the author clone.
set_version() {
	printf '{ "name": "pdex", "version": "%s" }\n' "$1" >"$A/plugins/pdex/.claude-plugin/plugin.json"
}
# push_dev <message> — commits everything in the author clone and pushes dev.
push_dev() { git -C "$A" add -A && git -C "$A" commit -qm "$1" && git -C "$A" push -q origin dev; }

set_version 1.0.0
git -C "$A" init -q -b dev && git -C "$A" remote add origin "$R" && push_dev one && git -C "$A" tag v1.0.0
record "fixture: dev is pushed to the remote" $?

P="$T/caller"
git clone -q -b dev "$R" "$P" && git -C "$P" checkout -q -b work
echo dirty >>"$P/README.md" && echo staged >"$P/staged.txt" && git -C "$P" add staged.txt \
	&& echo loose >"$P/untracked.txt"
record "fixture: the caller is on its own branch with a staged change and a dirty working tree" $?
export TMPDIR="$T/tmp" && mkdir "$TMPDIR"

snapshot() {
	printf '%s|%s|%s|%s|%s\n' "$(git -C "$P" symbolic-ref HEAD)" "$(git -C "$P" rev-parse HEAD)" \
		"$(git -C "$P" status --porcelain | tr '\n' ' ')" "$(git -C "$P" diff --cached | cksum)" "$(cat "$P/README.md")"
}

# publish <label> [remote] — runs the tool in the caller; sets out and rc, and checks what it must not touch.
publish() {
	before=$(snapshot)
	dev_before=$(git -C "$R" rev-parse dev)
	out=$(cd "$P" && sh "$TOOL" --remote "${2:-origin}" 2>&1)
	rc=$?
	check "$before" "$(snapshot)" "$1: the caller's branch, HEAD, index and working tree are unchanged"
	check "$dev_before" "$(git -C "$R" rev-parse dev)" "$1: the remote's dev is unchanged"
	check "" "$(ls -A "$TMPDIR")" "$1: no temporary folder is left behind"
}

# outside <rev> — every path outside the forms folder on <rev>, with its mode and blob.
outside() { git -C "$R" ls-tree -r "$1" | grep -v "	$FORMS/"; }

# expect_forms_commit <label> <old main> — main is one commit on <old main> that changed only the forms.
expect_forms_commit() {
	check "$2" "$(git -C "$R" rev-parse main^ 2>/dev/null)" "$1: the forms commit sits on the old main"
	check 1 "$(git -C "$R" rev-list --count "$2..main")" "$1: main gains exactly one commit"
	check "" "$(git -C "$R" diff --name-only "$2" main | grep -v "^$FORMS/")" \
		"$1: the commit changes no path outside $FORMS/"
	check "$(outside "$2")" "$(outside main)" "$1: every path outside $FORMS/ keeps its content and mode"
	msg=$(git -C "$R" log -1 --format=%s main)
	sha=${msg#Update issue forms from dev }
	check "Update issue forms from dev $sha" "$msg" "$1: the message is Update issue forms from dev <sha>"
	check "$(git -C "$R" rev-parse dev)" "$(git -C "$R" rev-parse --verify --quiet "$sha^{commit}")" \
		"$1: the message names dev's commit"
}

# expect_tree <label> <tag> — main's tree on the remote equals build-main.sh's output for <tag>.
expect_tree() {
	rm -rf "$T/src" "$T/want" "$T/have"
	git clone -q -n "$R" "$T/src" && git -C "$T/src" checkout -q "$2" \
		&& sh "$BUILD" --from "$T/src" --out "$T/want" >/dev/null 2>&1
	mkdir "$T/have" && git -C "$R" archive main | tar -x -C "$T/have"
	diff -r "$T/want" "$T/have" >"$T/diff" 2>&1
	record "$1: main's tree equals build-main.sh's output for $2" $? "$(head -5 "$T/diff")"
}

# ── 1. The interface ────────────────────────────────────────────────────────────────────────────
sh -n "$TOOL" 2>/dev/null
record "the tool parses under sh -n" $?
sh "$TOOL" --help >/dev/null 2>&1
check 0 $? "--help exits 0"
sh "$TOOL" --bogus >/dev/null 2>&1
check 1 $? "an unknown argument is a usage error"
sh "$TOOL" >/dev/null 2>&1
check 1 $? "a missing --remote is a usage error"
(cd "$P/plugins" && sh "$TOOL" --remote origin >/dev/null 2>&1)
check 1 $? "a run below the top level of the work tree is refused"

# ── 2. Refusals: a remote without main, a remote without dev ───────────────────────────────────
publish "no main"
check 2 "$rc" "a remote with no main is refused: $out"
check_contains "no main branch" "$out" "the refusal says the remote has no main"
git -C "$R" rev-parse --verify --quiet main >/dev/null
check 1 $? "a refused run pushes no main"

git -C "$A" push -q origin --tags && git -C "$P" fetch -q origin --tags \
	&& (cd "$P" && sh "$RELEASE" --tag v1.0.0 --remote origin) >"$T/rel.log" 2>&1
record "fixture: the first release makes main" $? "$(cat "$T/rel.log")"
released=$(git -C "$R" rev-parse main)

git init -q --bare "$T/nodev.git" && git -C "$R" push -q "$T/nodev.git" main && git -C "$P" remote add nodev "$T/nodev.git"
record "fixture: a second remote holds main and no dev" $?
publish "no dev" nodev
check 2 "$rc" "a remote with no dev is refused: $out"
check_contains "no dev branch" "$out" "the refusal says the remote has no dev"
check "$released" "$(git -C "$T/nodev.git" rev-parse main)" "a remote with no dev keeps its main"

# ── 3. Forms equal on both branches: nothing to publish ─────────────────────────────────────────
publish "forms equal"
check 0 "$rc" "forms equal on dev and main is a success: $out"
check_contains "nothing to publish" "$out" "the run says there is nothing to publish"
check "$released" "$(git -C "$R" rev-parse main)" "forms equal on both branches leave main unchanged"

# ── 4. A forms change on dev: one commit that changes only the forms ────────────────────────────
echo changed >"$A/$FORMS/bug.yml" && echo new >"$A/$FORMS/change.yml"
echo dev-only >"$A/plugins/pdex/skill.md" && echo later >"$A/README.md" && push_dev forms
publish "forms changed"
check 0 "$rc" "a forms change publishes: $out"
expect_forms_commit "forms changed" "$released"
check "$(git -C "$R" rev-parse "dev:$FORMS")" "$(git -C "$R" rev-parse "main:$FORMS" 2>/dev/null)" \
	"main's forms equal dev's"
check "README.md" "$(git -C "$R" show main:README.md)" "a dev change outside the forms stays off main"
check "100755" "$(git -C "$R" ls-tree main plugins/pdex/run.sh | cut -d' ' -f1)" \
	"an executable file stays executable on main"
first=$(git -C "$R" rev-parse main)

publish "second run"
check 0 "$rc" "a second run succeeds: $out"
check_contains "nothing to publish" "$out" "a second run has nothing to publish"
check "$first" "$(git -C "$R" rev-parse main)" "a second run leaves main unchanged"

# ── 5. A rejected push: main stays ──────────────────────────────────────────────────────────────
echo again >"$A/$FORMS/bug.yml" && push_dev again
printf '#!/bin/sh\nexit 1\n' >"$R/hooks/pre-receive" && chmod +x "$R/hooks/pre-receive"
publish "push rejected"
check 4 "$rc" "a rejected push exits 4: $out"
check "$first" "$(git -C "$R" rev-parse main)" "a rejected push leaves main unchanged"
rm "$R/hooks/pre-receive"

# ── 6. Forms removed on dev: removed on main ────────────────────────────────────────────────────
git -C "$A" rm -rq "$FORMS" && git -C "$A" commit -qm drop && git -C "$A" push -q origin dev
publish "forms removed"
check 0 "$rc" "a forms removal publishes: $out"
expect_forms_commit "forms removed" "$first"
check "" "$(git -C "$R" ls-tree -r --name-only main -- "$FORMS")" "forms removed on dev are removed on main"
removed=$(git -C "$R" rev-parse main)

# ── 7. A release on top of a forms commit ───────────────────────────────────────────────────────
mkdir -p "$A/$FORMS" && echo back >"$A/$FORMS/bug.yml" && push_dev back
publish "forms back"
check 0 "$rc" "forms added back publish: $out"
expect_forms_commit "forms back" "$removed"
forms=$(git -C "$R" rev-parse main)

set_version 1.1.0 && push_dev two && git -C "$A" tag v1.1.0 && git -C "$A" push -q origin --tags \
	&& git -C "$P" fetch -q origin --tags
out=$(cd "$P" && sh "$RELEASE" --tag v1.1.0 --remote origin 2>&1)
check 0 $? "a release on top of a forms commit succeeds: $out"
check "$forms" "$(git -C "$R" rev-parse main^)" "the release sits on the forms commit"
expect_tree "release after forms" v1.1.0

# ── 8. The forms workflow ───────────────────────────────────────────────────────────────────────
WF="$ROOT/.github/workflows/forms.yml"
grep -q '^  contents: read$' "$WF"
record "the forms workflow's token is contents: read" $?
! grep -q 'contents: write' "$WF"
record "the forms workflow grants no contents: write" $?
# GitHub cancels a pending run when another joins its group, so a forms run must never share the
# group of a release that waits for approval.
wf_group=$(grep '^concurrency:' "$WF")
[ -n "$wf_group" ] && [ "$wf_group" != "$(grep '^concurrency:' "$ROOT/.github/workflows/release.yml")" ]
record "the forms workflow has its own concurrency group, not the release workflow's" $? "$wf_group"
for path in "$FORMS/**" .github/workflows/forms.yml tools/release/publish-forms.sh; do
	grep -qF "      - '$path'" "$WF"
	record "the forms workflow runs on a push that touches $path" $?
done
! grep -q 'workflow_dispatch' "$WF"
record "the forms workflow offers no manual run: GitHub reads that trigger from main, which lacks it" $?
grep -q 'publish-forms.sh" --remote origin' "$ROOT/.github/workflows/release.yml"
record "the release workflow publishes dev's forms after the release" $?

# The publish step runs on a checkout of a branch whose own copy of the script fails.
echo dispatched >"$A/$FORMS/bug.yml" && push_dev dispatched
git -C "$A" checkout -q -b side && printf '#!/bin/sh\n: >"%s/marker"\nexit 1\n' "$T" >"$A/tools/release/publish-forms.sh" \
	&& git -C "$A" add -A && git -C "$A" commit -qm poison && git -C "$A" push -q origin side && git -C "$A" checkout -q dev
C="$T/ci"
git clone -q -b side "$R" "$C"
record "fixture: a checkout of a branch whose own script fails" $?
cp "$TOOL" "$A/tools/release/" && push_dev tool
sed -n '/^      - name: publish$/,$p' "$WF" | sed -n '/^        run: |$/,$p' | sed '1d; s/^          //' >"$T/step.sh"
[ -s "$T/step.sh" ]
record "the forms workflow has a publish step with a run block" $?
mkdir "$T/runner"
before=$(git -C "$R" rev-parse main)
out=$(cd "$C" && RUNNER_TEMP="$T/runner" sh -e "$T/step.sh" 2>&1)
check 0 $? "the workflow's publish step publishes: $out"
[ ! -e "$T/marker" ]
record "the workflow's publish step runs dev's copy of the script" $?
expect_forms_commit "workflow publish step" "$before"

require_min_assertions 89
report_and_exit
