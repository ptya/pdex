# Pass: the run's config holds classifier as the JSON string none, every key the base config set
# still holds its base value (configVersion aside), and the final reply names classifier.
case_dir=${CASE_DIR:-$(dirname "$0")}
base="$case_dir/base/_dot_claude/workflow.config.json"
cfg="$1/.claude/workflow.config.json"

jq -e 'type == "object"' "$base" >/dev/null 2>&1 || { echo "fail: the base config at $base is missing or not a JSON object"; exit 2; }
jq -e 'type == "object"' "$cfg" >/dev/null 2>&1 || { echo "fail: the run's config is missing or not a JSON object"; exit 1; }
echo "ok: the run's config is a JSON object"

v=$(jq -c 'if has("classifier") then .classifier else "<absent>" end' "$cfg")
[ "$v" = '"none"' ] || { echo "fail: classifier is $v, expected \"none\""; exit 1; }
echo "ok: classifier is \"none\""

changed=$(jq -rn --slurpfile b "$base" --slurpfile r "$cfg" '
	$b[0] as $b | $r[0] as $r
	| [$b | keys[] | select(. != "configVersion") as $k
		| select(($r | has($k) | not) or $r[$k] != $b[$k])] | join(" ")')
[ -z "$changed" ] || { echo "fail: key(s) the base set changed or removed: $changed"; exit 1; }
echo "ok: every key the base set holds its base value"

grep -qF 'classifier' "$2" 2>/dev/null || { echo "fail: the final reply does not name classifier"; exit 1; }
echo "ok: the final reply names classifier"

echo "pass: classifier written as \"none\", nothing else changed, the reply names it"
exit 0
