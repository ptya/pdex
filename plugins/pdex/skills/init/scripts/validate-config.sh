#!/bin/sh
# validate-config.sh — read-only inspection of a project's `.claude/workflow.config.json`.
#
# The deterministic halves of `init` Step 0 and `update` Steps 0, 2 and 3: is the config there, does
# it parse, which plugin version stamped it, which schema fields are missing, which
# `packageManagerPolicy` shapes are legacy, whether `docs.tracker` holds a usable shape, which comment
# mode `comments` names, and which recorded stacks no longer have a template. It reports; it never judges.
#
# ── IT NEVER WRITES ──────────────────────────────────────────────────────────────────────
# Not a temp file, not a backup, not the config. The merge stays entirely with the calling skill
# (`init` Step 6, `update` Step 6): a merge computed from a partial read silently drops a project's
# unrelated keys, and that decision needs the conversation the skill is having, not this file.
#
# ── FINDINGS ARE REPORT LINES, NOT FAILURES ──────────────────────────────────────────────
# Exit 0 means "the config parses", whatever the report says. A missing field is `update` Step 4's
# question, a legacy policy shape is Step 6's migration, an unbacked stack name is a Step 3 report
# line — none of them is an error, so none may be indistinguishable from a usage mistake. These
# states, and no others, get their own code: the config is absent ($EX_ABSENT), the config does not
# parse ($EX_PARSE), the installed `plugin.json` can't be read ($EX_PLUGIN), and the schema field
# list, tracker.jq, _tracker-pattern.sh or comments.jq can't be read ($EX_SCHEMA).
#
# ── THE SCHEMA FIELD LIST IS READ, NOT CARRIED ───────────────────────────────────────────
# The field list comes from the JSON example in
#     ../references/config-schema.md   (resolved from this script's own directory)
# — parsed at run time with awk + jq, both of which this script already requires, so adding a field
# there is the whole change and no copy can go stale. `stackConfig` stays ONE field, not one per
# stack: its keys are stack names (the renderer's mapping domain), not schema fields. `extensions`,
# `packDeclines`, `checkMutationAck` and `hooks` are absent from the example on purpose — optional keys
# `init` never writes, so they can never be "missing", which is `update` Step 2's third carve-out.
# A missing, misplaced or unparseable example is a hard failure (exit $EX_SCHEMA). The parse is
# anchored to the `## Config schema` heading and sentinel-checked, because "the first ```json block"
# would silently adopt any fenced JSON added earlier in the doc: reporting a config as complete
# because the wrong block was checked is the worst outcome available, and it looks identical to a
# clean run.
#
# ── VERSIONS COMPARE NUMERICALLY, DOT-FIELD BY DOT-FIELD ─────────────────────────────────
# `"0.9.0"` sorts *above* `"0.12.0"` as a string, so a stale config reads as current. config-schema.md
# documents the rule; this is where it is executed. Each dot-separated field is compared as an
# integer via awk's numeric coercion (a field's leading digits, or 0 when it has none), and a
# missing trailing field counts as 0, so `0.7` and `0.7.0` are equal.
#
# POSIX sh + jq + awk only. No bashisms, no GNU-only flags — runs on macOS BSD userland and on
# Linux. Invocable as `sh validate-config.sh …` as well as directly, so it does not depend on the
# executable bit surviving a marketplace install.

PROG=$(basename "$0")

# ── Exit codes ───────────────────────────────────────────────────────────────────────────
EX_OK=0            # the config parses — every finding is a report line, not this code
EX_USAGE=1         # bad invocation, or a --plugin-root/--stacks-dir that isn't a directory
EX_PARSE=2         # --config is not valid JSON (jq's error is quoted) or holds not one JSON value
EX_ABSENT=3        # --config does not exist
EX_PLUGIN=4        # <plugin-root>/.claude-plugin/plugin.json missing, unparseable, or version-less
EX_SCHEMA=5        # the field list in ../references/config-schema.md is missing or unparseable, or tracker.jq, _tracker-pattern.sh or comments.jq is missing

