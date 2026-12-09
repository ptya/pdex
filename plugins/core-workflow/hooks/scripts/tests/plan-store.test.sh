#!/bin/sh
# skills/init/scripts/plan-store.sh — creates and reports the plan store under the home folder.
#
# What this file pins, and why each class is here:
#   * NOTHING IN THE PROJECT. `apply` writes nothing inside the project root, whatever sits there;
#     asserted by a full listing of the root before and after, not only on the exit code.
#   * INSPECT WRITES NOTHING. Not even the store root.
#   * A NO-OP DOES NOT WRITE. A second `apply` prints present twice, the README keeps its bytes and
#     mtime, and a sentinel file inside the store survives.
#   * A REFUSAL WRITES NOTHING. Every wrong-kind path exits 5 before the first write.
#   * ONE STORE PER KEY. A linked worktree shares the main checkout's store; a subdirectory root has
#     its own; every character outside [A-Za-z0-9] becomes `-`; resolve-config.sh names the same folder.
#   * THE HOME FOLDER ALONE places the store: CLAUDE_CONFIG_DIR changes nothing.
#
# Harness pitfall: a command substitution earlier in an argument list than the `$?` being recorded
# resets `$?` to 0. Statuses are captured into PS_STATUS by `run`, never re-read later.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGIN=$(cd "$TESTS_DIR/../../.." && pwd)   # plugins/core-workflow
SCRIPT="$PLUGIN/skills/init/scripts/plan-store.sh"
RESOLVE="$PLUGIN/skills/init/scripts/resolve-config.sh"

T=$(mktemp -d "${TMPDIR:-/tmp}/plan-store-test.XXXXXX") || exit 1
trap 'rm -rf "$T"' EXIT HUP INT TERM
# A TMPDIR ending in `/` would otherwise put `//` into every expected path.
T=$(cd "$T" && pwd -P)
# HOME and CLAUDE_CONFIG_DIR point into the temp dir so no assertion can reach the real home; git
# ignores the user's and the system's configuration so neither can change a verdict.
CLAUDE_CONFIG_DIR="$T/config" HOME="$T/home"
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export CLAUDE_CONFIG_DIR HOME GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
mkdir -p "$T/home"
SR="$T/home/.claude-core-workflow"

PS_OUT=""
PS_ERR=""
PS_ALL=""
PS_STATUS=0
capture() {
	PS_OUT=$(cat "$T/.stdout")
	PS_ERR=$(cat "$T/.stderr")
	PS_ALL="$PS_OUT
$PS_ERR"
}
run() {
	sh "$SCRIPT" "$@" >"$T/.stdout" 2>"$T/.stderr"
	PS_STATUS=$?
	capture
}
# run_home <home> <args…> — HOME set to <home> for this run only.
run_home() {
	rh_home=$1
	shift
	HOME=$rh_home sh "$SCRIPT" "$@" >"$T/.stdout" 2>"$T/.stderr"
	PS_STATUS=$?
	capture
}

record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "$3" ] && echo "  $3"
	fi
}

expect_exit() {
	check "$2" "$PS_STATUS" "$1 (exit code; output: $PS_ALL)"
}

expect_out() {
	check "$2" "$PS_OUT" "$1"
}

# expect_line <label> <exact-line> — the line is on stdout, whole.
expect_line() {
	if printf '%s\n' "$PS_OUT" | grep -qxF -- "$2"; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		echo "  expected stdout line: $2"
		echo "  stdout: $PS_OUT"
	fi
}

# expect_one_err_line <label> <needle> — stderr is exactly one line and holds the needle.
expect_one_err_line() {
	check "1" "$(printf '%s\n' "$PS_ERR" | grep -c .)" "$1: one stderr line (got: $PS_ERR)"
	check_contains "$2" "$PS_ERR" "$1: the stderr line names $2"
}

# key_of <physical-dir> — the store key the script must derive for that identity path.
key_of() { printf '%s' "$1" | LC_ALL=C tr -c 'A-Za-z0-9' '-'; }

