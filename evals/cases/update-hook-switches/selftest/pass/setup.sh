# Runs in the run dir. Writes the config a correct update leaves: every switch of the working
# tree's plugin added as true beside the base's, capExemptAgentTypes [], the installed version stamp.
case_dir=$(cd "$(dirname "$0")/../.." && pwd) || exit 1
plugin="$case_dir/../../../plugins/core-workflow"
cfg=.claude/workflow.config.json
names=""
for f in "$plugin/hooks/scripts"/*.sh; do
	[ -f "$f" ] || continue
	n=${f##*/}
	n=${n%.sh}
	case "$n" in lib-*) continue ;; esac
	names="$names $n"
done
[ -n "$names" ] || exit 1
version=$(jq -r '.version' "$plugin/.claude-plugin/plugin.json") || exit 1
jq --arg names "$names" --arg v "$version" '
	.configVersion = $v
	| .hooks = (reduce ($names | split(" ") | map(select(. != ""))[]) as $n
		(.hooks; if has($n) then . else .[$n] = true end))
	| .hooks.capExemptAgentTypes = (.hooks.capExemptAgentTypes // [])' "$cfg" >"$cfg.new" &&
	mv "$cfg.new" "$cfg"
