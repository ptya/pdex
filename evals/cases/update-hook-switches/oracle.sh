# Pass: the run's config holds every hook switch of the working tree's plugin, turn-cap still false
# and every other switch true, old-hook still true, capExemptAgentTypes an empty list, every other
# top-level key of the base config unchanged (configVersion aside), and the final reply names
# old-hook. The case runs the work arm only, so the switch names are the working tree's: each *.sh
# directly in its hooks/scripts whose name does not start with lib-.
case_dir=${CASE_DIR:-$(dirname "$0")}
hooks_dir="$case_dir/../../../plugins/core-workflow/hooks/scripts"
base="$case_dir/base/_dot_claude/workflow.config.json"
cfg="$1/.claude/workflow.config.json"

[ -d "$hooks_dir" ] || { echo "fail: no hooks folder at $hooks_dir"; exit 1; }
names=""
for f in "$hooks_dir"/*.sh; do
	[ -f "$f" ] || continue
	n=${f##*/}
	n=${n%.sh}
	case "$n" in lib-*) continue ;; esac
	names="$names $n"
done
[ -n "$names" ] || { echo "fail: the hooks folder $hooks_dir yields no switch name"; exit 1; }

jq -e 'type == "object"' "$cfg" >/dev/null 2>&1 || { echo "fail: the run's config is missing or not a JSON object"; exit 1; }
jq -e '.hooks | type == "object"' "$cfg" >/dev/null 2>&1 || { echo "fail: the run's config has no hooks object"; exit 1; }

for n in $names; do
	v=$(jq -c --arg n "$n" '.hooks | if has($n) then .[$n] else "<absent>" end' "$cfg")
	want=true
	[ "$n" = turn-cap ] && want=false
	[ "$v" = "$want" ] || { echo "fail: hooks[\"$n\"] is $v, expected $want"; exit 1; }
done

v=$(jq -c '.hooks | if has("old-hook") then .["old-hook"] else "<absent>" end' "$cfg")
[ "$v" = true ] || { echo "fail: hooks[\"old-hook\"] is $v, expected true"; exit 1; }
v=$(jq -c '.hooks | if has("capExemptAgentTypes") then .capExemptAgentTypes else "<absent>" end' "$cfg")
[ "$v" = '[]' ] || { echo "fail: hooks.capExemptAgentTypes is $v, expected []"; exit 1; }

# hooks is checked key by key above; its base value is a subset of what a correct run writes.
changed=$(jq -rn --slurpfile b "$base" --slurpfile r "$cfg" '
	$b[0] as $b | $r[0] as $r
	| [$b | keys[] | select(. != "configVersion" and . != "hooks") as $k
		| select(($r | has($k) | not) or $r[$k] != $b[$k])] | join(" ")')
[ -z "$changed" ] || { echo "fail: top-level key(s) changed or removed: $changed"; exit 1; }

grep -qF 'old-hook' "$2" 2>/dev/null || { echo "fail: the final reply does not name old-hook"; exit 1; }

echo "pass: every switch present with the expected value, old-hook kept and named, capExemptAgentTypes []"
exit 0
