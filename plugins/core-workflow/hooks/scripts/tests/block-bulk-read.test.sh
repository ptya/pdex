#!/bin/sh
# Regression tests for ../block-bulk-read.sh — in a project with a config, blocks a Bash
# cat/head/tail/sed -n naming several files or a CLAUDE.md, and a whole Read of a saved
# tool-results overflow file.
# Run directly: sh hooks/scripts/tests/block-bulk-read.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../block-bulk-read.sh"
OVERFLOW="/Users/dev/.claude/projects/-Users-dev-app/0a1b2c3d/tool-results/toolu_01.txt"
DASH=$(command -v dash 2>/dev/null)

T=$(mktemp -d "${TMPDIR:-/tmp}/block-bulk-read-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset CORE_WORKFLOW_SCOPE_FILES

# put_config <root> <project|personal> <content>
put_config() {
	mkdir -p "$1/.claude"
	case "$2" in
		project) printf '%s\n' "$3" >"$1/.claude/workflow.config.json" ;;
		personal) printf '%s\n' "$3" >"$1/.claude/workflow.config.local.json" ;;
	esac
}

PROJ="$T/proj"
put_config "$PROJ" project '{}'
CLAUDE_PROJECT_DIR=$PROJ
export CLAUDE_PROJECT_DIR

read_json() { jq -n --arg p "$1" '{tool_name: "Read", tool_input: {file_path: $p}}'; }

# ─── Bash: bulk reads blocked ───
assert_exit "cat of three files blocked"              "$HOOK" 'cat A.tsx B.tsx C.tsx' 2
assert_exit "cat of two CLAUDE.md files blocked"      "$HOOK" 'cat apps/web/CLAUDE.md apps/web/src/features/CLAUDE.md' 2
assert_exit "sed -n range of CLAUDE.md blocked"       "$HOOK" "sed -n '/^## Comments/,/^## Workflow/p' CLAUDE.md" 2
assert_exit "cat of one CLAUDE.md blocked"            "$HOOK" 'cat ./CLAUDE.md' 2
assert_exit "cd then cat of two files blocked"        "$HOOK" 'cd x && cat a b' 2
assert_exit "cat after ; blocked"                     "$HOOK" 'ls; cat a b' 2
assert_exit "a dash-named file after -- blocked"      "$HOOK" 'cat -- -a.md b.md' 2
assert_exit "sudo cat of two files blocked"           "$HOOK" 'sudo cat a b' 2
assert_exit "assignment then env cat blocked"         "$HOOK" 'FOO=1 env cat a b' 2
assert_exit "head -50 of two files blocked"           "$HOOK" 'head -50 a b' 2
assert_exit "head -n 5 of two files blocked"          "$HOOK" 'head -n 5 a b' 2
assert_exit "tail -n +5 of two files blocked"         "$HOOK" 'tail -n +5 a b' 2
assert_exit "sed -n -e of two files blocked"          "$HOOK" "sed -n -e 's/x/y/p' a b" 2
assert_exit "sed -ne of two files blocked"            "$HOOK" "sed -ne '1p' a b" 2
assert_exit "sed -rn of two files blocked"            "$HOOK" "sed -rn '1p' a b" 2
assert_exit "sed -f FILE -n of two files blocked"     "$HOOK" 'sed -f s.sed -n a b' 2
assert_exit "stderr redirect still reaches the model" "$HOOK" 'cat a b 2>/dev/null' 2
assert_hook_json "explicit Bash tool_name blocked"    "$HOOK" '{"tool_name":"Bash","tool_input":{"command":"cat a b"}}' 2

# ─── Bash: output goes elsewhere, so it runs ───
assert_exit "cat of two files piped runs"             "$HOOK" 'cat a b | grep x' 0
assert_exit "cat CLAUDE.md piped runs"                "$HOOK" 'cat CLAUDE.md | head -40' 0
assert_exit "cat a b > c concatenation runs"          "$HOOK" 'cat a b > c' 0
assert_exit "cat a b >> c append runs"                "$HOOK" 'cat a b >> c' 0