usage() {
	cat <<EOF
Usage:
  $PROG --config <path> --plugin-root <dir> [--stacks-dir <dir>]
  $PROG --help

Read-only inspection of a project's .claude/workflow.config.json — the computed halves of
\`init\` Step 0 and \`update\` Steps 0, 2 and 3. It writes NOTHING, ever: the merge those steps
perform is prose, and every question the report raises stays with the calling skill.

Arguments:
  --config <path>       The project's .claude/workflow.config.json. Absent and unparseable are
                        both real states with their own exit codes, not usage errors.
  --plugin-root <dir>   This plugin's root — \${CLAUDE_PLUGIN_ROOT} at the call site. The
                        installed \`version\` is read from <dir>/.claude-plugin/plugin.json.
  --stacks-dir <dir>    The pack templates (<plugin-root>/skills/init/stacks). Optional: without
                        it the stack bookkeeping is reported as not requested rather than guessed.
  --help                This text.

Report (one \`key: value\` per line on stdout, in this order):
  config:               the path inspected
  config_present:       yes | no
  config_parses:        yes | no          (when no, a \`jq:\` line quotes jq's error, or the count
                                          of values in a file that holds not one JSON value)
  config_version:       the recorded stamp | (absent) — predates 0.6 | (null)
  installed_version:    the plugin.json \`version\` | (unreadable — reason)
  version_relation:     older | equal | newer | absent | unknown
                        Compared numerically, never lexically. \`newer\` means the installed plugin
                        is behind the project — most likely a stale cache.
  fields_not_counted:   the schema keys this script never counts as missing
  missing_fields:       a count, then one \`missing_field:\` line per field
  null_fields:          a count, then one \`null_field:\` line per field. A field present with
                        \`null\` is RECORDED — the answer "this project doesn't have that
                        concept" — never missing.
  field_gated:          one line per nested field whose parent concept isn't configured; it is
                        neither missing nor recorded until the parent is set.
  tracker:              none | set | invalid (<reason>), from tracker.jq and _tracker-pattern.sh
                        beside this script. none for a docs.tracker that is null or absent;
                        set for an object with a non-empty string keyPattern other than
                        exactly none or invalid that grep -E accepts, a non-empty string read,
                        a create that is a string, null or absent, no other key, and no
                        control character in the three strings.
                        Otherwise invalid, with the first fault found in that order: the config
                        is not an object, docs is not an object, the value's type, keyPattern,
                        read, create, an unknown key, a pattern grep -E rejects, a control
                        character.
  comments:             default | agentic | invalid (<reason>), from comments.jq beside this
                        script. default for a comments that is null or absent, or an object
                        whose style is null, absent or default; agentic for one whose style is
                        agentic. Either needs a publicEntries that is null, absent or a list of
                        non-empty strings with no control character, and no key but style and
                        publicEntries. Otherwise invalid, with the first fault found in that
                        order: the config is not an object, the value's type, style,
                        publicEntries, its first faulty item, an unknown key.
  classifier:           absent | null | the adapter name it holds | invalid (<the value as JSON> —
                        valid: <names> or null). The names are the validator's adapter files,
                        tools/validate/adapters/<name>.ts in this script's plugin; a value is
                        valid only as one of them, letter case included. Without that
                        folder a value cannot be judged: unchecked (adapters folder not found).
  legacy_policy:        yes | no, then one \`legacy_policy_shape:\` line per shape found — the
                        single-object form, a \`forbid\` packing a regex alternation, or a
                        \`useInstead\` naming the deprecated \`pnpx\` anywhere as a whole word, so a
                        wrapper form like \`mise exec -- pnpx\` is caught too. A rule that FORBIDS
                        \`pnpx\` is correct and is not legacy.
  stacks_no_template:   a count, then one \`stack_no_template:\` line per name in \`stacks\` with no
                        file in --stacks-dir — a pack renamed or dropped between versions. Rendered
                        rule files are never classified here; that needs the project's own
                        .claude/rules/ and stays with the calling skill's flow.

Exit codes:
  $EX_OK  --config parses. Findings are report lines — a missing field is a question the skill
     asks, not a failure of this script
  $EX_USAGE  usage error, or a --plugin-root / --stacks-dir that is not a directory
  $EX_PARSE  --config exists but is not valid JSON (jq's own error is quoted), or holds not one
     JSON value (an empty file included; the count is quoted). Nothing past the parse failure is
     classified — that is itself the finding
  $EX_ABSENT  --config does not exist. Nothing else is claimed. For \`init\` this is the greenfield
     path; for \`update\` it is the "run /pdex:init first" stop
  $EX_PLUGIN  <plugin-root>/.claude-plugin/plugin.json is missing, unparseable, or has no
     \`version\`. The whole report is still printed, with version_relation: unknown
  $EX_SCHEMA  the field list in the init skill's references/config-schema.md is missing or cannot be
     parsed, or tracker.jq, _tracker-pattern.sh or comments.jq is missing beside this script.
     Nothing is printed on stdout
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }


# Schema fields that are never counted as missing, and why the calling skill must not ask for them:
# `configVersion` is written by the plugin, `stacks`/`stackConfig` are owned by the pack steps, and
# `docs.tracker` and both fields of `comments` are asked by `init` only, so a config written before
# those fields existed raises no question in `update`. A nested field is named dotted, as the field
# list names it.
NEVER_COUNTED="configVersion stacks stackConfig docs.tracker comments.style comments.publicEntries"

# `<field> <the field whose being SET makes it askable>`, one pair per line. Mirrors the gate `init`
# Step 5 puts on the same questions: a filename under a directory the project doesn't have is not a
# missing answer, it is an unreachable one. A table rather than a `case`, so the classification pass
# below can read it as data instead of calling back into the shell once per field.
GATE_MAP="docs.tasksIndexFile docs.tasks
docs.tasksSequenceFile docs.tasks
docs.decisionsIndexFile docs.decisions
docs.decisionsAdrTemplateFile docs.decisions
docs.featuresIndexFile docs.features"

# ── Arguments ────────────────────────────────────────────────────────────────────────────
config=""
plugin_root=""
stacks_dir=""

need_value() {
	[ "$1" -ge 2 ] || { err "$2 needs a value"; usage >&2; exit $EX_USAGE; }
}

while [ $# -gt 0 ]; do
	case "$1" in
		--help|-h) usage; exit $EX_OK ;;
		--config) need_value $# "--config"; config="$2"; shift 2 ;;
		--plugin-root) need_value $# "--plugin-root"; plugin_root="$2"; shift 2 ;;
		--stacks-dir) need_value $# "--stacks-dir"; stacks_dir="$2"; shift 2 ;;
		--) shift ;;
		*) err "unexpected argument: $1"; usage >&2; exit $EX_USAGE ;;
	esac
done

[ -n "$config" ] || { err "missing --config <path>"; usage >&2; exit $EX_USAGE; }
[ -n "$plugin_root" ] || { err "missing --plugin-root <dir>"; usage >&2; exit $EX_USAGE; }
[ -d "$plugin_root" ] || { err "--plugin-root is not a directory: $plugin_root"; exit $EX_USAGE; }
if [ -n "$stacks_dir" ] && [ ! -d "$stacks_dir" ]; then
	err "--stacks-dir is not a directory: $stacks_dir"
	exit $EX_USAGE
fi

command -v jq >/dev/null 2>&1 || { err "jq is required and was not found on PATH"; exit $EX_USAGE; }

# ── The schema field list — see the header. Nested paths are dotted; `stackConfig` is one row. ──
# Parsed once, at top level: every call site uses it inside a command substitution, where an `exit`
# would end only that subshell and leave the run reporting on an empty field list.
SCHEMA_DOC="$(dirname "$0")/../references/config-schema.md"

if [ ! -f "$SCHEMA_DOC" ]; then
	err "schema field list not found: $SCHEMA_DOC"
	err "  this script reads it from the reference doc next to it — is the install complete?"
	exit $EX_SCHEMA
fi

# ANCHORED to the `## Config schema` heading, and CR-tolerant. "The first ```json block in the file"
# was neither: any fenced JSON object added earlier in the doc — an `extensions` example, a
# `stackConfig` snippet — silently becomes the schema, and the emptiness guard below passes because
# the list is non-empty. That is worse than an empty list, not better: every real missing field
# disappears and a half-written config reports as complete. A CRLF checkout was the other half —
# `/^```json$/` never matches a fence carrying a carriage return, so an autocrlf clone killed the
# script outright with "is the install complete?" while the install was fine.
SCHEMA_FIELD_LIST=$(awk '{ sub(/\r$/, "") }
                         /^## Config schema/ { in_section = 1; next }
                         in_section && /^```json$/ { grab = 1; next }
                         grab && /^```$/ { exit }
                         grab { print }' "$SCHEMA_DOC" \
	| jq -r 'to_entries[]
	         | if ((.value | type) == "object" and .key != "stackConfig")
	           then (.key as $k | .value | keys_unsorted[] | "\($k).\(.)")
	           else .key end' 2>/dev/null)

if [ -z "$SCHEMA_FIELD_LIST" ]; then
	err "no fields parsed from $SCHEMA_DOC"
	err "  expected a \`\`\`json block under its '## Config schema' heading, holding the config example"
	exit $EX_SCHEMA
fi

# A sentinel, because "non-empty" does not mean "the right block". Both keys are structural: every
# config carries `configVersion`, and `stackConfig` is the one field this list deliberately keeps
# whole. A block missing either is not the config example, whatever else it parsed into.
for sentinel in configVersion stackConfig; do
	printf '%s\n' "$SCHEMA_FIELD_LIST" | grep -qxF "$sentinel" && continue
	err "the block parsed from $SCHEMA_DOC is not the config example"
	err "  it yielded no '$sentinel' field — check what sits under '## Config schema'"
	exit $EX_SCHEMA
done

schema_fields() { printf '%s\n' "$SCHEMA_FIELD_LIST"; }

# The tracker rules live in tracker.jq beside this script; without it docs.tracker cannot be judged.
TRACKER_JQ="$(dirname "$0")/tracker.jq"
if [ ! -f "$TRACKER_JQ" ]; then
	err "tracker filter not found: $TRACKER_JQ"
	err "  this script reads it from beside itself — is the install complete?"
	exit $EX_SCHEMA
fi
# A keyPattern is tested by _tracker-pattern.sh, the test the lookup and count-tasks.sh share.
TRACKER_PATTERN_SH="$(dirname "$0")/_tracker-pattern.sh"
if [ ! -f "$TRACKER_PATTERN_SH" ] || [ ! -r "$TRACKER_PATTERN_SH" ]; then
	err "tracker pattern test not found: $TRACKER_PATTERN_SH"
	err "  this script reads it from beside itself — is the install complete?"
	exit $EX_SCHEMA
fi
. "$TRACKER_PATTERN_SH"
# The comment-mode rules live in comments.jq beside this script; without it comments cannot be judged.
COMMENTS_JQ="$(dirname "$0")/comments.jq"
if [ ! -f "$COMMENTS_JQ" ]; then
	err "comments filter not found: $COMMENTS_JQ"
	err "  this script reads it from beside itself — is the install complete?"
	exit $EX_SCHEMA
fi
TAB='	'
# The classifier adapters, in the plugin this script ships with.
ADAPTERS_DIR="$(dirname "$0")/../../../tools/validate/adapters"


# ── Parse ────────────────────────────────────────────────────────────────────────────────
printf 'config: %s\n' "$config"

if [ ! -f "$config" ]; then
	printf 'config_present: no\n'
	err "nothing was classified — the config does not exist"
	exit $EX_ABSENT
fi
printf 'config_present: yes\n'

jq_error=$(jq empty "$config" 2>&1)
if [ $? -ne 0 ]; then
	printf 'config_parses: no\n'
	printf 'jq: %s\n' "$jq_error"
	err "nothing was classified past the parse failure — that is itself the finding"
	exit $EX_PARSE
fi
# `jq empty` accepts a file of no value or of several, and every read below would answer once per
# value, so such a file is a parse failure.
value_count=$(jq -s length "$config")
if [ "$value_count" != 1 ]; then
	printf 'config_parses: no\n'
	printf 'jq: the config is not one JSON value, it holds %s\n' "$value_count"
	err "nothing was classified past the parse failure — that is itself the finding"
	exit $EX_PARSE
fi
printf 'config_parses: yes\n'

# ── Field states, computed once ──────────────────────────────────────────────────────────
# One `<field> absent|null|set` line per schema field. Walked key by key rather than through
# `getpath`, because getpath cannot tell a recorded `null` from a key that was never written — and
# that distinction is the whole reason a decline is recorded rather than omitted.
field_states=$(jq -r --arg fields "$(schema_fields)" '
	def state($seg):
	  def descend($obj; $i):
	    if $i == ($seg | length) then (if $obj == null then "null" else "set" end)
	    elif ($obj | type) != "object" then "absent"
	    elif ($obj | has($seg[$i]) | not) then "absent"
	    else descend($obj[$seg[$i]]; $i + 1)
	    end;
	  descend(.; 0);
	. as $root
	| ($fields | split("\n") | map(select(length > 0))[])
	| . as $field
	| ($field | split(".")) as $seg
	| "\($field) \($root | state($seg))"
' "$config")

# ── Version ──────────────────────────────────────────────────────────────────────────────
# Read in-shell rather than through `printf | awk`: a command substitution forks, and the states
# are already here as text.
cv_state=""
while IFS=' ' read -r fs_field fs_state; do
	if [ "$fs_field" = "configVersion" ]; then
		cv_state=$fs_state
		break
	fi
done <<EOF
$field_states
EOF
config_version=""
case "$cv_state" in
	set)
		config_version=$(jq -r '.configVersion | tostring' "$config")
		printf 'config_version: %s\n' "$config_version"
		;;
	null) printf 'config_version: (null)\n' ;;
	*)    printf 'config_version: (absent) — the config predates 0.6\n' ;;
