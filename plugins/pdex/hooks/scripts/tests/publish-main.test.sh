#!/bin/sh
# tools/release/publish-main.sh — a version tag of dev published as one commit on main.
#
# What this file pins:
#   * THE FIRST RELEASE IS ONE ROOT COMMIT whose tree is build-main.sh's output; THE NEXT ADDS
#     EXACTLY ONE COMMIT on top of it.
#   * A TAG NOT ON dev AND A TAG WHOSE VERSION DIFFERS FROM plugin.json ARE REFUSED, and main stays.
#   * A VERSION NOT GREATER THAN main's, BY NUMERIC X.Y.Z ORDER, IS REFUSED, and so is a tag or a
#     main version not in X.Y.Z form.
#   * THE build-main.sh BESIDE THE TOOL BUILDS THE TAG, never the tag's own copy.
#   * THE RELEASE WORKFLOW HOLDS A READ-ONLY TOKEN AND RUNS dev's COPY OF THE RELEASE SCRIPTS, shown by
#     running its publish step on a checkout of a tag whose own scripts fail.
#   * THE CALLER'S BRANCH, HEAD AND WORKING TREE, AND THE REMOTE'S dev, ARE UNCHANGED by any run,
#     and no temporary folder or worktree is left behind.
# It no-ops where the tool is absent, as in a consumer's copy of the plugin.
# Run directly: sh hooks/scripts/tests/publish-main.test.sh

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$TESTS_DIR/../../../../.." && pwd -P)
TOOL="$ROOT/tools/release/publish-main.sh"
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

