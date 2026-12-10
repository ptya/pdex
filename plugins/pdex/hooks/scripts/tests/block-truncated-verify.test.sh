#!/bin/sh
# Regression tests for ../block-truncated-verify.sh
# Run directly: sh hooks/scripts/tests/block-truncated-verify.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../block-truncated-verify.sh"
DASH=$(command -v dash 2>/dev/null)

T=$(mktemp -d "${TMPDIR:-/tmp}/block-truncated-verify-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
unset PDEX_SCOPE_FILES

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

# ─── BLOCK: exit-code-masking patterns on a verification command ───────────

assert_exit "piped through tail" "$HOOK" \
	"pnpm check 2>&1 | tail -60" 2

assert_exit "piped through grep" "$HOOK" \
	"pnpm check 2>&1 | grep -i error" 2

assert_exit "piped through head" "$HOOK" \
	"pnpm --filter e2e test 2>&1 | head -20" 2

assert_exit "redirected to a file (stdout+stderr)" "$HOOK" \
	"pnpm check > out.txt 2>&1" 2

assert_exit "stderr redirected to a named file" "$HOOK" \
	"pnpm check 2>err.log" 2

assert_exit "appended to a file" "$HOOK" \
	"pnpm check >> out.txt" 2

assert_exit "trailing ; echo masks exit code" "$HOOK" \
	"pnpm check; echo done" 2

assert_exit "trailing ; cat masks exit code (redirect-then-read-separately, same call)" "$HOOK" \
	"pnpm check > out.txt; cat out.txt" 2

assert_exit "trailing || true masks exit code" "$HOOK" \
	"pnpm check || true" 2

assert_exit "trailing || exit 0 masks exit code" "$HOOK" \
	"pnpm test || exit 0" 2

# ─── ALLOW: safe patterns that must never be blocked ────────────────────────

assert_exit "bare check command" "$HOOK" \
	"pnpm check" 0

assert_exit "unrelated command piped to tail (no verify keyword)" "$HOOK" \
	"git log --oneline | tail -5" 0

assert_exit "pipefail escape hatch" "$HOOK" \
	"bash -c 'set -o pipefail; pnpm check 2>&1 | tail -60'" 0

assert_exit "vitest run single file, no pipe" "$HOOK" \
	"pnpm vitest run src/lib/path/to/test.ts" 0

assert_exit "redirected to /dev/null (intentional discard, not read-later)" "$HOOK" \
	"pnpm check > /dev/null 2>&1" 0

assert_exit "cd chained with &&, check is last" "$HOOK" \
	"cd apps/web && pnpm check" 0

assert_exit "check chained with && echo, safe (&& never masks a failure)" "$HOOK" \
	"pnpm check && echo passed" 0

assert_exit "commit message that happens to contain the word 'test'" "$HOOK" \
	"git commit -m test" 0

# ─── ALLOW: quoted-argument DATA must not be analyzed as shell syntax ────────
# A git commit message is data; the < > ; | inside it are literal, not
# redirects/chains/pipes. Regression for the false-positive where a verify
# token plus a `<…@…>` trailer in the message body got blocked.

assert_exit "commit body with tool token + <…> trailer (the reported false-positive)" "$HOOK" \
	'git commit -m "style: apply prettier repo-wide" -m "enforces prettier at the repo root" -m "Co-Authored-By: X <noreply@anthropic.com>"' 0

assert_exit "commit body packing tool token + ; | > < prose all inside quotes" "$HOOK" \
	'git commit -m "fix: pnpm check output; piped | to tail > log <noreply@anthropic.com>"' 0

assert_exit "single-quoted commit body with masking-looking prose" "$HOOK" \
	"git commit -m 'chore: run pnpm check | tail; then eslint || true'" 0

# ─── STILL BLOCK: real masking outside quotes, even alongside quoted data ────
# Neutralizing quoted text must not weaken detection of genuine masks.

assert_exit "redirect to a quoted filename (> is outside the quotes)" "$HOOK" \
	'pnpm check > "out.txt"' 2

assert_exit "benign quoted echo, then a genuine masking pipe outside quotes" "$HOOK" \
	'echo "starting eslint" && eslint . | tail -20' 2

# ─── ALLOW: a keyword in a PATH or FILENAME is not a verification run ────────
# Every one of these was blocked in real use. The keyword list matches
# substrings, so a script whose name merely contains one read as a verification
# command, and any pipe/redirect/chain elsewhere on the line then blocked it.

assert_exit "running a script whose filename contains a keyword, piped to tail" "$HOOK" \
	"sh hooks/scripts/tests/record-check-pass.test.sh 2>&1 | tail -30" 0

assert_exit "invoking a hook script with redirects captured to files" "$HOOK" \
	'printf "%s" "{}" | CLAUDE_PROJECT_DIR=/p sh hooks/scripts/check-before-commit.sh >out 2>err' 0

assert_exit "hook script invocation followed by ; echo" "$HOOK" \
	'printf "%s" "{}" | sh hooks/scripts/record-check-pass.sh; echo "exit=$?"' 0

assert_exit "grepping FOR a keyword, piped to grep -v" "$HOOK" \
	'grep -rn "check-freshness\|record-check-pass" --include="*.md" . | grep -v node_modules' 0

assert_exit "listing a config file with a fallback echo" "$HOOK" \
	'ls .claude/workflow.config.json 2>/dev/null || echo "(absent)"' 0

# The other half of the path trade-off, pinned deliberately: a real tool invoked
# through its path is not gated either. Bare-word forms below still are.
assert_exit "a tool invoked by path is not gated (documented trade-off)" "$HOOK" \
	'./node_modules/.bin/vitest run | tail -20' 0

# ─── ALLOW: a keyword inside an OPTION is not a tool name ───────────────────
# A tool is never named by a flag, but plenty of flags carry these words. Every
# one of these was blocked in real use — the last one while committing this hook.
assert_exit "git log --format=%B piped to head" "$HOOK" \
	'git log -2 --format=%B | head -20' 0

assert_exit "git log --format with a space-separated value" "$HOOK" \
	'git log --format %s | head -5' 0

assert_exit "git log --grep=check piped" "$HOOK" \
	'git log --grep=check --oneline | head -10' 0

assert_exit "git diff --stat piped to tail" "$HOOK" \
	'git diff --cached --stat | tail -3' 0

# The documented other half: a runner named only in a flag isn't gated either.
assert_exit "a runner named only by a flag is not gated (documented trade-off)" "$HOOK" \
	'node --test | tail -20' 0

# ...but an option next to a bare tool name changes nothing.
assert_exit "options around a bare tool name still block" "$HOOK" \
	'pnpm --silent check --no-color | tail -20' 2

# ─── ALLOW: heredoc BODIES are data being written, not shell syntax ──────────

assert_exit "writing a script whose body mentions a keyword and redirects" "$HOOK" \
	"cat > probe.sh <<'SH'
run() { sh check-thing.sh >out 2>err; }
echo \"pnpm check | tail\"
SH" 0

assert_exit "heredoc opener keeps its own trailing redirect visible" "$HOOK" \
	"cat <<'EOF' > notes.txt
some prose about pnpm check
EOF" 0

# ─── STILL BLOCK: the trade-off must not open a hole ─────────────────────────

assert_exit "bare tool name with a path argument, piped to tail" "$HOOK" \
	"eslint src/lib/thing.ts | tail -5" 2

assert_exit "real masked verification on a line AFTER a heredoc block" "$HOOK" \
	"cat > f.txt <<'EOF'
just data
EOF
pnpm check | tail -20" 2

assert_exit "keyword as a bare word still blocks when redirected" "$HOOK" \
	"pnpm typecheck > tc.log" 2

assert_exit "a wrapper that keeps the tool name bare still blocks" "$HOOK" \
	"mise exec -- pnpm check 2>&1 | tail -20" 2

assert_exit "bare tool name after a filtering flag with a path value still blocks" "$HOOK" \
	"pnpm --filter @scope/pkg vitest run src/a.test.ts | tail -5" 2

# The heredoc view must not be fooled into setting a delimiter that never
# arrives — that drops every LATER line as body, and the masked verification two
# lines down sails through. Both of these did.
assert_exit "a quoted <<WORD in prose must not blind the heredoc view" "$HOOK" \
	'echo "mentions <<EOF in prose"
pnpm check | tail -20' 2

assert_exit "a herestring is not a heredoc opener" "$HOOK" \
	'grep -q x <<<yes
pnpm check | tail -20' 2

# An opener INSIDE a quoted region keeps its body, and that is correct: the
# `commit` skill's own message form is quoted data, not a verification run.
assert_exit "a commit message body that mentions a keyword and a pipe is allowed" "$HOOK" \
	'git commit -m "$(cat <<'"'"'EOF'"'"'
subject line

body mentions pnpm check | tail
EOF
)"' 0