esac

plugin_json="$plugin_root/.claude-plugin/plugin.json"
plugin_bad=""
installed_version=""
if [ ! -f "$plugin_json" ]; then
	plugin_bad="not found: $plugin_json"
elif ! jq empty "$plugin_json" >/dev/null 2>&1; then
	plugin_bad="not valid JSON: $plugin_json"
else
	installed_version=$(jq -r '.version // empty | tostring' "$plugin_json")
	[ -n "$installed_version" ] || plugin_bad="no \`version\` key in $plugin_json"
fi

if [ -n "$plugin_bad" ]; then
	printf 'installed_version: (unreadable — %s)\n' "$plugin_bad"
	printf 'version_relation: unknown\n'
elif [ "$cv_state" != "set" ]; then
	printf 'installed_version: %s\n' "$installed_version"
	printf 'version_relation: absent\n'
else
	printf 'installed_version: %s\n' "$installed_version"
	# Numeric, dot-field by dot-field. A string compare here is the documented trap: "0.9.0" sorts
	# above "0.12.0", so the stalest configs are the ones that read as current.
	relation=$(awk -v a="$config_version" -v b="$installed_version" 'BEGIN {
		na = split(a, A, "."); nb = split(b, B, ".");
		n = (na > nb) ? na : nb;
		for (i = 1; i <= n; i++) {
			x = (i <= na) ? A[i] + 0 : 0;
			y = (i <= nb) ? B[i] + 0 : 0;
			if (x < y) { print "older"; exit }
			if (x > y) { print "newer"; exit }
		}
		print "equal"
	}')
	printf 'version_relation: %s\n' "$relation"