# ─── Bash: single-file reads run ───
assert_exit "cat of one file runs"                    "$HOOK" 'cat a.ts' 0
assert_exit "cat -n of one file runs"                 "$HOOK" 'cat -n a.ts' 0
assert_exit "sed -n range of one file runs"           "$HOOK" "sed -n '1,40p' a.ts" 0
assert_exit "tail -n 20 of one file runs"             "$HOOK" 'tail -n 20 x.log' 0
assert_exit "head -c 100 of one file runs"            "$HOOK" 'head -c 100 a.bin' 0
assert_exit "head -n 50 of one file runs"             "$HOOK" 'head -n 50 a.ts' 0
assert_exit "tail -n +5 of one file runs"             "$HOOK" 'tail -n +5 a.ts' 0
assert_exit "sed -e SCRIPT -n of one file runs"       "$HOOK" "sed -e 's/x/y/p' -n a.ts" 0
assert_exit "cat - and one file runs"                 "$HOOK" 'cat - a' 0
assert_exit "cat /dev/stdin and one file runs"        "$HOOK" 'cat a /dev/stdin' 0

# ─── Bash: not a read of these four programs ───
assert_exit "sed -i without -n runs"                  "$HOOK" "sed -i 's/x/y/' a b" 0
assert_exit "sed without -n runs"                     "$HOOK" "sed 's/x/y/' a b" 0
assert_exit "git cat-file runs"                       "$HOOK" 'git cat-file -p HEAD' 0
assert_exit "wc of two files and a CLAUDE.md runs"    "$HOOK" 'wc -l concat.ts b.ts CLAUDE.md' 0

# ─── Bash: heredoc bodies, quoted text and comments are data ───
assert_exit "heredoc body naming cat a b runs"        "$HOOK" "cat > f <<'EOF'
cat a b
EOF" 0
assert_exit "python3 heredoc body naming cat a b runs" "$HOOK" "python3 - <<'EOF'
import os
cat a b
EOF" 0
assert_exit "echo of quoted cat a b runs"             "$HOOK" 'echo "cat a b"' 0
assert_exit "commit message naming cat a b runs"      "$HOOK" 'git commit -m "cat a b"' 0
assert_exit "a ; inside double quotes runs"           "$HOOK" 'echo "done; cat a b"' 0
assert_exit "a ; inside single quotes runs"           "$HOOK" "echo 'done; cat a b'" 0
assert_exit "comment naming cat a b runs"             "$HOOK" 'echo x # cat a b' 0
assert_exit "a ; inside a comment runs"               "$HOOK" 'echo x # see; cat a b' 0

# ─── Read: a whole read of a saved overflow file blocked; ranged and other reads run ───
assert_hook_json "Read of overflow file whole blocked" "$HOOK" "$(read_json "$OVERFLOW")" 2
assert_hook_json "Read of overflow file with offset runs" "$HOOK" \
	"$(jq -n --arg p "$OVERFLOW" '{tool_name: "Read", tool_input: {file_path: $p, offset: 100}}')" 0
assert_hook_json "Read of overflow file with limit runs" "$HOOK" \
	"$(jq -n --arg p "$OVERFLOW" '{tool_name: "Read", tool_input: {file_path: $p, limit: 50}}')" 0
assert_hook_json "Read of another file runs"          "$HOOK" "$(read_json '/repo/src/a.ts')" 0
assert_hook_json "Read of a CLAUDE.md runs"           "$HOOK" "$(read_json '/repo/CLAUDE.md')" 0
assert_hook_json "tool-results not a whole segment runs" "$HOOK" "$(read_json '/repo/my-tool-results/a.txt')" 0