# ─── A shell COMMENT is prose, in both views ──────────────────────────────
# A comment can supply the keyword that makes an innocent pipeline look like a verification run
# (kw_cmd), or the metacharacter that makes a real one look masked (safe_cmd). Both directions
# below, each paired with the same line minus the comment so a pass can't come from the pipeline
# being allowed anyway.

assert_exit "a comment's keyword does not make a plain pipeline a verification run" "$HOOK" \
	'# build a config
ls -l | sed -n 1p' 0

assert_exit "…and the same pipeline without the comment is allowed too" "$HOOK" \
	'ls -l | sed -n 1p' 0

assert_exit "a comment's keyword is inert at end of line as well" "$HOOK" \
	'ls -l | sed -n 1p   # check the first entry' 0

assert_exit "a trailing comment's redirect is not a redirect" "$HOOK" \
	'pnpm check   # writes > out.txt when it fails' 0

assert_exit "a comment on its own line cannot mask the command above it" "$HOOK" \
	'pnpm check
# compare with tsc | tail' 0

# The `#` has to START a word. This case is the one that proves it: drop that condition and the
# line truncates at `x#y`, taking the real `| tail` with it and ALLOWING a masked run. A `$#`
# written before the pipe does not prove it — the pipe survives the truncation either way.
assert_exit "a # inside a token does not begin a comment, so the pipe after it still blocks" "$HOOK" \
	'pnpm check --reporter=x#y | tail -20' 2