# git_project <dir> — a git repository with one commit (a linked worktree needs a HEAD).
git_project() {
	mkdir -p "$1"
	git -C "$1" init -q
	git -C "$1" -c user.email=t@example.com -c user.name=t commit -q --allow-empty -m init
}

physical() { (cd "$1" && pwd -P); }

# tree_of <dir> — every entry below <dir>: kind, path, and a link's target or a file's checksum.
tree_of() {
	(cd "$1" && find . -print | LC_ALL=C sort | while IFS= read -r p; do
		if [ -L "$p" ]; then
			printf 'L %s -> %s\n' "$p" "$(readlink "$p")"
		elif [ -d "$p" ]; then
			printf 'D %s\n' "$p"
		else
			printf 'F %s %s\n' "$p" "$(cksum <"$p")"
		fi
	done)
}

entries() { ls -A "$1" | LC_ALL=C sort; }

store_of() { printf '%s\n' "$PS_OUT" | sed -n 's/^store: //p'; }

README_WANT="$T/readme.want"
printf '%s\n' '# Plan store' '' \
	'Plan documents kept out of git, one folder per repository: `<repository key>/tasks/`. The' \
	'core-workflow plugin for Claude Code writes them here for a repository whose workflow config' \
	'records `docs.tasks` as `uncommitted`. A repository key is the repository'"'"'s path with every' \
	'character outside letters and digits replaced by a dash.' '' \
	'Deleting a folder deletes that repository'"'"'s plans. Nothing else is stored here.' >"$README_WANT"

# ── --help is the contract ─────────────────────────────────────────────────────────────
run --help
expect_exit "--help exits 0" 0
for k in 'store_root:' 'store:' 'store_present:' 'key_source:' 'store_path:' 'readme:' 'HOME' 'README.md'; do
	check_contains "$k" "$PS_OUT" "--help names $k"
done
check_absent "--door" "$PS_OUT" "--help does not name --door"
check_absent "CLAUDE_CONFIG_DIR" "$PS_OUT" "--help does not name CLAUDE_CONFIG_DIR"
check_contains "Exit | Meaning" "$PS_OUT" "--help carries an Exit | Meaning list"
for c in 0 2 3 5; do
	printf '%s\n' "$PS_OUT" | grep -q "^  $c "
	record "--help lists exit code $c in its Exit | Meaning list" $?
done
for c in 4 6; do
	! printf '%s\n' "$PS_OUT" | grep -q "^  $c "
	record "--help does not list exit code $c" $?
done
check "" "$PS_ERR" "--help writes nothing to stderr"

# ── usage errors exit 2 and write nothing ──────────────────────────────────────────────
GP="$T/gp"
git_project "$GP"
GP_BEFORE=$(tree_of "$GP")
run
expect_exit "no subcommand is a usage error" 2
check_contains "Usage:" "$PS_ERR" "…and the usage goes to stderr"
run bogus --project-root "$GP"
expect_exit "an unknown subcommand is a usage error" 2
run inspect apply --project-root "$GP"
expect_exit "a second subcommand is a usage error" 2
run apply
expect_exit "apply without --project-root is a usage error" 2
run inspect
expect_exit "inspect without --project-root is a usage error" 2
run apply --project-root
expect_exit "--project-root missing its value is a usage error" 2
run apply --project-root "$GP" --nope
expect_exit "an unknown flag is a usage error" 2
run apply --project-root "$GP" --door x
expect_exit "--door x is a usage error" 2
check_contains "unknown option: --door" "$PS_ERR" "…as an unknown option"
check "$GP_BEFORE" "$(tree_of "$GP")" "…and no usage error changed the project root"
check_no_side_effect "$SR" "…and no usage error created the store root"

# ── a missing root exits 3 ─────────────────────────────────────────────────────────────
run inspect --project-root "$T/does-not-exist"
expect_exit "inspect on a missing root exits 3" 3
check_contains "does-not-exist" "$PS_ERR" "…and the message names the path"
run apply --project-root "$GP/.git/HEAD"
expect_exit "apply on a file root exits 3" 3
check_no_side_effect "$SR" "…and created no store root"

