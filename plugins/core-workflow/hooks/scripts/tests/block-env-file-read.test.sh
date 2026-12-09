#!/bin/sh
# Regression tests for ../block-env-file-read.sh — in a project with a config, blocks Read/Grep/Bash
# attempts to read .env / .envrc secret files, while leaving committed templates readable.
# Run directly: sh hooks/scripts/tests/block-env-file-read.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../block-env-file-read.sh"
DASH=$(command -v dash 2>/dev/null)

T=$(mktemp -d "${TMPDIR:-/tmp}/block-env-file-read-test.XXXXXX") || exit 1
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
grep_json() { jq -n --arg p "$1" '{tool_name: "Grep", tool_input: {path: $p}}'; }
bash_json() { jq -n --arg c "$1" '{tool_name: "Bash", tool_input: {command: $c}}'; }

# ─── Read: protected files blocked ───
assert_hook_json "Read .env blocked"                  "$HOOK" "$(read_json '.env')"                 2
assert_hook_json "Read ./.env blocked"                "$HOOK" "$(read_json './.env')"               2
assert_hook_json "Read absolute .env blocked"         "$HOOK" "$(read_json '/srv/app/.env')"        2
assert_hook_json "Read .envrc blocked"                "$HOOK" "$(read_json 'config/.envrc')"        2
assert_hook_json "Read .env.local blocked"            "$HOOK" "$(read_json '.env.local')"           2
assert_hook_json "Read .env.production blocked"        "$HOOK" "$(read_json '.env.production')"       2

# ─── Read: templates and unrelated files allowed ───
assert_hook_json "Read .env.example allowed"          "$HOOK" "$(read_json '.env.example')"         0
assert_hook_json "Read .env.sample allowed"           "$HOOK" "$(read_json '.env.sample')"          0
assert_hook_json "Read .env.template allowed"         "$HOOK" "$(read_json '.env.template')"        0
assert_hook_json "Read .env.dist allowed"             "$HOOK" "$(read_json '.env.dist')"            0
assert_hook_json "Read source file allowed"           "$HOOK" "$(read_json 'src/config.ts')"        0
assert_hook_json "Read undotted foo.env allowed"      "$HOOK" "$(read_json 'webpack/foo.env')"      0
assert_hook_json "Read .environment (not dotenv) ok"  "$HOOK" "$(read_json '.environment')"         0
assert_hook_json "Read empty file_path allowed"       "$HOOK" "$(read_json '')"                     0

# ─── Grep: direct path at a protected file blocked; dirs allowed ───
assert_hook_json "Grep path .env blocked"             "$HOOK" "$(grep_json '.env')"                 2
assert_hook_json "Grep path .env.local blocked"       "$HOOK" "$(grep_json 'app/.env.local')"       2
assert_hook_json "Grep path src dir allowed"          "$HOOK" "$(grep_json 'src')"                  0
assert_hook_json "Grep path .env.example allowed"     "$HOOK" "$(grep_json '.env.example')"         0

# ─── Bash: any command naming a protected file blocked ───
assert_hook_json "Bash cat .env blocked"              "$HOOK" "$(bash_json 'cat .env')"             2
assert_hook_json "Bash source .env.production blocked" "$HOOK" "$(bash_json 'source .env.production')" 2
assert_hook_json "Bash head -5 .env blocked"          "$HOOK" "$(bash_json 'head -5 .env')"         2
assert_hook_json "Bash nested path .env.local blocked" "$HOOK" "$(bash_json 'cat config/.env.local')" 2
assert_hook_json "Bash quoted \$HOME/.env blocked"    "$HOOK" "$(bash_json 'cat "$HOME/.env"')"     2
assert_hook_json "Bash grep in .env blocked"          "$HOOK" "$(bash_json 'grep SECRET .env')"     2
assert_hook_json "Bash chained after && blocked"      "$HOOK" "$(bash_json 'cd app && cat .env')"   2

# ─── Bash: templates and unrelated commands allowed ───
assert_hook_json "Bash cat .env.example allowed"      "$HOOK" "$(bash_json 'cat .env.example')"     0
assert_hook_json "Bash undotted foo.env allowed"      "$HOOK" "$(bash_json 'cat foo.env')"          0
assert_hook_json "Bash 'env' word not a false hit"    "$HOOK" "$(bash_json 'npm run env')"          0
assert_hook_json "Bash unrelated command allowed"     "$HOOK" "$(bash_json 'git status')"           0
assert_hook_json "Bash empty command allowed"         "$HOOK" "$(bash_json '')"                     0

# ─── Bash: member access is not a path — `.env` right after `$` or `)` ───
assert_hook_json "Bash \$.env.set member access allowed" "$HOOK" "$(bash_json "cat > m.ts <<'EOF'
await \$.env.set('CORE_WORKFLOW_VERIFY_MOD', '1')
EOF")" 0
assert_hook_json "Bash grep for \$.env.get allowed"    "$HOOK" "$(bash_json "grep -n '\\\$.env.get' file.ts")" 0
assert_hook_json "Bash call().env.local allowed"      "$HOOK" "$(bash_json 'node -e "f().env.local"')" 0
assert_hook_json "Bash process.env.HOME allowed"      "$HOOK" "$(bash_json 'node -e "console.log(process.env.HOME)"')" 0
assert_hook_json "Bash import.meta.env.X allowed"     "$HOOK" "$(bash_json "grep -rn 'import.meta.env.VITE_X' src")" 0

# ─── Bash: a path token still blocks, heredoc body or not ───
assert_hook_json "Bash cat .env.local blocked"        "$HOOK" "$(bash_json 'cat .env.local')"       2
assert_hook_json "Bash cat ./.env.production blocked" "$HOOK" "$(bash_json 'cat ./.env.production')" 2
assert_hook_json "Bash source .env blocked"           "$HOOK" "$(bash_json 'source .env')"          2
assert_hook_json "Bash heredoc body open('.env') blocked" "$HOOK" "$(bash_json "python3 - <<'EOF'
open('.env').read()
EOF")" 2
assert_hook_json "Bash \$(pwd)/.env blocked"          "$HOOK" "$(bash_json 'cat $(pwd)/.env')"      2
assert_hook_json "Bash \$HOME/.env unquoted blocked"  "$HOOK" "$(bash_json 'cat $HOME/.env')"       2

# ─── Other tools are not this hook's concern ───
assert_hook_json "Unmatched tool passes through"      "$HOOK" '{"tool_name":"WebFetch","tool_input":{"url":"http://x/.env"}}' 0

# ─── The hook acts only in a project with a config, found through the lookup ───
ACT_JSON=$(read_json '.env')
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
	check_contains "BLOCKED: reading .env is not allowed" "$HOOK_ERR" "$1: stderr is the refusal"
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
put_config "$T/off" project '{"hooks":{"block-env-file-read":false}}'
put_config "$T/str" project '{"hooks":{"block-env-file-read":"false"}}'
put_config "$T/other" project '{"hooks":{"block-bulk-read":false,"turn-cap":false}}'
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
expect_idle "hooks.block-env-file-read false"
run_in "$T/str"
expect_acts 'hooks.block-env-file-read "false"'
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
check "" "$(grep -xE 'jq|grep' "$STUB_LOG")" "neither config, logging PATH: neither jq nor grep starts"
: >"$STUB_LOG"
run_in "$PROJ" "$LOGBIN"
expect_acts "a config, logging PATH"
check_contains "jq" "$(cat "$STUB_LOG")" "a config, logging PATH: jq is logged, so the stubs are in use"

rm -rf "$T"
require_min_assertions 76
report_and_exit