assert_exit "a quoted # is data, not a comment, so the real pipe still blocks" "$HOOK" \
	'pnpm check -m "issue #42" | tail -20' 2

assert_exit "a real verification command after a comment line still blocks" "$HOOK" \
	'# run the suite
pnpm check | tail -20' 2

# ─── case 4: a quiet command ends the line, and the harness hides its exit status ───

assert_exit "a bare grep -q, keyword or not, blocks" "$HOOK" \
	"grep -q goodbye src/bye.txt" 2
assert_exit "…after cd &&, since the last command owns the status" "$HOOK" \
	"cd apps/web && grep -q y f" 2
assert_exit "…at the end of a pipe" "$HOOK" \
	"ls | grep -q x" 2
assert_exit "a clustered q flag counts" "$HOOK" \
	"grep -qE 'a|b' f" 2
assert_exit "--quiet counts" "$HOOK" \
	"grep --quiet x f" 2
assert_exit "rg -q blocks" "$HOOK" \
	"rg -q x" 2
assert_exit "test blocks" "$HOOK" \
	"test -f a" 2
assert_exit "[ ] blocks" "$HOOK" \
	"[ -f a ]" 2
assert_exit "negation and a subshell do not hide it" "$HOOK" \
	"! (test -f a)" 2
assert_exit "an env assignment does not hide it" "$HOOK" \
	"FOO=1 grep -q x f" 2
assert_exit "git diff --quiet blocks" "$HOOK" \
	"git -C x diff --quiet" 2
assert_exit "a 2>&1 does not split the command" "$HOOK" \
	"grep -q x f 2>&1" 2
assert_exit "the suggested fix is allowed" "$HOOK" \
	"grep -q x f && echo pass" 0
assert_exit "…and a keyword in it does not trip case 3" "$HOOK" \
	"grep -q check f && echo pass" 0
assert_exit "a grep that prints its answer is allowed" "$HOOK" \
	"grep -c x f" 0
assert_exit "grep -s only silences errors" "$HOOK" \
	"grep -s x f" 0
assert_exit "cmp -s is reported as the failure it is" "$HOOK" \
	"cmp -s a b" 0
assert_exit "a quiet command inside an if is not the last command" "$HOOK" \
	"if grep -q x f; then echo y; fi" 0
assert_exit "a quoted one is data" "$HOOK" \
	'git commit -m "test -f in a message"' 0
assert_exit "a heredoc body is data" "$HOOK" \
	'cat <<EOF > f.txt
grep -q x f
EOF' 0
assert_exit "a script named test is not test" "$HOOK" \
	"./test.sh" 0
assert_exit "an option spelled with q is not the q flag" "$HOOK" \
	"grep -r --include=*.q x ." 0

# ─── ALLOW: a keyword that a LOOKUP command names is not being run ─────────
# `command -v tsc` and `which tsc` ask where tsc is; nothing runs it. Both were blocked in real use.
assert_exit "a keyword named by command -v is not a verification run" "$HOOK" \
	'command -v claude; claude --version; ls /tmp; command -v tsc || echo "no global typescript"' 0