# ── inspect reports and writes nothing ─────────────────────────────────────────────────
P1="$T/p1"
git_project "$P1"
P1P=$(physical "$P1")
S1="$SR/$(key_of "$P1P")/tasks"
P1_BEFORE=$(tree_of "$P1")
run inspect --project-root "$P1"
expect_exit "inspect on a fresh git project exits 0" 0
expect_out "…prints the four lines in order" "store_root: $SR
store: $S1
store_present: no
key_source: git-common-dir"
check "" "$PS_ERR" "…and nothing on stderr"
check_no_side_effect "$SR" "…and creates nothing, not even the store root"
check "$P1_BEFORE" "$(tree_of "$P1")" "…and changes nothing in the project root"

# ── apply creates the store and the README; a second apply changes nothing ─────────────
run apply --project-root "$P1"
expect_exit "apply on a fresh project exits 0" 0
expect_out "…prints the four lines in order" "store_root: $SR
store_path: $S1
store: created
readme: created"
[ -d "$S1" ]
record "…the store directory exists" $? "$S1 missing"
cmp -s "$README_WANT" "$SR/README.md"
record "…the README holds the exact text" $? "got: $(cat "$SR/README.md" 2>&1)"
check "$(key_of "$P1P")
README.md" "$(entries "$SR")" "…and the store root holds the README and that one key"
run inspect --project-root "$P1"
expect_line "inspect after apply reports the store present" "store_present: yes"

printf 's' >"$S1/sentinel"
touch -t 200001010000 "$SR/README.md"
touch -t 200001010001 "$T/ref2"
run apply --project-root "$P1"
expect_exit "a second apply exits 0" 0
expect_out "…prints present twice" "store_root: $SR
store_path: $S1
store: present
readme: present"
cmp -s "$README_WANT" "$SR/README.md"
record "…the README is byte-identical" $? "README changed"
[ -z "$(find "$SR/README.md" -newer "$T/ref2")" ]
record "…and its mtime is unchanged" $? "README was rewritten"
[ -e "$S1/sentinel" ]
record "…and a sentinel inside the store survives" $? "sentinel gone"

# An existing README with other content is never rewritten.
H3="$T/home3"
mkdir -p "$H3/.claude-core-workflow"
printf 'mine\nno final newline' >"$H3/.claude-core-workflow/README.md"
cp "$H3/.claude-core-workflow/README.md" "$T/readme3.before"
run_home "$H3" apply --project-root "$P1"
expect_exit "apply over a README with other content exits 0" 0
expect_line "…reports it present" "readme: present"
expect_line "…and still creates the store" "store: created"
cmp -s "$T/readme3.before" "$H3/.claude-core-workflow/README.md"
record "…and the README is byte-identical" $? "got: $(cat "$H3/.claude-core-workflow/README.md")"

# ── nothing inside the project root changes ────────────────────────────────────────────
P4="$T/p4"
git_project "$P4"
printf 'node_modules\n' >"$P4/.gitignore"
touch -t 200001010000 "$P4/.gitignore"
touch -t 200001010001 "$T/ref4"
P4_BEFORE=$(tree_of "$P4")
run apply --project-root "$P4"
expect_exit "apply in a repository with a .gitignore exits 0" 0
check "$P4_BEFORE" "$(tree_of "$P4")" "…and the root's full listing is unchanged"
check_no_side_effect "$P4/.claude" "…and no .claude appears"
check "node_modules" "$(cat "$P4/.gitignore")" "…and .gitignore keeps its bytes"
[ -z "$(find "$P4/.gitignore" -newer "$T/ref4")" ]
record "…and its mtime" $? ".gitignore was rewritten"

P4N="$T/p4n"
git_project "$P4N"
P4N_BEFORE=$(tree_of "$P4N")
run apply --project-root "$P4N"
expect_exit "apply in a repository with neither .gitignore nor .claude exits 0" 0
check "$P4N_BEFORE" "$(tree_of "$P4N")" "…and the root's full listing is unchanged"
check_no_side_effect "$P4N/.gitignore" "…and no .gitignore appears"
check_no_side_effect "$P4N/.claude" "…and no .claude appears"