# ─── Each reason names what was blocked and states only the rule it enforces ───
run_hook "$HOOK" "$(jq -n '{tool_name: "Bash", tool_input: {command: "cat A.tsx B.tsx"}}')" "$PROJ"
check 2 "$HOOK_RC" "the several-files reason run blocks"
check_contains "A.tsx B.tsx reads several files in one command." "$HOOK_ERR" "the several-files reason names the operands and the cause"
check_contains "Read one file at a time, with offset and limit for a large one." "$HOOK_ERR" "the several-files reason says to read one file at a time"
check_absent "CLAUDE.md" "$HOOK_ERR" "the several-files reason carries no CLAUDE.md rule"

run_hook "$HOOK" "$(jq -n '{tool_name: "Bash", tool_input: {command: "tail -n 2 /p/CLAUDE.md"}}')" "$PROJ"
check 2 "$HOOK_RC" "the CLAUDE.md reason run blocks"
check_contains "/p/CLAUDE.md reads a CLAUDE.md through Bash." "$HOOK_ERR" "the CLAUDE.md reason names the operand and the cause"
check_contains "never read it to learn what it says, and never read one back after an Edit succeeds." "$HOOK_ERR" "the CLAUDE.md reason forbids a content read and a read-back"
check_contains "To edit one, or to read one outside your working directory, use the Read tool, never Bash." "$HOOK_ERR" "the CLAUDE.md reason names the Read tool for an edit"
check_absent "Read one file at a time" "$HOOK_ERR" "the CLAUDE.md reason carries no several-files rule"

run_hook "$HOOK" "$(jq -n '{tool_name: "Bash", tool_input: {command: "cat a.md CLAUDE.md"}}')" "$PROJ"
check_contains "reads a CLAUDE.md through Bash." "$HOOK_ERR" "a several-files read naming a CLAUDE.md gets the CLAUDE.md reason"