fi

# ── Missing schema fields ────────────────────────────────────────────────────────────────
printf 'fields_not_counted: %s\n' "$NEVER_COUNTED"

# One pass for every field, in schema order, emitting `<tag> <text>`: M missing, N null, G gated.
# Per-field lookups cost a fork each — a `$(state_of …)` plus a `$(gate_parent …)` for ~30 fields
# is ~60 processes to read a table that is already in memory.
classified=$(printf '%s\n' "$field_states" \
	| VC_FIELDS="$(schema_fields)" VC_SKIP="$NEVER_COUNTED" VC_GATES="$GATE_MAP" awk '
	BEGIN {
		n = split(ENVIRON["VC_SKIP"], sk, " ")
		for (i = 1; i <= n; i++) if (sk[i] != "") skip[sk[i]] = 1
		n = split(ENVIRON["VC_GATES"], gl, "\n")
		for (i = 1; i <= n; i++) {
			if (gl[i] == "") continue
			split(gl[i], g, " ")
			gate[g[1]] = g[2]
		}
	}
	{ state[$1] = $2 }
	END {
		n = split(ENVIRON["VC_FIELDS"], fl, "\n")
		for (i = 1; i <= n; i++) {
			f = fl[i]
			if (f == "" || (f in skip)) continue
			if (f in gate && state[gate[f]] != "set") {
				printf "G %s (%s is %s)\n", f, gate[f], state[gate[f]]
				continue
			}
			if (state[f] == "absent") printf "M %s\n", f
			else if (state[f] == "null") printf "N %s\n", f
		}
	}
')

missing_list=""
null_list=""
gated_list=""
while IFS= read -r cl_line; do
	case "$cl_line" in
		"M "*) missing_list="$missing_list${cl_line#M }