P4D="$T/p4d"
mkdir -p "$P4D"
printf 'x\n' >"$P4D/file"
P4D_BEFORE=$(tree_of "$P4D")
run apply --project-root "$P4D"
expect_exit "apply in a plain folder with neither exits 0" 0
check "$P4D_BEFORE" "$(tree_of "$P4D")" "…and the root's full listing is unchanged"
check_no_side_effect "$P4D/.gitignore" "…and no .gitignore appears"
check_no_side_effect "$P4D/.claude" "…and no .claude appears"

# ── whatever sits at .claude/plans is left as it is ───────────────────────────────────
mkdir -p "$T/elsewhere"
for kind in directory file link dangling; do
	P5="$T/p5-$kind"
	git_project "$P5"
	mkdir -p "$P5/.claude"
	case "$kind" in
		directory) mkdir "$P5/.claude/plans"; printf 'my plan\n' >"$P5/.claude/plans/a.md" ;;
		file) printf 'x' >"$P5/.claude/plans" ;;
		link) ln -s "$T/elsewhere" "$P5/.claude/plans" ;;
		dangling) ln -s "$T/no-such-target" "$P5/.claude/plans" ;;
	esac
	P5_BEFORE=$(tree_of "$P5")
	run apply --project-root "$P5"
	expect_exit "apply with a $kind at .claude/plans exits 0" 0
	check "$P5_BEFORE" "$(tree_of "$P5")" "…and the $kind and the rest of the root are untouched"
	check_no_side_effect "$P5/.gitignore" "…and no .gitignore appears beside the $kind"
done
[ -z "$(ls "$T/elsewhere")" ]
record "nothing was written through the link at .claude/plans" $? "got: $(ls "$T/elsewhere")"
check_no_side_effect "$T/no-such-target" "nothing was created at the dangling link's target"

# ── a linked worktree shares the store of the main checkout ───────────────────────────
H6="$T/home6"
mkdir -p "$H6"
P6="$T/p6"
git_project "$P6"
P6P=$(physical "$P6")
git -C "$P6" worktree add -q -b wt6 "$T/wt6"
K6=$(key_of "$P6P")
S6="$H6/.claude-core-workflow/$K6/tasks"
run_home "$H6" inspect --project-root "$P6"
check "$S6" "$(store_of)" "the main checkout's store is keyed by its own path"
run_home "$H6" inspect --project-root "$T/wt6"
check "$S6" "$(store_of)" "a linked worktree reports the same store as the main checkout"
expect_line "…keyed through the git common dir" "key_source: git-common-dir"
WT6_BEFORE=$(tree_of "$T/wt6")
run_home "$H6" apply --project-root "$T/wt6"
expect_exit "apply in the worktree exits 0" 0
expect_line "…creates the shared store" "store: created"
check "$K6
README.md" "$(entries "$H6/.claude-core-workflow")" "…the store root holds that one key folder"
[ -d "$S6" ]
record "…and the store is that folder" $? "$S6 missing"
check "$WT6_BEFORE" "$(tree_of "$T/wt6")" "…and the worktree's root is untouched"
run_home "$H6" apply --project-root "$P6"
expect_line "the main checkout then finds the store present" "store: present"

# ── keys ──────────────────────────────────────────────────────────────────────────────
P7="$T/p7"
git_project "$P7"
mkdir -p "$P7/app" "$P7/other"
P7P=$(physical "$P7")
run inspect --project-root "$P7/app"
store7app=$(store_of)
run inspect --project-root "$P7/other"
store7other=$(store_of)
run inspect --project-root "$P7"
store7top=$(store_of)
[ "$store7app" != "$store7other" ] && [ "$store7app" != "$store7top" ]
record "two projects in one repository get separate stores" $? "app=$store7app other=$store7other top=$store7top"
check "$SR/$(key_of "$P7P/app")/tasks" "$store7app" "…keyed by the repository top plus the path below it"
git -C "$P7" worktree add -q -b wt7 "$T/p7-wt" 2>/dev/null
mkdir -p "$T/p7-wt/app"
run inspect --project-root "$T/p7-wt/app"
check "$store7app" "$(store_of)" "a worktree's subdirectory root shares the main checkout's store for it"