# ─── The personal text file loads as memory too: its name comes from the list's text row ───
# bash_in <cwd> <command> — a Bash payload whose working directory is <cwd>.
bash_in() { jq -n --arg d "$1" --arg c "$2" '{tool_name: "Bash", cwd: $d, tool_input: {command: $c}}'; }
MEMO="$T/memo"
BARE="$T/bare"
mkdir -p "$MEMO/apps/web" "$BARE"
: >"$MEMO/CLAUDE.local.md"
: >"$MEMO/apps/web/CLAUDE.local.md"
assert_hook_json "cat of one CLAUDE.local.md blocked"  "$HOOK" "$(bash_in "$MEMO" 'cat CLAUDE.local.md')" 2
assert_hook_json "head of a nested CLAUDE.local.md blocked" "$HOOK" "$(bash_in "$MEMO" 'head -n 5 apps/web/CLAUDE.local.md')" 2
assert_hook_json "cat of an absolute CLAUDE.local.md blocked" "$HOOK" "$(bash_in "$BARE" "cat $MEMO/CLAUDE.local.md")" 2
assert_hook_json "cat CLAUDE.local.md piped runs"      "$HOOK" "$(bash_in "$MEMO" 'cat CLAUDE.local.md | head -40')" 0
assert_hook_json "cat of a CLAUDE.local.md.bak runs"   "$HOOK" "$(bash_in "$MEMO" 'cat CLAUDE.local.md.bak')" 0
put_config "$T/pers" personal '{}'
: >"$T/pers/CLAUDE.local.md"
run_hook "$HOOK" "$(bash_in "$T/pers" 'cat CLAUDE.local.md')" "$T/pers"
check 2 "$HOOK_RC" "cat CLAUDE.local.md blocked in a personal-scope project"
# A personal text file that does not exist is loaded by nothing, so reading it is no memory read.
assert_hook_json "cat of a missing CLAUDE.local.md runs" "$HOOK" "$(bash_in "$BARE" 'cat CLAUDE.local.md')" 0
assert_hook_json "head of a missing nested CLAUDE.local.md runs" "$HOOK" "$(bash_in "$MEMO" 'head -n 5 apps/CLAUDE.local.md')" 0
assert_hook_json "cat of a missing absolute CLAUDE.local.md runs" "$HOOK" "$(bash_in "$MEMO" "cat $BARE/CLAUDE.local.md")" 0
assert_hook_json "a missing CLAUDE.local.md beside a CLAUDE.md is still blocked" "$HOOK" "$(bash_in "$BARE" 'cat CLAUDE.local.md CLAUDE.md')" 2
run_hook "$HOOK" "$(bash_in "$T/pers/sub" 'cat CLAUDE.local.md')" "$T/pers"
check 0 "$HOOK_RC" "a missing CLAUDE.local.md runs in a personal-scope project"
assert_hook_json "a CLAUDE.local.md behind a variable is still blocked" "$HOOK" "$(bash_in "$BARE" 'cat $HOME/CLAUDE.local.md')" 2
assert_hook_json "a CLAUDE.local.md behind a glob is still blocked" "$HOOK" "$(bash_in "$BARE" 'cat */CLAUDE.local.md')" 2
assert_hook_json "a missing CLAUDE.md is still blocked" "$HOOK" "$(bash_in "$BARE" 'cat CLAUDE.md')" 2
# A missing file runs only where its path is certain: after a folder change or behind a brace it may name an existing one.
UP="$T/up"
mkdir -p "$UP/sub"
: >"$UP/sub/CLAUDE.local.md"
assert_hook_json "a CLAUDE.local.md read after a cd is still blocked" "$HOOK" "$(bash_in "$UP" 'cd sub && cat CLAUDE.local.md')" 2
assert_hook_json "a CLAUDE.local.md read after a pushd is still blocked" "$HOOK" "$(bash_in "$UP" 'pushd sub; cat CLAUDE.local.md')" 2
assert_hook_json "a CLAUDE.local.md read after a redirected cd is still blocked" "$HOOK" "$(bash_in "$UP" 'cd sub >/dev/null && cat CLAUDE.local.md')" 2
assert_hook_json "a CLAUDE.local.md read in a subshell after a cd is still blocked" "$HOOK" "$(bash_in "$UP" '(cd sub; cat CLAUDE.local.md)')" 2
assert_hook_json "a CLAUDE.local.md behind a brace is still blocked" "$HOOK" "$(bash_in "$UP" 'cat {sub,x}/CLAUDE.local.md')" 2
assert_hook_json "a CLAUDE.local.md behind an empty brace item is still blocked" "$HOOK" "$(bash_in "$UP" 'cat {sub,}/CLAUDE.local.md')" 2
# A folder change anywhere in the command, before or after the read, leaves the path uncertain: a loop runs a later cd before a second read.
assert_hook_json "a missing CLAUDE.local.md read before a cd is still blocked" "$HOOK" "$(bash_in "$UP" 'cat CLAUDE.local.md; cd sub')" 2
assert_hook_json "a CLAUDE.local.md read in a loop before its cd is still blocked" "$HOOK" "$(bash_in "$UP" 'for d in 1 2; do cat CLAUDE.local.md; cd sub; done')" 2
assert_hook_json "a CLAUDE.local.md read after an eval cd is still blocked" "$HOOK" "$(bash_in "$UP" 'eval cd sub ; cat CLAUDE.local.md')" 2
assert_hook_json "a CLAUDE.local.md read before a popd is still blocked" "$HOOK" "$(bash_in "$UP" 'cat CLAUDE.local.md; popd')" 2
assert_hook_json "a missing CLAUDE.local.md read beside a cd that is no command word runs" "$HOOK" "$(bash_in "$UP" 'echo cd eval; cat CLAUDE.local.md')" 0
# A tilde form other than ~/ names a folder the hook cannot know; ~/ is HOME, or a folder named ~ when quoted.
assert_hook_json "a CLAUDE.local.md behind ~+ is still blocked" "$HOOK" "$(bash_in "$MEMO" 'cat ~+/CLAUDE.local.md')" 2
assert_hook_json "a CLAUDE.local.md behind ~- is still blocked" "$HOOK" "$(bash_in "$BARE" 'cat ~-/CLAUDE.local.md')" 2
assert_hook_json "a CLAUDE.local.md behind ~user is still blocked" "$HOOK" "$(bash_in "$BARE" 'cat ~root/CLAUDE.local.md')" 2
# home_run <home> <cwd> <command> — the hook under HOME=<home>: HOOK_RC.
home_run() {
	bash_in "$2" "$3" | HOME=$1 CLAUDE_PROJECT_DIR=$PROJ /bin/sh "$HOOK" >/dev/null 2>&1
	HOOK_RC=$?
}
TILDE="$T/tilde"
mkdir -p "$TILDE/~"
: >"$TILDE/~/CLAUDE.local.md"
home_run "$BARE" "$BARE" 'cat ~/CLAUDE.local.md'
check 0 "$HOOK_RC" "a missing CLAUDE.local.md behind ~/ runs"
home_run "$MEMO" "$BARE" 'cat ~/CLAUDE.local.md'
check 2 "$HOOK_RC" "a CLAUDE.local.md in HOME behind ~/ is blocked"
home_run "$BARE" "$TILDE" 'cat "~/CLAUDE.local.md"'
check 2 "$HOOK_RC" "a CLAUDE.local.md in a folder named ~ behind a quoted ~/ is still blocked"
home_run "$BARE" "$BARE" "HOME=$MEMO; cat ~/CLAUDE.local.md"
check 2 "$HOOK_RC" "a CLAUDE.local.md behind ~/ after HOME is set is still blocked"
mkdir -p "$T/odd/CLAUDE.local.md"
run_hook "$HOOK" "$(bash_in "$T/odd" 'cat CLAUDE.local.md; cat a b')" "$PROJ"
check 2 "$HOOK_RC" "a folder named CLAUDE.local.md keeps the scan alive"
check_absent "awk" "$HOOK_ERR" "a folder named CLAUDE.local.md prints no awk error"
assert_hook_json "a cwd that is no string still scans" "$HOOK" \
	'{"tool_name":"Bash","cwd":5,"tool_input":{"command":"cat a b"}}' 2