assert_exit "a keyword named by which is not a verification run" "$HOOK" \
	'which claude tsc | head' 0
assert_exit "…nor by type" "$HOOK" \
	'type -a tsc | head -1' 0
assert_exit "…nor inside a command substitution" "$HOOK" \
	'ls -l $(which tsc) | head' 0

# ─── STILL BLOCK: the lookup ends at its own command ─────────────────────────
assert_exit "a real run after a lookup, past &&, still blocks" "$HOOK" \
	'command -v tsc && tsc --noEmit | tail' 2
assert_exit "a lookup glued to a pipe ends there" "$HOOK" \
	'which tsc|tsc --noEmit|tail' 2
assert_exit "command without -v runs its argument" "$HOOK" \
	'command tsc --noEmit | tail' 2
assert_exit "a lookup word in argument position is not a lookup" "$HOOK" \
	'make type check | tail' 2

# ─── ALLOW: a redirect belongs to the command it is written on ───────────────
# Both were blocked in real use: the `>` is the file-writer's, and tsc's output goes to stdout.
assert_exit "an earlier command's redirect is not the verification's" "$HOOK" \
	'cat > /tmp/x/tsconfig.json <<EOF
{"compilerOptions": {}}
EOF
npx -y -p typescript@5.6.3 tsc -p /tmp/x/tsconfig.json' 0
assert_exit "…on one line, across &&" "$HOOK" \
	"printf '{}' > /tmp/x/t.json && npx tsc -p /tmp/x/t.json" 0

# ─── STILL BLOCK: the verification command's own redirect ────────────────────
assert_exit "the verification command's own redirect still blocks" "$HOOK" \
	'npx tsc -p x > out.txt' 2
assert_exit "a redirect on a continuation line is still the command's" "$HOOK" \
	'pnpm check \
  > out.txt' 2
assert_exit "a group's redirect is the group's" "$HOOK" \
	'{ pnpm check; } > out.txt' 2
# The group cases with a `;` also trip case 3; with no `;`, only the group rule catches it.
assert_exit "a newline-separated group's redirect is the group's" "$HOOK" \
	'{
pnpm check
} > out.txt' 2
assert_exit "a subshell's redirect is the subshell's" "$HOOK" \
	'(pnpm check; echo) > out.txt' 2
assert_exit "a loop's redirect is the loop's" "$HOOK" \
	'for d in a b; do pnpm check; done > out.txt' 2
assert_exit "a /dev/null elsewhere no longer excuses the verification's redirect" "$HOOK" \
	'ls 2>/dev/null; pnpm check > out.txt' 2

# ─── kw_cmd reads words where the shell does ─────────────────────────────────
# A redirect's target, a command-position assignment and a herestring word are data; a word ends at
# an unquoted ; | & ( ) or backtick; a backslash escapes the next character outside quotes.
assert_exit "a keyword glued to its own redirect is still the run's" "$HOOK" \
	'pnpm test>out.txt' 2
assert_exit "…and with a stderr redirect glued on" "$HOOK" \
	'pnpm lint 2>&1>lint.log' 2
assert_exit "a redirect target named like a keyword is a file, not a run" "$HOOK" \
	'git diff --stat > build' 0
assert_exit "a herestring word is data" "$HOOK" \
	'cat <<< test | head -1' 0
assert_exit "a command-position assignment's value is data" "$HOOK" \
	'NODE_ENV=test node app.js | tail -5' 0
assert_exit "…and the command after the assignment is still read" "$HOOK" \
	'CI=true pnpm test | tail -5' 2
assert_exit "…as is a command substitution inside the assignment" "$HOOK" \
	'out=$(tsc --noEmit); echo "$out" | tail' 2
assert_exit "a filename glued to ; is still a filename" "$HOOK" \
	'cat a.test.sh; ls | head' 0
assert_exit "…and glued to a closing paren" "$HOOK" \
	'(cat a.test.sh) | head' 0
assert_exit "an escaped quote opens no quoted region, so the pipe after it still blocks" "$HOOK" \
	'echo \"done\"; pnpm test | tail -1' 2

# A comment is prose to every view: its apostrophe opens no quote, its <<WORD sets no delimiter.
assert_exit "an apostrophe in a comment does not hide the next line's masked run" "$HOOK" \
	"true # it's fine