P7K="$T/my.proj_x y"
mkdir -p "$P7K"
run inspect --project-root "$P7K"
expect_line "a root that is not a repository is keyed by itself" "key_source: project-root"
key7=$(store_of)
key7=${key7#"$SR/"}
key7=${key7%/tasks}
check "$(key_of "$(physical "$P7K")")" "$key7" "the key replaces every non-alphanumeric with -"
case "$key7" in
	*[!A-Za-z0-9-]*) record "the key holds only [A-Za-z0-9-]" 1 "$key7" ;;
	*my-proj-x-y) record "'.', '_' and ' ' each become '-'" 0 ;;
	*) record "'.', '_' and ' ' each become '-'" 1 "$key7" ;;
esac

# A relative root and a root reached through a symlink print the store of the physical path.
run inspect --project-root "$P1P"
store1abs=$(store_of)
(cd "$T" && sh "$SCRIPT" inspect --project-root p1 >"$T/.stdout" 2>"$T/.stderr")
PS_STATUS=$?
capture
check "$store1abs" "$(store_of)" "a relative --project-root prints the store of its absolute physical path"
ln -s "$P7P/app" "$T/p7-app-link"
run inspect --project-root "$T/p7-app-link"
check "$store7app" "$(store_of)" "a subdirectory root reached through a symlink prints the store of the physical path"

# ── CLAUDE_CONFIG_DIR plays no part ───────────────────────────────────────────────────
run inspect --project-root "$P1"
base_inspect=$PS_OUT
run apply --project-root "$P1"
base_apply=$PS_OUT
mkdir -p "$T/cwd8"
for v in other relative unset; do
	case "$v" in
		other) (CLAUDE_CONFIG_DIR="$T/other-config" sh "$SCRIPT" inspect --project-root "$P1" >"$T/.stdout" 2>"$T/.stderr") ;;
		relative) (cd "$T/cwd8" && CLAUDE_CONFIG_DIR=relcfg sh "$SCRIPT" inspect --project-root "$P1" >"$T/.stdout" 2>"$T/.stderr") ;;
		unset) (unset CLAUDE_CONFIG_DIR; sh "$SCRIPT" inspect --project-root "$P1" >"$T/.stdout" 2>"$T/.stderr") ;;
	esac
	capture
	check "$base_inspect" "$PS_OUT" "inspect with CLAUDE_CONFIG_DIR $v prints the same"
	case "$v" in
		other) (CLAUDE_CONFIG_DIR="$T/other-config" sh "$SCRIPT" apply --project-root "$P1" >"$T/.stdout" 2>"$T/.stderr") ;;
		relative) (cd "$T/cwd8" && CLAUDE_CONFIG_DIR=relcfg sh "$SCRIPT" apply --project-root "$P1" >"$T/.stdout" 2>"$T/.stderr") ;;
		unset) (unset CLAUDE_CONFIG_DIR; sh "$SCRIPT" apply --project-root "$P1" >"$T/.stdout" 2>"$T/.stderr") ;;
	esac
	capture
	check "$base_apply" "$PS_OUT" "apply with CLAUDE_CONFIG_DIR $v prints the same"
done
check_no_side_effect "$T/config" "nothing was created under CLAUDE_CONFIG_DIR"
check_no_side_effect "$T/other-config" "…nor under another CLAUDE_CONFIG_DIR"
[ -z "$(ls "$T/cwd8")" ]
record "…nor under a relative one" $? "got: $(ls "$T/cwd8")"
check_no_side_effect "$T/home/.claude" "…nor under \$HOME/.claude"

