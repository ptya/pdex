#!/bin/sh
# Regression tests for ../enforce-package-manager.sh — config-driven equivalent
# of the source repo's pnpm-only "block bare npx" hook.
# Run directly: sh hooks/scripts/tests/enforce-package-manager.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../enforce-package-manager.sh"

PNPM_POLICY_DIR=$(mktemp -d)
mkdir -p "$PNPM_POLICY_DIR/.claude"
cat >"$PNPM_POLICY_DIR/.claude/workflow.config.json" <<'EOF'
{ "packageManagerPolicy": { "forbid": "npx", "useInstead": "pnpx" } }
EOF

NO_POLICY_DIR=$(mktemp -d)
mkdir -p "$NO_POLICY_DIR/.claude"
echo '{}' >"$NO_POLICY_DIR/.claude/workflow.config.json"

NO_CONFIG_DIR=$(mktemp -d)

# New array shape: a pnpm project forbidding npm, yarn, and npx at once, each with its own
# replacement (npx -> "pnpm dlx", a multi-word replacement).
ARRAY_POLICY_DIR=$(mktemp -d)
mkdir -p "$ARRAY_POLICY_DIR/.claude"
cat >"$ARRAY_POLICY_DIR/.claude/workflow.config.json" <<'EOF'
{ "packageManagerPolicy": [
  { "forbid": "npm",  "useInstead": "pnpm" },
  { "forbid": "yarn", "useInstead": "pnpm" },
  { "forbid": "npx",  "useInstead": "pnpm dlx" }
] }
EOF

# Legacy alternation-in-forbid value — a single object whose forbid packs multiple names as a
# regex group. Must keep working via the hook's backward-compat path.
LEGACY_ALT_DIR=$(mktemp -d)
mkdir -p "$LEGACY_ALT_DIR/.claude"
cat >"$LEGACY_ALT_DIR/.claude/workflow.config.json" <<'EOF'
{ "packageManagerPolicy": { "forbid": "(npm|yarn|npx)", "useInstead": "pnpm" } }
EOF

assert_exit_with_project "bare npx call is blocked when policy forbids it" "$HOOK" "$PNPM_POLICY_DIR" \
	"npx something" 2

assert_exit_with_project "npx chained after &&" "$HOOK" "$PNPM_POLICY_DIR" \
	"cd apps/web && npx something" 2

assert_exit_with_project "npx chained after ;" "$HOOK" "$PNPM_POLICY_DIR" \
	"echo hi; npx something" 2

assert_exit_with_project "npx chained after |" "$HOOK" "$PNPM_POLICY_DIR" \
	"echo hi | npx something" 2

assert_exit_with_project "pnpx is allowed" "$HOOK" "$PNPM_POLICY_DIR" \
	"pnpx something" 0

assert_exit_with_project "unrelated command" "$HOOK" "$PNPM_POLICY_DIR" \
	"git status" 0

assert_exit_with_project "word containing npx as a substring is not falsely blocked" "$HOOK" "$PNPM_POLICY_DIR" \
	"echo unnpxrelated" 0

assert_exit_with_project "empty command" "$HOOK" "$PNPM_POLICY_DIR" \
	"" 0

assert_exit_with_project "no policy configured — npx allowed" "$HOOK" "$NO_POLICY_DIR" \
	"npx something" 0

assert_exit_with_project "no config at all — npx allowed" "$HOOK" "$NO_CONFIG_DIR" \
	"npx something" 0

# ─── NEW ARRAY SHAPE: every rule enforced, each naming its own replacement ───
assert_exit_with_project "array: npm install blocked" "$HOOK" "$ARRAY_POLICY_DIR" \
	"npm install" 2
assert_exit_with_project "array: yarn add blocked" "$HOOK" "$ARRAY_POLICY_DIR" \
	"yarn add lodash" 2
assert_exit_with_project "array: npx tsc blocked" "$HOOK" "$ARRAY_POLICY_DIR" \
	"npx tsc" 2
assert_exit_with_project "array: bare npm (no subcommand, end of line) blocked" "$HOOK" "$ARRAY_POLICY_DIR" \
	"npm" 2
assert_exit_with_project "array: npm after && blocked" "$HOOK" "$ARRAY_POLICY_DIR" \
	"cd apps/web && npm run build" 2
assert_exit_with_project "array: pnpm install allowed (not a false hit on the embedded 'npm')" "$HOOK" "$ARRAY_POLICY_DIR" \
	"pnpm install" 0
assert_exit_with_project "array: pnpm dlx allowed (the npx replacement itself)" "$HOOK" "$ARRAY_POLICY_DIR" \
	"pnpm dlx create-svelte" 0