assert_hook_json "a cwd holding a newline still scans" "$HOOK" "$(bash_in "$MEMO
x" 'cat a b')" 2
# The refusal names the text file it read: the personal one is no CLAUDE.md.
run_hook "$HOOK" "$(bash_in "$MEMO" 'cat CLAUDE.local.md')" "$PROJ"
check_contains "CLAUDE.local.md reads a CLAUDE.local.md through Bash." "$HOOK_ERR" "the CLAUDE.local.md reason names the operand and the cause"
check_contains "A CLAUDE.local.md under your working directory is already loaded as memory" "$HOOK_ERR" "the CLAUDE.local.md guidance names the personal text file"
check_absent "CLAUDE.md" "$HOOK_ERR" "the CLAUDE.local.md reason names no CLAUDE.md"
run_hook "$HOOK" "$(bash_in "$MEMO" 'cat CLAUDE.local.md CLAUDE.md')" "$PROJ"
check_contains "reads a CLAUDE.md through Bash." "$HOOK_ERR" "a read of both text files gets the CLAUDE.md reason"
run_hook "$HOOK" "$(jq -n '{tool_name: "Bash", tool_input: {command: "tail -n 2 /p/CLAUDE.md"}}')" "$PROJ"
check "BLOCKED: \`tail\` on /p/CLAUDE.md reads a CLAUDE.md through Bash.
A CLAUDE.md under your working directory is already loaded as memory: never read it to learn what it says, and never read one back after an Edit succeeds. To edit one, or to read one outside your working directory, use the Read tool, never Bash." "$HOOK_ERR" "the CLAUDE.md refusal is both lines, word for word"
# A list file with other text names: the hook reads both names from it and spells neither.
ALT_LIST="$T/alt-scope-files.tsv"
sed -e 's#	CLAUDE\.md	CLAUDE\.local\.md	#	NOTES.md	NOTES.mine.md	#' ../../../skills/init/scripts/scope-files.tsv >"$ALT_LIST"
check_contains "	NOTES.md	NOTES.mine.md	" "$(cat "$ALT_LIST")" "another list: the text row is replaced"
: >"$MEMO/NOTES.mine.md"
alt_run() {
	HOOK_ERR=$(bash_in "$MEMO" "$1" |
		CORE_WORKFLOW_SCOPE_FILES=$ALT_LIST CLAUDE_PROJECT_DIR=$PROJ /bin/sh "$HOOK" 2>&1 >/dev/null)
	HOOK_RC=$?
}
alt_run 'cat NOTES.mine.md'
check 2 "$HOOK_RC" "another list: its personal text name is blocked"
check_contains "NOTES.mine.md reads a NOTES.mine.md through Bash." "$HOOK_ERR" "another list: the refusal names its personal text name"
alt_run 'cat NOTES.md'
check 2 "$HOOK_RC" "another list: its project text name is blocked"
alt_run 'cat CLAUDE.local.md'
check 0 "$HOOK_RC" "another list: CLAUDE.local.md is an ordinary file"
alt_run 'cat CLAUDE.md'
check 0 "$HOOK_RC" "another list: CLAUDE.md is an ordinary file"