# ── HOME ──────────────────────────────────────────────────────────────────────────────
mkdir -p "$T/cwd9"
P9="$T/p9"
git_project "$P9"
P9_BEFORE=$(tree_of "$P9")
for sub in inspect apply; do
	(cd "$T/cwd9" && unset HOME && sh "$SCRIPT" "$sub" --project-root "$P9" >"$T/.stdout" 2>"$T/.stderr")
	PS_STATUS=$?
	capture
	expect_exit "$sub with HOME unset exits 2" 2
	expect_one_err_line "$sub with HOME unset" "HOME"
	(cd "$T/cwd9" && HOME="" sh "$SCRIPT" "$sub" --project-root "$P9" >"$T/.stdout" 2>"$T/.stderr")
	PS_STATUS=$?
	capture
	expect_exit "$sub with HOME empty exits 2" 2
	expect_one_err_line "$sub with HOME empty" "HOME"
done
[ -z "$(ls -A "$T/cwd9")" ]
record "…and nothing was written in the working directory" $? "got: $(ls -A "$T/cwd9")"
check "$P9_BEFORE" "$(tree_of "$P9")" "…nor in the project root"

H9="$T/home9"
mkdir -p "$H9"
K9=$(key_of "$(physical "$P9")")
run_home "$H9/" apply --project-root "$P9"
expect_out "a HOME with a trailing slash gives single-slashed paths" "store_root: $H9/.claude-core-workflow
store_path: $H9/.claude-core-workflow/$K9/tasks
store: created
readme: created"
run_home "$H9//" inspect --project-root "$P9"
expect_line "…and inspect agrees" "store: $H9/.claude-core-workflow/$K9/tasks"

H9B="$T/back\\slash"
mkdir -p "$H9B"
run_home "$H9B" inspect --project-root "$P9"
expect_line "a backslash in HOME is printed verbatim" "store_root: $H9B/.claude-core-workflow"

# ── exit 5: a path in the way is the wrong kind; nothing is created ─────────────────────
P11="$T/p11"
git_project "$P11"
K11=$(key_of "$(physical "$P11")")

H11A="$T/home11a"
mkdir -p "$H11A"
printf 'x' >"$H11A/.claude-core-workflow"
run_home "$H11A" apply --project-root "$P11"
expect_exit "apply when the store root is a file exits 5" 5
expect_one_err_line "a store root that is a file" "$H11A/.claude-core-workflow"
check "" "$PS_OUT" "…and prints nothing on stdout"
check "x" "$(cat "$H11A/.claude-core-workflow")" "…and the file is untouched"
check ".claude-core-workflow" "$(ls -A "$H11A")" "…and nothing was created"
run_home "$H11A" inspect --project-root "$P11"
expect_exit "inspect when the store root is a file still exits 0" 0
expect_line "…and reports the store absent" "store_present: no"

H11B="$T/home11b"
mkdir -p "$H11B/.claude-core-workflow"
printf 'x' >"$H11B/.claude-core-workflow/$K11"
run_home "$H11B" apply --project-root "$P11"
expect_exit "apply when <store root>/<key> is a file exits 5" 5
expect_one_err_line "a key folder that is a file" "$H11B/.claude-core-workflow/$K11"
check "$K11" "$(ls -A "$H11B/.claude-core-workflow")" "…and nothing was created, no README either"

H11C="$T/home11c"
mkdir -p "$H11C/.claude-core-workflow/$K11"
printf 'x' >"$H11C/.claude-core-workflow/$K11/tasks"
run_home "$H11C" apply --project-root "$P11"
expect_exit "apply when the store path is a file exits 5" 5
expect_one_err_line "a store path that is a file" "$H11C/.claude-core-workflow/$K11/tasks"
check "$K11" "$(ls -A "$H11C/.claude-core-workflow")" "…and nothing was created"
run_home "$H11C" inspect --project-root "$P11"
expect_exit "inspect when the store path is a file exits 0" 0
expect_line "…and reports the store absent" "store_present: no"

H11E="$T/home11e"
mkdir -p "$H11E/.claude-core-workflow"
ln -s "$T/no-such-readme-target" "$H11E/.claude-core-workflow/README.md"
run_home "$H11E" apply --project-root "$P11"
expect_exit "apply when README.md is a dangling link exits 5" 5
expect_one_err_line "a README.md that is a dangling link" "$H11E/.claude-core-workflow/README.md"
check_no_side_effect "$H11E/.claude-core-workflow/$K11" "…and the store was not created"

