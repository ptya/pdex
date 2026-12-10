#!/bin/sh
# Regression tests for hooks/hooks.json itself — the wiring, not any one hook's
# behavior.
#
# Why this file exists: a hook script created without the executable bit parses
# fine, passes its own behavior tests (they invoke it as `sh <path>`), and then
# fails at runtime on every single tool call with
# "/bin/sh: …: Permission denied". Nothing else in this suite or in
# CONTRIBUTING's checklist looked at file modes, so the whole change set went
# green while the plugin was broken for anyone who actually loaded it.
#
# Run directly: sh hooks/scripts/tests/hooks-wiring.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

PLUGIN_ROOT=$(cd ../../.. && pwd)
HOOKS_JSON="$PLUGIN_ROOT/hooks/hooks.json"

if [ ! -f "$HOOKS_JSON" ]; then
	echo "FAIL: hooks.json not found at $HOOKS_JSON"
	exit 1
fi

if jq empty "$HOOKS_JSON" 2>/dev/null; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: hooks.json is not valid JSON"
fi

# Every command string exactly as hooks.json wires it — the shell runs these, quotes and all.
raw_commands=$(jq -r '.hooks | to_entries[] | .value[] | .hooks[] | select(.type=="command") | .command' "$HOOKS_JSON" 2>/dev/null)

# The same commands as script paths: the quotes are shell syntax, not path. Left in, every name
# derived below would end in `"` and every existence check would miss.
wired=$(printf '%s\n' "$raw_commands" | tr -d '"')

if [ -z "$wired" ]; then
	fail=$((fail + 1))
	echo "FAIL: no command hooks found in hooks.json — did its shape change?"
fi

# A PATH with every ordinary tool EXCEPT jq — for the jq-less-silence assertion below. Built once,
# outside the loop, since it's the same for every wired hook.
NOJQ_DIR=$(mktemp -d)
nojq_missing=""
for tool in cat grep sed awk basename dirname printf tr cut head tail node; do
	resolved=$(command -v "$tool" 2>/dev/null)
	if [ -n "$resolved" ]; then ln -sf "$resolved" "$NOJQ_DIR/$tool"; else nojq_missing="$nojq_missing $tool"; fi
done
NOJQ_PROJECT_DIR=$(mktemp -d)

# Split on newlines only. Every wired command is a single quoted path today, but a
# command with an argument (`sh …/x.sh --flag`) would otherwise be word-split into
# bogus per-token failures and an inflated count.
OLD_IFS=$IFS
IFS='
'
count=0
for raw in $wired; do
	count=$((count + 1))
	path=$(printf '%s' "$raw" | sed "s|\${CLAUDE_PLUGIN_ROOT}|$PLUGIN_ROOT|g")
	name=$(basename "$path")

	if [ -f "$path" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: wired hook $name does not exist at $path"
		continue
	fi

	# The bit that actually broke: hooks.json runs these directly, so a
	# non-executable file dies with "Permission denied" on every tool call.
	if [ -x "$path" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: wired hook $name is not executable (chmod 755 it)"
	fi

	case $(head -n 1 "$path") in
		'#!'*)
			pass=$((pass + 1))
			;;
		*)
			fail=$((fail + 1))
			echo "FAIL: wired hook $name has no shebang on line 1"
			;;
	esac

	# Every wired hook must no-op cleanly without jq — not just exit 0, but silently: a bare `jq`
	# call with no guard leaks "jq: command not found" to stderr on every tool call in a project
	# that doesn't have jq installed. /bin/sh by absolute path: the PATH assignment governs the
	# lookup of the command it prefixes too, so a bare `sh` here would fail to resolve and exit 127
	# whatever the hook does.
	if [ -n "$nojq_missing" ]; then
		echo "SKIP: jq-less silence check for $name — missing tools on this system:$nojq_missing"
	else
		stderr_out=$(printf '%s' '{}' \
			| PATH="$NOJQ_DIR" CLAUDE_PROJECT_DIR="$NOJQ_PROJECT_DIR" /bin/sh "$path" 2>&1 >/dev/null)
		rc=$?
		if [ "$rc" = "0" ] && [ -z "$stderr_out" ]; then
			pass=$((pass + 1))
		else
			fail=$((fail + 1))
			echo "FAIL: wired hook $name must exit 0 and stay silent on stderr without jq"
			echo "  exit: $rc, stderr: $stderr_out"
		fi
	fi