run_hook "$HOOK" "$(read_json "$OVERFLOW")" "$PROJ"
check 2 "$HOOK_RC" "the Read reason run blocks"
check_contains "$OVERFLOW" "$HOOK_ERR" "the Read reason names the path"
check_contains "Grep a saved overflow file for what you need instead of reading it whole." "$HOOK_ERR" "the Read reason says to grep an overflow file"
check_absent "CLAUDE.md" "$HOOK_ERR" "the Read reason carries no CLAUDE.md rule"

# ─── Injection: a filename with a space, ; and backticks is never run ───
INJ_DIR=$(mktemp -d)
SENTINEL="$INJ_DIR/pwned"
inj_bulk="cat \"a b;touch $SENTINEL;\`touch $SENTINEL\`\$(touch $SENTINEL)\" c.ts"
run_hook "$HOOK" "$(jq -n --arg c "$inj_bulk" '{tool_name: "Bash", tool_input: {command: $c}}')" "$PROJ"
check 2 "$HOOK_RC" "a quoted metacharacter filename beside another file blocks"
check_contains "a b;touch $SENTINEL;" "$HOOK_ERR" "the reason quotes the metacharacter filename as text"
check_no_side_effect "$SENTINEL" "a blocked metacharacter filename runs nothing"
inj_single="cat a\\ b;touch $SENTINEL;\`touch $SENTINEL\`"
assert_exit "an unquoted metacharacter filename read alone runs" "$HOOK" "$inj_single" 0
check_no_side_effect "$SENTINEL" "an allowed metacharacter command runs nothing"
rm -rf "$INJ_DIR"

# ─── The hook acts only in a project with a config, found through the lookup ───
ACT_JSON=$(jq -n '{tool_name: "Bash", tool_input: {command: "cat a b"}}')
# run_in <project, or empty for unset> [PATH] [shell] — the hook on ACT_JSON, which it blocks when it acts.
run_in() {
	if [ -n "$1" ]; then
		HOOK_OUT=$(printf '%s' "$ACT_JSON" | PATH="${2:-$PATH}" CLAUDE_PROJECT_DIR="$1" "${3:-/bin/sh}" "$HOOK" 2>"$T/err")
	else
		HOOK_OUT=$(printf '%s' "$ACT_JSON" | env -u CLAUDE_PROJECT_DIR "${3:-/bin/sh}" "$HOOK" 2>"$T/err")
	fi
	HOOK_RC=$?
	HOOK_ERR=$(cat "$T/err")
}
expect_acts() {
	check 2 "$HOOK_RC" "$1: blocks"
	check_contains "a b reads several files in one command." "$HOOK_ERR" "$1: stderr is the refusal"
}
expect_idle() {
	check 0 "$HOOK_RC" "$1: exits 0"
	check "" "$HOOK_OUT" "$1: stdout is empty"
	check "" "$HOOK_ERR" "$1: stderr is empty"
}