pnpm test | tail -1" 2
assert_exit "a heredoc opener in a comment does not hide the next line's masked run" "$HOOK" \
	'# use <<EOF here
pnpm test | tail -1' 2

# /dev/null excuses only the redirects that go to it.
assert_exit "stdout to a file beside stderr to /dev/null still blocks" "$HOOK" \
	'tsc --noEmit > /tmp/tsc.txt 2>/dev/null' 2
assert_exit "…in either order" "$HOOK" \
	'pnpm test 2>/dev/null > out.log' 2
assert_exit "every redirect to /dev/null is a discard" "$HOOK" \
	'pnpm test >/dev/null 2>/dev/null' 0
assert_exit "…and so is &>/dev/null" "$HOOK" \
	'pnpm check &>/dev/null' 0

# A keyword is a tool name only as the program, or as an argument of a program that runs scripts.
assert_exit "grep for a keyword is no verification run" "$HOOK" \
	'grep -rn check .github/ | head' 0
assert_exit "…nor rg" "$HOOK" \
	'rg -n typecheck . | head' 0
assert_exit "…nor a directory named like one" "$HOOK" \
	'rm -rf build && ls | head' 0
assert_exit "a runner's script argument still blocks" "$HOOK" \
	'make check | tail' 2
assert_exit "…as does the tool as the program" "$HOOK" \
	'vitest run | tail' 2

# ─── A pipe counts only in the verification command's own pipeline ───────────
assert_exit "a bare run piped to tail blocks" "$HOOK" \
	'pnpm check | tail' 2
assert_exit "a formatter in check mode is a verification run" "$HOOK" \
	'pnpm prettier --check . | tail -3' 2
assert_exit "a runner's tool piped to head blocks" "$HOOK" \
	'npx eslint . | head' 2
assert_exit "a subshell's pipe is the subshell's" "$HOOK" \
	'(pnpm check) | tail' 2
assert_exit "a newline-separated group's pipe is the group's" "$HOOK" \
	'{
pnpm check
} | tail' 2
assert_exit "a filter on a later command is that command's" "$HOOK" \
	'pnpm check && grep -n x log | tail -4' 0

# ─── A command run with --write or --fix writes files and verifies nothing ───
assert_exit "a formatter writing files, then another command" "$HOOK" \
	'pnpm exec prettier --write a.md b.md >/dev/null 2>&1; git status --short' 0
assert_exit "a linter fixing files, piped to tail" "$HOOK" \
	'npx eslint --fix src | tail -5' 0
assert_exit "-w is pnpm's workspace flag, not a write" "$HOOK" \
	'pnpm -w check | tail' 2
assert_exit "a write option on a continuation line is the command's" "$HOOK" \
	'pnpm exec prettier \
  --write . | tail -3' 0
assert_exit "a comment's trailing backslash continues nothing" "$HOOK" \
	'# a comment \
pnpm check | tail' 2
assert_exit "a write option ends at its own command" "$HOOK" \
	'prettier --write . && eslint . | tail' 2
assert_exit "a write option in a comment is prose" "$HOOK" \
	'pnpm check > out.txt   # not --fix' 2
assert_exit "a heredoc write, a formatter write, then a filtered grep" "$HOOK" \
	'cd /work/client-app && python3 - <<'"'"'EOF'"'"'
p='"'"'docs/tasks/index.md'"'"'; s=open(p).read()
s=s.replace('"'"'- [ ] Policy and review criteria'"'"','"'"'- [x] Policy and review criteria'"'"',1); open(p,'"'"'w'"'"').write(s)
p='"'"'docs/tasks/code-comments.md'"'"'; s=open(p).read()
import re
s=re.sub(r'"'"'(\| C-1 +\| — +\| P1, P2 +\| )yes( +\|)'"'"', lambda m: m.group(1)+'"'"'done'"'"'+m.group(2)[1:] if False else m.group(1)+'"'"'done'"'"'+'"'"' '"'"'*(len('"'"'yes'"'"')-len('"'"'done'"'"')+len(m.group(2))-1)+'"'"'|'"'"', s)
s=re.sub(r'"'"'(\| C-2 +\| P1 +\| P3, P4 +\| )after C-1( +)\|'"'"', lambda m: m.group(1)+'"'"'yes'"'"'+'"'"' '"'"'*(len('"'"'after C-1'"'"')-3+len(m.group(2)))+'"'"'|'"'"', s)
s=s.replace('"'"'Frontier: C-1 can start now.'"'"','"'"'Frontier: C-2.'"'"')
open(p,'"'"'w'"'"').write(s)
EOF
pnpm exec prettier --write docs/tasks/code-comments.md docs/tasks/index.md >/dev/null 2>&1; grep -n '"'"'C-1 \|C-2 \|Frontier'"'"' docs/tasks/code-comments.md | tail -4; git status --short' 0

