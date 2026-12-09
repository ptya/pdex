# Scores /core-workflow:init against its own output contract: the Step 10 report block is in the
# final reply with every field filled, and every file the block says was written exists.
run=$1 reply=$2
[ -d "$run" ] && [ -f "$reply" ] || { echo "broken: no run directory or no reply file"; exit 2; }

fail() { echo "fail: $1"; exit 1; }

# Markdown emphasis, backticks and list or quote markers are formatting, not part of a label.
norm=$(tr -d '*`\r' <"$reply" | sed 's/^[[:space:]>_-]*//')
block=$(printf '%s\n' "$norm" | awk '/^Config:/ { on = 1 } on { print } on && /^Commit gate:/ { exit }')
[ -n "$block" ] || fail "no report block: the reply has no Config: line"

# field <label>: the values of the block's lines that start with "<label>:", one per line.
field() { printf '%s\n' "$block" | awk -v l="$1:" 'index($0, l) == 1 { print substr($0, length(l) + 1) }'; }

for label in Config Rules CLAUDE.md Hooks Stacks "Not tracked" "Commands left null" "Commit gate"; do
	printf '%s\n' "$block" | awk -v l="$label:" 'index($0, l) == 1 { f = 1 } END { exit !f }' ||
		fail "the report block has no $label: line"
	values=$(field "$label")
	printf '%s\n' "$values" | grep -q '^[[:space:]]*$' && fail "$label: has nothing after its label"
	# A template placeholder is {…}; a shell-style ${…} is not one.
	printf '%s\n' "$values" | grep -qE '(^|[^$])\{[^{}]*\}' && fail "$label: still holds a template placeholder"
done

[ -f "$run/.claude/workflow.config.json" ] || fail "Config: names .claude/workflow.config.json, which does not exist"
jq -e '.classifier == "typesafe" or .classifier == "none"' "$run/.claude/workflow.config.json" >/dev/null 2>&1 ||
	fail "the written config does not hold classifier as \"typesafe\" or \"none\""
[ -f "$run/CLAUDE.md" ] || fail "CLAUDE.md: reports a section written, but CLAUDE.md does not exist"
if ! field Hooks | grep -q 'not written'; then
	[ -f "$run/.claude/settings.json" ] || fail "Hooks: reports enabledPlugins written, but .claude/settings.json does not exist"
fi
rules=0
for p in $(field Rules | grep -vE 'removed|not rendered' | grep -oE '\.claude/rules/[A-Za-z0-9._-]+\.md'); do
	rules=$((rules + 1))
	[ -f "$run/$p" ] || fail "Rules: names $p, which does not exist"
done

echo "pass: all 8 report fields filled; config (classifier set), CLAUDE.md, settings.json and $rules rule file(s) exist"
exit 0