# The store cannot be created: one stderr line, the script's, naming the path.
H11F="$T/home11f"
printf 'x' >"$H11F"
run_home "$H11F" apply --project-root "$P11"
expect_exit "apply when HOME is a file exits 5" 5
expect_one_err_line "HOME is a file" "$H11F/.claude-core-workflow"
if [ "$(id -u)" -ne 0 ]; then
	H11G="$T/home11g"
	mkdir -p "$H11G/.claude-core-workflow"
	chmod 555 "$H11G/.claude-core-workflow"
	run_home "$H11G" apply --project-root "$P11"
	chmod 755 "$H11G/.claude-core-workflow"
	expect_exit "apply when the store root is not writable exits 5" 5
	expect_one_err_line "a store root that is not writable" "$H11G/.claude-core-workflow/$K11/tasks"
fi

# Two first runs at the same moment: both succeed and the README holds the exact text.
race_bad=0
n=0
while [ "$n" -lt 20 ]; do
	n=$((n + 1))
	HR="$T/race$n"
	mkdir -p "$HR"
	HOME=$HR sh "$SCRIPT" apply --project-root "$P11" >"$T/.race1.out" 2>"$T/.race1.err" &
	pid1=$!
	HOME=$HR sh "$SCRIPT" apply --project-root "$P11" >"$T/.race2.out" 2>"$T/.race2.err" &
	pid2=$!
	wait "$pid1"; s1=$?
	wait "$pid2"; s2=$?
	if [ "$s1" -ne 0 ] || [ "$s2" -ne 0 ] || ! cmp -s "$README_WANT" "$HR/.claude-core-workflow/README.md"; then
		race_bad=$((race_bad + 1))
		echo "  race $n: exits $s1 $s2; stderr: $(cat "$T/.race1.err" "$T/.race2.err")"
	fi
done
check "0" "$race_bad" "20 pairs of simultaneous first runs: both exit 0 and the README holds the exact text"

H11D="$T/home11d"
mkdir -p "$H11D/.claude-core-workflow/README.md"
run_home "$H11D" apply --project-root "$P11"
expect_exit "apply when README.md is a directory exits 5" 5
expect_one_err_line "a README.md that is a directory" "$H11D/.claude-core-workflow/README.md"
check_no_side_effect "$H11D/.claude-core-workflow/$K11" "…and the store was not created"
check "README.md" "$(ls -A "$H11D/.claude-core-workflow")" "…and nothing else was"
[ -z "$(ls -A "$H11D/.claude-core-workflow/README.md")" ]
record "…and the README directory is left empty" $?

# ── resolve-config.sh names the same folder ────────────────────────────────────────────
P12="$T/p12"
git_project "$P12"
git -C "$P12" worktree add -q -b wt12 "$T/wt12"
for r in "$P12" "$T/wt12"; do
	mkdir -p "$r/.claude"
	printf '%s\n' '{"docs":{"tasks":"uncommitted"}}' >"$r/.claude/workflow.config.json"
	run inspect --project-root "$r"
	want="plans: $(store_of)/"
	got=$(sh "$RESOLVE" --project-root "$r" 2>/dev/null | grep '^plans: ')
	check "$want" "$got" "resolve-config's plans: is inspect's store: plus a slash in $r"
done

# ── the source names nothing inside the project ────────────────────────────────────────
for s in '.claude-core-workflow' '.claude/plans' 'readlink' 'ln '; do
	! grep -qF -- "$s" "$SCRIPT"
	record "plan-store.sh does not hold $s" $? "$(grep -nF -- "$s" "$SCRIPT")"
done
! grep -qi 'gitignore' "$SCRIPT"
record "plan-store.sh does not name gitignore" $? "$(grep -ni 'gitignore' "$SCRIPT")"

require_min_assertions 150
report_and_exit
