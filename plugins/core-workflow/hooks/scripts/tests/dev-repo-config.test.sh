#!/bin/sh
# The workflow config this repository keeps by hand at its root, `.claude/workflow.config.json`:
# valid, complete, a decided switch for every hook, and lead-gate prefixes that name real paths.
#
# The config lives at the repo root, outside plugins/, so a consumer's cache never holds it; this
# test no-ops there. It lives here because run-all.sh is the one command CONTRIBUTING says to run.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGIN=$(cd "$TESTS_DIR/../../.." && pwd)
ROOT=$(cd "$TESTS_DIR/../../../../.." && pwd)
CONFIG="$ROOT/.claude/workflow.config.json"

# The repo root is present only when the plugin sits at plugins/core-workflow under a marketplace.
if [ ! -f "$ROOT/.claude-plugin/marketplace.json" ] || [ "$(cd "$ROOT/plugins/core-workflow" 2>/dev/null && pwd)" != "$PLUGIN" ]; then
	report_and_exit
	exit $?
fi

[ -f "$CONFIG" ]
check 0 "$?" "the repo keeps .claude/workflow.config.json"
jq -e 'type == "object"' "$CONFIG" >/dev/null 2>&1
check 0 "$?" "the config is one JSON object"

out=$(sh "$PLUGIN/skills/init/scripts/validate-config.sh" --config "$CONFIG" --plugin-root "$PLUGIN" \
	--stacks-dir "$PLUGIN/skills/init/stacks" 2>&1)
check 0 "$?" "validate-config.sh accepts the config"
check "missing_fields: 0" "$(printf '%s\n' "$out" | grep '^missing_fields:')" \
	"validate-config.sh finds no missing field"

out=$(sh "$PLUGIN/skills/init/scripts/hook-switches.sh" check --config "$CONFIG" 2>&1)
check 0 "$?" "hook-switches.sh check reads the config"
check "" "$(printf '%s\n' "$out" | grep '^missing:')" "every hook's switch is decided in the config"
check "" "$(printf '%s\n' "$out" | grep '^unknown:')" "the config holds no switch of a hook that does not exist"

check "" "$(jq -r '.hooks // {} | to_entries[]
	| select(.key != "capExemptAgentTypes" and .key != "leadCommands" and (.value | type) != "boolean") | .key' \
	"$CONFIG" 2>&1)" "every switch under hooks is a boolean"

# An entry's path word is its first word holding a /; an entry ending in / names a folder.
bad=""
entries=$(jq -r '.hooks.leadCommands // [] | .[]' "$CONFIG" 2>/dev/null)
while IFS= read -r entry; do
	[ -n "$entry" ] || continue
	path=""
	for word in $entry; do
		case $word in */*) path=$word; break ;; esac
	done
	case $entry in
		*/) [ -n "$path" ] && [ -d "$ROOT/$path" ] || bad="$bad [$entry]" ;;
		*) [ -n "$path" ] && [ -f "$ROOT/$path" ] || bad="$bad [$entry]" ;;
	esac
done <<EOF
$entries
EOF
check "" "$bad" "every leadCommands entry names a file, or a folder when it ends in /, in the repo"

check "null null" "$(jq -r '[.commands.check, .commands.test] | map(tostring) | join(" ")' "$CONFIG" 2>&1)" \
	"commands.check and commands.test are null"

# Each boolean switch is named, in backticks, in CONTRIBUTING's section on this config.
section=$(awk '/^### /{f=($0=="### This repository'"'"'s own workflow config")} f' "$ROOT/CONTRIBUTING.md")
unnamed=""
for key in $(jq -r '.hooks // {} | to_entries[] | select((.value | type) == "boolean") | .key' "$CONFIG" 2>/dev/null); do
	case $section in *"\`$key\`"*) ;; *) unnamed="$unnamed $key" ;; esac
done
check "" "$unnamed" "CONTRIBUTING's own-config section names every boolean hook switch"

require_min_assertions 11
report_and_exit