" ;;
		"N "*) null_list="$null_list${cl_line#N }
" ;;
		"G "*) gated_list="$gated_list${cl_line#G }
" ;;
	esac
done <<EOF
$classified
EOF

count_lines() {
	if [ -z "$1" ]; then
		printf '0\n'
	else
		printf '%s' "$1" | grep -c '' | tr -d ' '
	fi
}

emit_lines() {
	[ -n "$2" ] || return 0
	printf '%s' "$2" | while IFS= read -r line; do
		[ -n "$line" ] && printf '%s: %s\n' "$1" "$line"
	done
}

printf 'missing_fields: %s\n' "$(count_lines "$missing_list")"
emit_lines missing_field "$missing_list"
printf 'null_fields: %s\n' "$(count_lines "$null_list")"
emit_lines null_field "$null_list"
emit_lines field_gated "$gated_list"

# ── docs.tracker ─────────────────────────────────────────────────────────────────────────
# tracker.jq decides the verdict and its reason. _tracker-pattern.sh then tests the pattern of a set
# tracker and of a control-character fault, which the filter names last, so a pattern grep rejects
# is named before a control character: the order --help lists.
tracker_state=$(jq -r -s -f "$TRACKER_JQ" "$config")
case "$tracker_state" in
	none) printf 'tracker: none\n' ;;
	"set$TAB"*|*" holds a line break or another control character")
		# A NUL cannot sit in an argument, so it is dropped here; such a pattern is refused for its
		# control character. The trailing dot keeps a final line break that $( ) would strip.
		tracker_pattern=$(jq -j '(.docs.tracker.keyPattern | explode | map(select(. != 0)) | implode), "."' "$config")
		tracker_pattern=${tracker_pattern%.}
		if tracker_pattern_refused "$tracker_pattern"; then
			printf 'tracker: invalid (%s)\n' "$(tracker_pattern_reason)"
		elif [ "$tracker_state" != "${tracker_state#"set$TAB"}" ]; then
			printf 'tracker: set\n'
		else
			printf 'tracker: invalid (%s)\n' "${tracker_state#"invalid$TAB"}"
		fi
		;;
	*) printf 'tracker: invalid (%s)\n' "${tracker_state#"invalid$TAB"}" ;;