done
IFS=$OLD_IFS

if [ "$count" -ge 6 ]; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: expected at least 6 wired hooks, found $count — did an entry get dropped?"
fi

# --- ${CLAUDE_PLUGIN_ROOT} is quoted, or the hook is in exec form ---
# Unquoted, a plugin root with a space splits and the hook dies with "No such file" on every tool
# call. Conservative: a placeholder outside a pair of `"` fails, even a single-quoted or escaped one.
unquoted_root=$(jq -r '
	[.hooks | .. | objects | select(.type? == "command")]
	| map(select(has("args") | not) | .command | strings
		| select(split("\"") | to_entries | map(select(.key % 2 == 0) | .value
			| test("\\$\\{?CLAUDE_PLUGIN_ROOT")) | any))
	| .[]' "$HOOKS_JSON" 2>/dev/null)
rc=$?
check 0 "$rc" "the placeholder-quoting scan reads hooks.json"
check "" "$unquoted_root" \
	"every command hook quotes \${CLAUDE_PLUGIN_ROOT} (\"\${CLAUDE_PLUGIN_ROOT}/…\") or uses exec form (args)"

# The plugin's own validator states the same rule; where the binary exists, hold hooks.json to it too.
if command -v claude >/dev/null 2>&1; then
	validated=$(claude plugin validate "$PLUGIN_ROOT" 2>&1)
	check_contains "Validating hooks" "$validated" "claude plugin validate reached hooks.json"
	check_absent "without quotes" "$validated" \
		"claude plugin validate finds no unquoted \${CLAUDE_PLUGIN_ROOT} in a command hook"
else
	echo "SKIP: claude plugin validate quoting check — no claude binary on PATH"
fi

# --- Every wired command runs from a plugin root whose path contains a space ---
# The check above reads the string; this runs it through `sh -c`, both with the shell expanding the
# placeholder from the environment and with it substituted into the text first.
SPACED_PARENT=$(mktemp -d "${TMPDIR:-/tmp}/hooks-wiring-space.XXXXXX") || exit 1
SPACED_ROOT="$SPACED_PARENT/plugin root with spaces"
mkdir -p "$SPACED_ROOT"
cp -R "$PLUGIN_ROOT/hooks" "$PLUGIN_ROOT/skills" "$SPACED_ROOT/"
SPACED_PROJECT=$(mktemp -d)
spaced_count=0
IFS='
'
for raw in $raw_commands; do
	IFS=$OLD_IFS
	spaced_count=$((spaced_count + 1))
	name=$(printf '%s' "$raw" | tr -d '"' | sed 's#.*/##')

	stderr_out=$(printf '%s' '{}' \
		| CLAUDE_PLUGIN_ROOT="$SPACED_ROOT" CLAUDE_PROJECT_DIR="$SPACED_PROJECT" sh -c "$raw" 2>&1 >/dev/null)
	rc=$?
	check 0 "$rc" "wired hook $name runs from a spaced plugin root (placeholder expanded by the shell) — stderr: $stderr_out"

	substituted=$(printf '%s' "$raw" | awk -v root="$SPACED_ROOT" '{
		out = ""; s = $0; tok = "${CLAUDE_PLUGIN_ROOT}"
		while ((i = index(s, tok)) > 0) { out = out substr(s, 1, i - 1) root; s = substr(s, i + length(tok)) }
		print out s }')
	stderr_out=$(printf '%s' '{}' \
		| CLAUDE_PLUGIN_ROOT="$SPACED_ROOT" CLAUDE_PROJECT_DIR="$SPACED_PROJECT" sh -c "$substituted" 2>&1 >/dev/null)
	rc=$?
	check 0 "$rc" "wired hook $name runs from a spaced plugin root (placeholder substituted into the text) — stderr: $stderr_out"
done
IFS=$OLD_IFS
[ "$spaced_count" -ge 6 ]
check 0 $? "the spaced-root run covered every wired hook (ran $spaced_count)"
rm -rf "$SPACED_PARENT" "$SPACED_PROJECT"

# A sourced library must never be wired as a hook: it has no shebang contract
# and running it would be a no-op that silently replaces real behavior.
for lib in "$PLUGIN_ROOT"/hooks/scripts/lib-*.sh; do
	[ -f "$lib" ] || continue
	name=$(basename "$lib")
	if printf '%s' "$wired" | grep -q "$name"; then
		fail=$((fail + 1))
		echo "FAIL: $name is a sourced library but is wired in hooks.json"
	else
		pass=$((pass + 1))
	fi
done

# --- Both directions of the wiring, and a test for each script ---
# The count floor above catches a DROPPED entry. The opposite case — a script that ships but is wired
# nowhere — looked identical to a healthy tree: the file exists, parses, has a test, and never runs.
# `verify-summarize.mjs` is the documented exception: a wired script invokes it, so it is reachable
# without being wired itself, and that is what the second branch accepts.
#
# This file has already cd'd into its own directory, so paths here are relative to it on purpose:
# `$0` still holds the caller's path and dirname'ing it after the cd resolves against the wrong root.

wired_names=$(printf '%s\n' "$wired" | sed 's#.*/##' | sort -u)

for script in ../*.sh ../*.mjs; do
	[ -f "$script" ] || continue
	name=$(basename "$script")
	case "$name" in lib-*) continue ;; esac

	if printf '%s\n' "$wired_names" | grep -qxF "$name"; then
		pass=$((pass + 1))
	else
		# A mention is not an invocation: a comment or TODO naming the script counted, which let an
		# orphan ship as "reachable". Comment lines are stripped before the match.
		invoked_by=""
		for w in $wired_names; do
			[ -f "../$w" ] || continue
			grep -v '^[[:space:]]*#' "../$w" | grep -qF "$name" && invoked_by="$w"
		done
		if [ -n "$invoked_by" ]; then
			pass=$((pass + 1))
		else
			fail=$((fail + 1))
			echo "FAIL: $name is neither wired in hooks.json nor invoked by a wired script"
		fi
	fi

	# The same forcing function the skills' bundled scripts have: the test file's name is derived
	# from the script's, so a new hook with no tests names a file that isn't there.
	base=${name%.*}
	if [ -f "$base.test.sh" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $name has no $base.test.sh next to this file"
	fi
done

# --- The copied `heredoc_strip` stays one function, not three that drift ---
# CONTRIBUTING ("Hook mechanics you must know") says to COPY this pass rather than re-derive it,
# because every trap inside it — the quote-aware scan, the `<<<` step-over — was a shipped false
# positive. Copying is the rule; copies silently diverging is the failure that rule invites, and a
# divergence shows up as one hook blocking a command its neighbour allows. Compared as text, so a
# fix applied to one copy and not the others is a failure here rather than a bug report later.
hd_bodies=$(mktemp -d "${TMPDIR:-/tmp}/hooks-wiring-hd.XXXXXX") || exit 1
hd_files=""
hd_count=0
for hook_script in ../*.sh; do
	[ -f "$hook_script" ] || continue
	grep -q '^heredoc_strip() {' "$hook_script" || continue
	hd_count=$((hd_count + 1))
	hd_name=$(basename "$hook_script")
	hd_files="$hd_files $hd_name"
	awk '/^heredoc_strip\(\) \{$/ { inf = 1 } inf { print } /^\}$/ { if (inf) exit }' \
		"$hook_script" > "$hd_bodies/$hd_name"
done

# Vacuity guard: the comparison below passes trivially on one copy or none, and "none" is exactly
# what a rename or a refactor into a shared file produces. Consolidating them is a fine change —
# it just has to come with this assertion, and with CONTRIBUTING's rule, updated to match.
if [ "$hd_count" -ge 2 ]; then
	pass=$((pass + 1))
else
	fail=$((fail + 1))
	echo "FAIL: expected at least two hooks carrying heredoc_strip, found $hd_count:$hd_files"
	echo "  comparing fewer than two is vacuous — update this assertion if they were consolidated"
fi

if [ "$hd_count" -ge 2 ]; then
	hd_first=""
	hd_differ=""
	for hd_file in "$hd_bodies"/*; do
		if [ -z "$hd_first" ]; then
			hd_first="$hd_file"
			continue
		fi
		cmp -s "$hd_first" "$hd_file" || hd_differ="$hd_differ $(basename "$hd_file")"
	done
	if [ -z "$hd_differ" ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: heredoc_strip differs from $(basename "$hd_first") in:$hd_differ"
		echo "  the copies are deliberate; their diverging is not — apply the fix to all of them"
	fi
fi
rm -rf "$hd_bodies"

rm -rf "$NOJQ_DIR" "$NOJQ_PROJECT_DIR"

report_and_exit