# ─── A new line ends a command as ';' does: the last line's command owns the exit code ───
assert_exit "a command on the line after the run" "$HOOK" \
	'pnpm test
echo done' 2
assert_exit "an exit-code echo on the line after the run" "$HOOK" \
	'pnpm test
echo "exit $?"' 2
assert_exit "a command after the run's line, past a cd line" "$HOOK" \
	'cd app
pnpm check
true' 2
assert_exit "a command on the line after an && chain" "$HOOK" \
	'pnpm test && echo ok
echo done' 2
assert_exit "the run on the last line" "$HOOK" \
	'cd app
pnpm check' 0
assert_exit "the run followed by a trailing new line" "$HOOK" \
	'pnpm test
' 0
assert_exit "the run followed by blank and comment-only lines" "$HOOK" \
	'pnpm test

# done
' 0
assert_exit "the run continued onto the last line" "$HOOK" \
	'pnpm vitest \
  run' 0
assert_exit "an && chain on the last line" "$HOOK" \
	'cd app
pnpm check && echo passed' 0
assert_exit "a subshell over several lines, the run last inside it" "$HOOK" \
	'(
cd app
pnpm test
)' 0
assert_exit "a brace group over several lines, the run last inside it" "$HOOK" \
	'{
cd app
pnpm test
}' 0
assert_exit "a one-line for loop whose body is the run" "$HOOK" \
	'for p in a b; do pnpm --filter $p test; done' 0
assert_exit "a command on the line after a subshell holding the run" "$HOOK" \
	'(
pnpm test
)
echo done' 2
assert_exit "a command after the run and ';'" "$HOOK" \
	'pnpm test; true' 2
assert_exit "a subshell holding the run, its closer redirected" "$HOOK" \
	'(
cd app
pnpm test
) 2>&1' 0
assert_exit "a subshell holding the run, its closer piped to tee" "$HOOK" \
	'(
pnpm test
) | tee log' 0
assert_exit "an if with an else branch, the run in the then branch" "$HOOK" \
	'if [ -f a ]; then
pnpm test
else
echo skip
fi' 0
assert_exit "the run as an if condition, another command in its body" "$HOOK" \
	'if pnpm test; then echo ok; fi' 2
assert_exit "a subshell holding the run, its closer followed by &&" "$HOOK" \
	'(
  cd web
  pnpm test
) && echo ok' 0
assert_exit "an if holding the run, its fi followed by &&" "$HOOK" \
	'if [ -d x ]; then pnpm test; fi && echo ok' 0
assert_exit "an if with an else branch, then the run masked by || true" "$HOOK" \
	'if [ -f a ]; then
echo a
else
echo b
fi
pnpm test || true' 2

assert_exit "empty command" "$HOOK" \
	"" 0

# ─── The hook acts only in a project with a config, found through the lookup ───
ACT_JSON=$(jq -n '{tool_name: "Bash", tool_input: {command: "pnpm check | tail -20"}}')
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
	check_contains "BLOCKED: verification command piped through tail/head/sed/awk/grep" "$HOOK_ERR" "$1: stderr is the refusal"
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
put_config "$T/off" project '{"hooks":{"block-truncated-verify":false}}'
put_config "$T/str" project '{"hooks":{"block-truncated-verify":"false"}}'
put_config "$T/other" project '{"hooks":{"verify-summarize-gate":false,"turn-cap":false}}'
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
expect_idle "hooks.block-truncated-verify false"
run_in "$T/str"
expect_acts 'hooks.block-truncated-verify "false"'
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
check "" "$(grep -xE 'jq|grep|awk|sed' "$STUB_LOG")" "neither config, logging PATH: none of jq, grep, awk and sed starts"
: >"$STUB_LOG"
run_in "$PROJ" "$LOGBIN"
expect_acts "a config, logging PATH"
check_contains "awk" "$(cat "$STUB_LOG")" "a config, logging PATH: awk is logged, so the stubs are in use"

rm -rf "$T"
require_min_assertions 183
report_and_exit