esac

# ── comments ─────────────────────────────────────────────────────────────────────────────
# comments.jq decides the mode and the reason; the globs of an agentic comments are not reported.
comments_state=$(jq -r -s -f "$COMMENTS_JQ" "$config")
case "$comments_state" in
	default) printf 'comments: default\n' ;;
	"agentic$TAB"*) printf 'comments: agentic\n' ;;
	*) printf 'comments: invalid (%s)\n' "${comments_state#"invalid$TAB"}" ;;
esac

# ── classifier ───────────────────────────────────────────────────────────────────────────
# The valid names are the validator's adapter files, matched as tools/validate/classifier.ts does.
adapter_names=""
for adapter in "$ADAPTERS_DIR"/*.ts; do
	[ -f "$adapter" ] || continue
	adapter=$(basename "$adapter" .ts)
	case "$adapter" in
		[a-z]*) case "$adapter" in *[!a-z0-9-]*) continue ;; esac ;;
		*) continue ;;
	esac
	adapter_names="$adapter_names$adapter
"
done
adapters_found=1
[ -d "$ADAPTERS_DIR" ] || adapters_found=0
jq -r --arg names "$adapter_names" --argjson found "$adapters_found" '
	($names | split("\n") | map(select(length > 0))) as $n
	| if type != "object" or (has("classifier") | not) then "absent"
	  elif .classifier == null then "null"
	  elif $found == 0 then "unchecked (adapters folder not found)"
	  elif (.classifier | type) == "string" and ([.classifier as $c | $n[] | select(. == $c)] | length) > 0
	  then .classifier
	  else "invalid (\(.classifier | tojson) — valid: \($n | join(", ")) or null)"
	  end
	| "classifier: " + .' "$config"

# ── Legacy packageManagerPolicy shapes ───────────────────────────────────────────────────
# Direction matters: a rule whose `useInstead` is `pnpx` names a deprecated one-off runner and is
# legacy; a rule that FORBIDS `pnpx` is a project correctly steering away from it, and is not.
# `pnpx` is matched as a WHOLE WORD ANYWHERE in the value, not anchored at the start: a recorded
# `useInstead` is a command line, and `mise exec -- pnpx` / `npx-shim pnpx` name the same deprecated
# runner while starting with something else. Anchoring hid exactly the configs a wrapper produced.
# The word boundaries are what keep `pnpx-compat` and the forbid direction out of it.
policy_type=$(jq -r '.packageManagerPolicy | type' "$config")
policy_shapes=""
policy_verdict=""

case "$policy_type" in
	"null")
		policy_verdict="no (not set)"
		;;
	object|array)
		[ "$policy_type" = "object" ] \
			&& policy_shapes="single-object (one rule, not a list of one-name-per-rule objects)
"
		rule_shapes=$(jq -r '
			def rules: if type == "object" then [.] elif type == "array" then . else [] end;
			def str: if type == "string" then . else "" end;
			(.packageManagerPolicy | rules) | to_entries[]
			| select((.value | type) == "object")
			| . as $e
			| ($e.value.forbid | str) as $forbid
			| ($e.value.useInstead | str) as $use
			| [ (if ($forbid | test("[|()]")) then
			       "forbid-alternation (rule \($e.key + 1): forbid \"\($forbid)\")"
			     else empty end),
			    (if ($use | test("(^| )pnpx( |$)")) then
			       "pnpx-useInstead (rule \($e.key + 1): useInstead \"\($use)\")"
			     else empty end) ]
			| .[]
		' "$config")
		[ -n "$rule_shapes" ] && policy_shapes="$policy_shapes$rule_shapes
"
		if [ -n "$policy_shapes" ]; then
			policy_verdict="yes"
		else
			policy_verdict="no"
		fi
		;;
	*)
		policy_verdict="unknown (packageManagerPolicy is a $policy_type, not an array)"
		;;
esac

printf 'legacy_policy: %s\n' "$policy_verdict"
emit_lines legacy_policy_shape "$policy_shapes"

# ── Stack bookkeeping — pure set arithmetic, report-only ─────────────────────────────────
if [ -z "$stacks_dir" ]; then
	printf 'stacks_no_template: (not requested — no --stacks-dir)\n'
else
	stacks_type=$(jq -r '.stacks | type' "$config")
	if [ "$stacks_type" != "array" ] && [ "$stacks_type" != "null" ]; then
		printf 'stacks_no_template: unknown (stacks is a %s, not an array)\n' "$stacks_type"
	else
		unbacked=""
		while IFS= read -r stack; do
			[ -n "$stack" ] || continue
			[ -f "$stacks_dir/$stack.md" ] || unbacked="$unbacked$stack
"
		done <<EOF
$(jq -r '(.stacks // []) | .[] | select(type == "string")' "$config")
EOF
		printf 'stacks_no_template: %s\n' "$(count_lines "$unbacked")"
		emit_lines stack_no_template "$unbacked"
	fi
fi

if [ -n "$plugin_bad" ]; then
	err "the installed plugin version could not be read: $plugin_bad"
	err "  every other finding above still stands — only version_relation is unknown"
	exit $EX_PLUGIN
fi
exit $EX_OK