assert_exit_with_project "array: pnpx allowed (not forbidden; embedded 'npx' not a boundary match)" "$HOOK" "$ARRAY_POLICY_DIR" \
	"pnpx foo" 0
assert_exit_with_project "array: 'npm' as a substring of another word not blocked" "$HOOK" "$ARRAY_POLICY_DIR" \
	"git commit -m npm-bump" 0

# ─── LEGACY ALTERNATION forbid value: backward compatible ───
assert_exit_with_project "legacy alternation: npm blocked" "$HOOK" "$LEGACY_ALT_DIR" \
	"npm install" 2
assert_exit_with_project "legacy alternation: yarn blocked" "$HOOK" "$LEGACY_ALT_DIR" \
	"yarn add x" 2
assert_exit_with_project "legacy alternation: npx blocked" "$HOOK" "$LEGACY_ALT_DIR" \
	"npx tsc" 2
assert_exit_with_project "legacy alternation: pnpm allowed" "$HOOK" "$LEGACY_ALT_DIR" \
	"pnpm install" 0

# ─── heredoc bodies and quoted text are DATA, not real command text ───
# Mirrors check-before-commit.test.sh's shapes: a heredoc body or a quoted mention of a forbidden
# manager is not an invocation, but a real one hiding on the far side of either must still block.

heredoc_mention='cat > notes.md <<EOF
npm install is documented here
EOF'
assert_exit_with_project "heredoc body mentioning npm is not an invocation" "$HOOK" "$ARRAY_POLICY_DIR" \
	"$heredoc_mention" 0

assert_exit_with_project "quoted commit message mentioning npm is not an invocation" "$HOOK" "$ARRAY_POLICY_DIR" \
	'git commit -m "docs: mention npm install"' 0

# Regression: a real forbidden call outside any heredoc/quote must still block, with the message.
regression_stderr=$(printf '%s' "npm install" | jq -Rs '{tool_input:{command:.}}' |
	CLAUDE_PROJECT_DIR="$ARRAY_POLICY_DIR" sh "$HOOK" 2>&1 >/dev/null)
regression_rc=$?
case "$regression_stderr" in
	*"BLOCKED: use pnpm instead of npm"*) msg_ok=1 ;;
	*) msg_ok=0 ;;
esac
if [ "$regression_rc" = "2" ] && [ "$msg_ok" = "1" ]; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: bare npm install must still block with the BLOCKED message"
	echo "  exit: $regression_rc, stderr: $regression_stderr"
fi

# `<<<` is a herestring, not a heredoc opener — it must not set a delimiter that swallows the real
# npm install on the next line.
herestring_then_real='echo <<<"npm"
npm install'
assert_exit_with_project "a herestring doesn't swallow a real npm install on the next line" "$HOOK" "$ARRAY_POLICY_DIR" \
	"$herestring_then_real" 2

# ─── a forbidden name blocks only where a command starts ───
for c in 'which npm' 'grep -rn npm src' 'git log -S npm --oneline' 'pnpm why npm' 'command -v npx' \
	'cat package.json | grep npm' 'echo $(which npm)' 'npm-run-all' 'pnpm i' 'echo hi # ; npm i'; do
	assert_exit_with_project "an argument, not a command: $c" "$HOOK" "$ARRAY_POLICY_DIR" "$c" 0
done
for c in 'npm i' 'sudo npm i' 'FOO=1 npm i' 'FOO=1 BAR=2 npm i' 'env -i FOO=1 npm i' 'xargs -0 npm i' \
	'time -p npm i' 'nohup npm i' 'exec npm i' 'sudo env FOO=1 npm i' 'cd x && npm i' 'a || npm i' \
	'a & npm i' '(npm i)' 'echo $(npm -v)' 'if npm test; then :; fi' 'npm;' "sudo \\
npm i" 'echo "a
b" && npm i'; do
	assert_exit_with_project "a command: $c" "$HOOK" "$ARRAY_POLICY_DIR" "$c" 2
done
for c in 'sudo -u root npm i -g foo' 'env -u CI npm test' 'xargs -I {} npm i {}' \
	'case $pm in npm) npm i ;; esac' 'case "$pm" in
  x) npm i ;;
esac'; do
	assert_exit_with_project "the name later in a wrapper's command or in a case arm: $c" "$HOOK" "$ARRAY_POLICY_DIR" "$c" 2
done
assert_exit_with_project "a case pattern names no command" "$HOOK" "$ARRAY_POLICY_DIR" 'case "$pm" in
  npm) echo "use pnpm" ;;
  *) pnpm i ;;
esac' 0

rm -rf "$PNPM_POLICY_DIR" "$NO_POLICY_DIR" "$NO_CONFIG_DIR" "$ARRAY_POLICY_DIR" "$LEGACY_ALT_DIR"