mkdir -p "$T/none"
put_config "$T/pers" personal '{}'
MAIN="$T/main"
mkdir -p "$MAIN"
git -C "$MAIN" init -q
git -C "$MAIN" -c user.name=t -c user.email=t@localhost commit -q --allow-empty -m init
git -C "$MAIN" worktree add -q -b wt "$T/wt" 2>/dev/null
put_config "$MAIN" personal '{}'
put_config "$T/off" project '{"hooks":{"block-bulk-read":false}}'
put_config "$T/str" project '{"hooks":{"block-bulk-read":"false"}}'
put_config "$T/other" project '{"hooks":{"block-env-file-read":false,"turn-cap":false}}'
put_config "$T/sp ace" project '{}'

for sh_path in /bin/sh $DASH; do
	run_in "$T/none" "" "$sh_path"
	expect_idle "a project with neither config, under $sh_path"
	run_in "$PROJ" "" "$sh_path"
	expect_acts "a project config, under $sh_path"
done
run_in ""
expect_idle "CLAUDE_PROJECT_DIR unset"
run_in "$T/pers"
expect_acts "a personal config only"
run_in "$T/wt"
expect_acts "a linked worktree whose main checkout holds the personal config"
run_in "$T/off"
expect_idle "hooks.block-bulk-read false"
run_in "$T/str"
expect_acts 'hooks.block-bulk-read "false"'
run_in "$T/other"
expect_acts "another hook's key false"
run_in "$T/sp ace"
expect_acts "a project path holding a space"

# Every command a logging stub that execs the real one.
LOGBIN="$T/logbin"
STUB_LOG="$T/stub.log"
mkdir -p "$LOGBIN"
for tool in cat sh jq awk grep sed git env dirname mktemp rm tr; do
	real=$(command -v "$tool") || continue
	case $real in /*) ;; *) continue ;; esac
	printf '%s\n' '#!/bin/sh' "printf '%s\\n' '$tool' >>'$STUB_LOG'" "exec '$real' \"\$@\"" >"$LOGBIN/$tool"
	chmod +x "$LOGBIN/$tool"
done
: >"$STUB_LOG"
run_in "$T/none" "$LOGBIN"
expect_idle "neither config, logging PATH"
check "sh" "$(cat "$STUB_LOG")" "neither config, logging PATH: the lookup's sh is the one command started"
check "" "$(grep -xE 'jq|awk' "$STUB_LOG")" "neither config, logging PATH: neither jq nor awk starts"
: >"$STUB_LOG"
run_in "$PROJ" "$LOGBIN"
expect_acts "a config, logging PATH"
check_contains "awk" "$(cat "$STUB_LOG")" "a config, logging PATH: awk is logged, so the stubs are in use"
# logged_run <command> — the hook on a Bash call of <command> under the logging PATH: LOGGED_RC, and
# LOGGED the commands it started on one line.
logged_run() {
	: >"$STUB_LOG"
	jq -n --arg c "$1" '{tool_name: "Bash", tool_input: {command: $c}}' |
		PATH="$LOGBIN" CLAUDE_PROJECT_DIR="$PROJ" /bin/sh "$HOOK" >/dev/null 2>&1
	LOGGED_RC=$?
	LOGGED=$(LC_ALL=C tr '\n' ' ' <"$STUB_LOG")
}
# `ls` stops before the list is read; a single-file read passes it, and only the two scans may add a command.
logged_run 'ls'
stop_log=$LOGGED
logged_run 'cat a.ts'
check 0 "$LOGGED_RC" "a single-file read, logging PATH: runs"
check "${stop_log}awk awk " "$LOGGED" "a single-file read, logging PATH: the list read starts no command"

rm -rf "$T"
require_min_assertions 152
report_and_exit