T=$(mktemp -d "${TMPDIR:-/tmp}/publish-main-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT HUP INT TERM
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@localhost GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@localhost
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

# ── Fixture: an author clone that pushes dev and tags, and a caller clone that publishes ────────
git init -q --bare "$T/remote.git"
A="$T/author"
mkdir -p "$A/.claude-plugin" "$A/plugins/pdex/.claude-plugin" "$A/plugins/pdex/tests" \
	"$A/tools/release"
for f in README.md LICENSE CHANGELOG.md RUNTIME-PROSE.md CLAUDE.md plugins/pdex/tests/x \
	plugins/pdex/skill.md; do
	echo "$f" >"$A/$f"
done
echo '{}' >"$A/.claude-plugin/marketplace.json"
printf '#!/bin/sh\n' >"$A/plugins/pdex/run.sh" && chmod +x "$A/plugins/pdex/run.sh"
cp "$BUILD" "$A/tools/release/build-main.sh" && cp "$ROOT/tools/release/CONTRIBUTING-main.md" "$A/tools/release/"

# set_version <version> — writes plugin.json in the author clone.
set_version() {
	printf '{ "name": "pdex", "version": "%s" }\n' "$1" >"$A/plugins/pdex/.claude-plugin/plugin.json"
}
# commit_tag <message> <tag> — commits the author clone and tags the commit.
commit_tag() {
	git -C "$A" add -A && git -C "$A" commit -qm "$1" && git -C "$A" tag "$2"
}

# A tracked file that an ignore rule in the tree matches must still reach main.
echo '*.log' >"$A/plugins/pdex/.gitignore" && echo kept >"$A/plugins/pdex/kept.log"
set_version 1.0.0
git -C "$A" init -q -b dev && git -C "$A" add -f plugins/pdex/kept.log && commit_tag one v1.0.0
git -C "$A" remote add origin "$T/remote.git" && git -C "$A" push -q origin dev
record "fixture: dev is pushed to the remote" $?

P="$T/caller"
git clone -q -b dev "$T/remote.git" "$P" && git -C "$P" checkout -q -b work
echo dirty >>"$P/README.md" && echo loose >"$P/untracked.txt"
record "fixture: the caller is on its own branch with a dirty working tree" $?
export TMPDIR="$T/tmp" && mkdir "$TMPDIR"

# fetch_tags — the caller gets the author's tags, as a checkout with full history does.
fetch_tags() { git -C "$A" push -q origin --tags && git -C "$P" fetch -q origin --tags; }

snapshot() {
	printf '%s|%s|%s|%s|%s\n' "$(git -C "$P" symbolic-ref HEAD)" "$(git -C "$P" rev-parse HEAD)" \
		"$(git -C "$P" status --porcelain | tr '\n' ' ')" "$(cat "$P/README.md")" "$(git -C "$P" worktree list | wc -l | tr -d ' ')"
}

# publish <label> <tag> — runs the tool in the caller; sets out and rc, and checks what it must not touch.
publish() {
	before=$(snapshot)
	dev_before=$(git -C "$T/remote.git" rev-parse dev)
	out=$(cd "$P" && sh "$TOOL" --tag "$2" --remote origin 2>&1)
	rc=$?
	check "$before" "$(snapshot)" "$1: the caller's branch, HEAD, working tree and worktrees are unchanged"
	check "$dev_before" "$(git -C "$T/remote.git" rev-parse dev)" "$1: the remote's dev is unchanged"
	check "" "$(ls -A "$TMPDIR")" "$1: no temporary folder is left behind"
}

# expect_tree <label> <tag> — main's tree on the remote equals build-main.sh's output for <tag>.
expect_tree() {
	rm -rf "$T/src" "$T/want" "$T/have"
	git clone -q -n "$T/remote.git" "$T/src" && git -C "$T/src" checkout -q "$2" \
		&& sh "$BUILD" --from "$T/src" --out "$T/want" >/dev/null 2>&1
	mkdir "$T/have" && git -C "$T/remote.git" archive main | tar -x -C "$T/have"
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
sh "$TOOL" --tag v1.0.0 >/dev/null 2>&1
check 1 $? "a missing --remote is a usage error"
(cd "$P/plugins" && sh "$TOOL" --tag v1.0.0 --remote origin >/dev/null 2>&1)
check 1 $? "a run below the top level of the work tree is refused"

# ── 2. The first release: one root commit ───────────────────────────────────────────────────────
fetch_tags
publish "first release" v1.0.0
check 0 "$rc" "the first release succeeds: $out"
check 1 "$(git -C "$T/remote.git" rev-list --count main 2>/dev/null)" "the first release makes main one commit"
check "" "$(git -C "$T/remote.git" rev-list --parents -n 1 main 2>/dev/null | cut -s -d' ' -f2)" \
	"the first release is a root commit"
check "Release v1.0.0" "$(git -C "$T/remote.git" log -1 --format=%s main 2>/dev/null)" "the message is Release <tag>"
expect_tree "first release" v1.0.0
check "" "$(git -C "$T/remote.git" ls-tree -r --name-only main | grep -e '/tests/')" "main holds no tests folder"
check "100755" "$(git -C "$T/remote.git" ls-tree main plugins/pdex/run.sh | cut -d' ' -f1)" \
	"an executable file stays executable on main"
check "kept" "$(git -C "$T/remote.git" show main:plugins/pdex/kept.log 2>/dev/null)" \
	"a tracked file an ignore rule matches reaches main"
first=$(git -C "$T/remote.git" rev-parse main)

# ── 3. The next release: exactly one commit on top ─────────────────────────────────────────────
echo changed >"$A/plugins/pdex/skill.md" && set_version 1.1.0 && commit_tag two v1.1.0
git -C "$A" push -q origin dev && fetch_tags
publish "second release" v1.1.0
check 0 "$rc" "the second release succeeds: $out"
check 2 "$(git -C "$T/remote.git" rev-list --count main)" "the second release adds exactly one commit"
check "$first" "$(git -C "$T/remote.git" rev-parse main^)" "the second release sits on the first"
expect_tree "second release" v1.1.0
second=$(git -C "$T/remote.git" rev-parse main)

# ── 4. Refusals: main stays where it was ────────────────────────────────────────────────────────
git -C "$A" checkout -q -b side && echo side >"$A/plugins/pdex/skill.md" && set_version 1.2.0 \
	&& commit_tag side v1.2.0 && git -C "$A" checkout -q dev && fetch_tags
publish "tag not on dev" v1.2.0
check 2 "$rc" "a tag not on the remote's dev is refused: $out"
check_contains "not on origin/dev" "$out" "the refusal says the tag is not on dev"
check "$second" "$(git -C "$T/remote.git" rev-parse main)" "a tag not on dev leaves main unchanged"

set_version 1.3.0 && commit_tag three v1.4.0 && git -C "$A" push -q origin dev && fetch_tags
publish "version differs" v1.4.0
check 2 "$rc" "a tag whose version differs from plugin.json is refused: $out"
check_contains "does not match plugin.json" "$out" "the refusal names the version mismatch"
check "$second" "$(git -C "$T/remote.git" rev-parse main)" "a version mismatch leaves main unchanged"

publish "no such tag" v9.9.9
check 2 "$rc" "a tag that does not exist is refused"

# ── 5. Version order against main ───────────────────────────────────────────────────────────────
publish "same version again" v1.1.0
check 2 "$rc" "a tag equal to main's version is refused: $out"
check_contains "not greater than" "$out" "the refusal names the version order"
check "$second" "$(git -C "$T/remote.git" rev-parse main)" "an equal version leaves main unchanged"

publish "lower version" v1.0.0
check 2 "$rc" "a tag lower than main's version is refused: $out"
check "$second" "$(git -C "$T/remote.git" rev-parse main)" "a lower version leaves main unchanged"

set_version 1.10.0 && commit_tag ten v1.10.0 && git -C "$A" push -q origin dev && fetch_tags
publish "two-digit minor" v1.10.0
check 0 "$rc" "a greater version releases: $out"
ten=$(git -C "$T/remote.git" rev-parse main)

set_version 1.9.0 && commit_tag nine v1.9.0 && git -C "$A" push -q origin dev && fetch_tags
publish "lower by number, higher by string" v1.9.0
check 2 "$rc" "1.9.0 after 1.10.0 is refused, though it sorts higher as a string: $out"
check "$ten" "$(git -C "$T/remote.git" rev-parse main)" "a numerically lower version leaves main unchanged"

set_version 1.11 && commit_tag short v1.11 && git -C "$A" push -q origin dev && fetch_tags
publish "tag not X.Y.Z" v1.11
check 2 "$rc" "a tag not in X.Y.Z form is refused: $out"
check "$ten" "$(git -C "$T/remote.git" rev-parse main)" "a tag not in X.Y.Z form leaves main unchanged"

set_version 1.10.1 && commit_tag patch v1.10.1 && git -C "$A" push -q origin dev && fetch_tags
publish "one patch above" v1.10.1
check 0 "$rc" "a tag one patch above main's version releases: $out"
check "$ten" "$(git -C "$T/remote.git" rev-parse main^)" "the patch release sits on the previous one"
expect_tree "one patch above" v1.10.1

# ── 6. The build-main.sh beside the tool builds the tag ─────────────────────────────────────────
# poison <file> — a release script that leaves a marker and fails.
poison() { printf '#!/bin/sh\n: >"%s/marker"\nexit 1\n' "$T" >"$1"; }
poison "$A/tools/release/build-main.sh" && poison "$A/tools/release/publish-main.sh"
set_version 1.10.2 && commit_tag poisoned v1.10.2 && git -C "$A" push -q origin dev && fetch_tags
publish "the tag's own build-main.sh fails" v1.10.2
check 0 "$rc" "a tag whose own build-main.sh fails still releases: $out"
[ ! -e "$T/marker" ]
record "the tag's own build-main.sh never runs" $?
expect_tree "the tag's own build-main.sh fails" v1.10.2

# ── 7. The release workflow ─────────────────────────────────────────────────────────────────────
WF="$ROOT/.github/workflows/release.yml"
grep -q '^  contents: read$' "$WF"
record "the release workflow's token is contents: read" $?
! grep -q 'contents: write' "$WF"
record "the release workflow grants no contents: write" $?
check_contains 'origin/dev' "$(cat "$WF")" "the release workflow takes the release scripts from origin/dev"

# The publish step runs on a checkout that fetched only the tag; the tag holds failing scripts.
set_version 1.10.3 && commit_tag dry v1.10.3
cp "$TOOL" "$BUILD" "$A/tools/release/" && git -C "$A" add -A && git -C "$A" commit -qm restore \
	&& git -C "$A" push -q origin dev && fetch_tags
C="$T/ci"
git init -q "$C" && git -C "$C" remote add origin "$T/remote.git" \
	&& git -C "$C" fetch -q origin "+refs/tags/v1.10.3:refs/tags/v1.10.3" && git -C "$C" checkout -q --detach v1.10.3
record "fixture: a checkout of the tag alone" $?
# The publish step alone: from its name to the next step or the end of the file.
awk '/^      - /{on=0} /^      - name: publish$/{on=1} on' "$WF" | sed -n '/^        run: |$/,$p' | sed '1d; s/^          //' >"$T/step.sh"
[ -s "$T/step.sh" ]
record "the release workflow has a publish step with a run block" $?
mkdir "$T/runner"
out=$(cd "$C" && RUNNER_TEMP="$T/runner" GITHUB_REF_NAME=v1.10.3 sh -e "$T/step.sh" 2>&1)
check 0 $? "the workflow's publish step releases the tag: $out"
[ ! -e "$T/marker" ]
record "the workflow's publish step runs none of the tag's release scripts" $?
check "Release v1.10.3" "$(git -C "$T/remote.git" log -1 --format=%s main)" "the workflow's publish step pushed the tag's release"
expect_tree "workflow publish step" v1.10.3

# ── 8. A main version not in X.Y.Z form ─────────────────────────────────────────────────────────
git -C "$A" fetch -q origin main && git -C "$A" checkout -q -b onmain origin/main \
	&& printf '{ "version": "1.10" }\n' >"$A/plugins/pdex/.claude-plugin/plugin.json" \
	&& git -C "$A" commit -qam odd && git -C "$A" push -q origin onmain:main && git -C "$A" checkout -q dev
record "fixture: main's plugin.json holds a version not in X.Y.Z form" $?
odd=$(git -C "$T/remote.git" rev-parse main)
set_version 1.10.4 && commit_tag four v1.10.4 && git -C "$A" push -q origin dev && fetch_tags
publish "main's version not X.Y.Z" v1.10.4
check 2 "$rc" "a main version not in X.Y.Z form is refused: $out"
check "$odd" "$(git -C "$T/remote.git" rev-parse main)" "a main version not in X.Y.Z form leaves main unchanged"

require_min_assertions 93
report_and_exit