# ─── the hook acts only in a project with a config, found through the lookup ───
T=$(mktemp -d "${TMPDIR:-/tmp}/enforce-package-manager-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset PDEX_SCOPE_FILES

# put_config <root> <project|personal> <hooks object, or empty> — a config forbidding npm.
put_config() {
	mkdir -p "$1/.claude"
	pc_json="{\"packageManagerPolicy\":[{\"forbid\":\"npm\",\"useInstead\":\"pnpm\"}]${3:+,\"hooks\":$3}}"
	case "$2" in
		project) printf '%s\n' "$pc_json" >"$1/.claude/workflow.config.json" ;;
		personal) printf '%s\n' "$pc_json" >"$1/.claude/workflow.config.local.json" ;;
	esac
}
NPM_JSON=$(jq -n '{tool_input: {command: "npm install"}}')
expect_blocks() {
	run_hook "$HOOK" "$NPM_JSON" "$2"
	check 2 "$HOOK_RC" "$1: npm install is blocked"
	check "BLOCKED: use pnpm instead of npm in this project." "$HOOK_ERR" "$1: stderr names the replacement"
}
expect_idle() {
	run_hook "$HOOK" "$NPM_JSON" "$2"
	check 0 "$HOOK_RC" "$1: npm install runs"
	check "" "$HOOK_OUT" "$1: stdout is empty"
	check "" "$HOOK_ERR" "$1: stderr is empty"
}

mkdir -p "$T/none"
put_config "$T/proj" project ''
put_config "$T/pers" personal ''
MAIN="$T/main"
mkdir -p "$MAIN"
git -C "$MAIN" init -q
git -C "$MAIN" -c user.name=t -c user.email=t@localhost commit -q --allow-empty -m init
git -C "$MAIN" worktree add -q -b wt "$T/wt" 2>/dev/null
put_config "$MAIN" personal ''
put_config "$T/sw-off" project '{"enforce-package-manager":false}'
put_config "$T/sw-str" project '{"enforce-package-manager":"false"}'
put_config "$T/sw-other" project '{"check-before-commit":false,"lint-format-file":false}'
put_config "$T/sp ace" project ''
mkdir -p "$T/notjson/.claude"
printf '%s\n' '{ not json: npm' >"$T/notjson/.claude/workflow.config.json"

expect_idle "a project with neither config" "$T/none"
expect_blocks "a project config" "$T/proj"
expect_blocks "a personal config only" "$T/pers"
expect_blocks "a linked worktree whose main checkout holds the personal config" "$T/wt"
expect_idle "hooks.enforce-package-manager false" "$T/sw-off"
expect_blocks 'hooks.enforce-package-manager "false"' "$T/sw-str"
expect_blocks "other hooks set to false" "$T/sw-other"
expect_blocks "a project path holding a space" "$T/sp ace"
expect_idle "a config jq cannot parse" "$T/notjson"

# Every command a logging stub that execs the real one.
LOGBIN="$T/logbin"
STUB_LOG="$T/stub.log"
mkdir -p "$LOGBIN"
for tool in cat sh jq awk grep sed tr git env dirname basename head cut wc readlink mkdir ls uname pwd; do
	real=$(command -v "$tool") || continue
	case $real in /*) ;; *) continue ;; esac
	printf '%s\n' '#!/bin/sh' "printf '%s\\n' '$tool' >>'$STUB_LOG'" "exec '$real' \"\$@\"" >"$LOGBIN/$tool"
	chmod +x "$LOGBIN/$tool"
done
: >"$STUB_LOG"
log_rc=$(printf '%s' "$NPM_JSON" | PATH="$LOGBIN" CLAUDE_PROJECT_DIR="$T/none" /bin/sh "$HOOK" >/dev/null 2>&1; echo $?)
check 0 "$log_rc" "no config, logging PATH: exits 0"
check "sh" "$(cat "$STUB_LOG")" "no config, logging PATH: only the lookup's sh starts"
check "" "$(grep -xE 'jq|awk|grep' "$STUB_LOG")" "no config, logging PATH: neither jq, awk nor grep starts"
: >"$STUB_LOG"
log_rc=$(printf '%s' "$NPM_JSON" | PATH="$LOGBIN" CLAUDE_PROJECT_DIR="$T/proj" /bin/sh "$HOOK" >/dev/null 2>&1; echo $?)
check 2 "$log_rc" "a config, logging PATH: npm install is blocked"
check_contains "grep" "$(cat "$STUB_LOG")" "a config, logging PATH: grep is logged, so the stubs are in use"

rm -rf "$T"
require_min_assertions 88
report_and_exit
