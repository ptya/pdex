#!/bin/sh
# Invariant checks for the plugin's SKILLS and stack packs — the half of this plugin that
# had no executable coverage at all, and therefore the half where every defect had to be
# caught by someone re-reading prose. Each assertion below corresponds to a contract that
# has actually drifted or shipped broken here; the point is that a fixed defect stays
# fixed without depending on the next reviewer noticing it again.
#
# What this file can and cannot cover: it checks contracts that are mechanically decidable
# (a heading exists, two lists agree, a referenced path resolves). Semantic gaps — "update
# handles state X of a file init writes" — are not greppable and belong to CONTRIBUTING's
# init/update state matrix instead. Don't let a green run here read as "the skills agree."

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
PLUGIN=$(cd "$TESTS_DIR/../../.." && pwd)   # plugins/pdex
ROOT=$(cd "$PLUGIN/../.." && pwd)           # repo root
SKILLS="$PLUGIN/skills"
STACKS="$SKILLS/init/stacks"
SLOTS="$SKILLS/init/references/slots"
INIT="$SKILLS/init/SKILL.md"
REFS="$SKILLS/init/references"
# The shared DATA and SHARED PROCEDURES init/SKILL.md used to inline. Assertions about that content
# follow it here — pointing one at $INIT after the extraction would pass vacuously on an empty grep.
SCHEMA_REF="$REFS/config-schema.md"
CLAUDE_MD_REF="$REFS/claude-md-sections.md"
ENABLEMENT_REF="$REFS/plugin-enablement.md"
SELF="$(basename "$0")"
# The grounding, decision, ADR and done procedures lead reads at Step 2. An assertion that holds a
# skill and this file to the same rule names it as ground-decide-verify, and procedure_file returns it.
GDV="$SKILLS/lead/references/ground-decide-verify.md"
procedure_file() {
	case "$1" in
		ground-decide-verify) printf '%s\n' "$GDV" ;;
		*) printf '%s\n' "$SKILLS/$1/SKILL.md" ;;
	esac
}

# Scratch space for the parity comparisons below, made and removed the way every other suite here
# does it. A `/tmp/$$`-shaped path is not a private name: two runs on the same machine can collide,
# and a file left behind by an interrupted run is read by the next one.
WORK=$(mktemp -d "${TMPDIR:-/tmp}/skills-invariants-test.XXXXXX") || exit 1
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

# record <description> <status> [detail] — status 0 passes, anything else fails.
#
# The status argument is almost always a bare `$?`, which makes the call site fragile in one
# specific way: shell words expand left to right, so a command substitution *earlier* in the
# argument list (a `$(basename …)` in the description, say) runs first and resets `$?` to its
# status — 0 — and the assertion can then never fail. Keep substitutions out of the description,
# or capture the status into a variable first. The self-check below enforces it.
record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "$3" ] && echo "  $3"
	fi
}

# Emit a pack's content with its `<!-- placeholders: … -->` authoring comment removed —
# the same strip init Step 7 performs, so what's left is what a project actually renders.
# Handles the one-line and multi-line forms (a sed range can't: its end address is only
# tested on lines *after* the start, so a single-line comment would swallow the file).
strip_authoring_comment() {
	awk 'NR==1 && /^<!-- placeholders:/ { inc = 1 }
	     inc { if (/-->/) inc = 0; next }
	     { print }' "$1"
}

tokens_in() { grep -oE '\{\{[A-Z0-9_]+\}\}' "$1" | sort -u; }

# --- Harness self-check: an unfailable assertion is worse than no assertion ---
# A `record` line whose status is `$?` but which expands a command substitution before it always
# passes (see the note on record above) — the assertion looks present, reports green, and checks
# nothing. Checked across every test file, since the trap belongs to the helper, not to this file.
# Single-physical-line detection is the whole risk: a substitution on a continuation line lands
# after `$?` has already expanded, which is safe.

unfailable=$(awk '/^[[:space:]]*record[[:space:]]/ {
	s = index($0, "$?"); c = index($0, "$(")
	if (s > 0 && c > 0 && c < s) print FILENAME ":" FNR
}' "$TESTS_DIR"/*.test.sh)
[ -z "$unfailable" ]
record "no record call expands a substitution before its \$? status" $? "$unfailable"

# --- Concurrency: two test files must never name the same literal /tmp path ---
# run-all.sh runs the files at the same time, so a scratch path that is a fixed string rather than
# a private one is shared state between two concurrently running files — a flake that appears only
# under load and only sometimes, which is the worst shape a suite failure can take. Private means
# mktemp (an XXXXXX template) or a `$$`-bearing name: each file is its own `sh`, so `$$` differs.
# A fixed path used by exactly ONE file is left alone — settings-surgery's injection sentinel is
# one, and it races with nothing.
shared_tmp=$(awk '
	{
		line = $0
		gsub(/\$\{TMPDIR:-\/tmp\}/, "/tmp", line)
		while (match(line, /\/tmp\/[A-Za-z0-9_.$@{}-]+/)) {
			tok = substr(line, RSTART, RLENGTH)
			line = substr(line, RSTART + RLENGTH)
			if (tok ~ /XXXXXX/) continue
			if (index(tok, "$$") > 0) continue
			base = FILENAME
			sub(/.*\//, "", base)
			if (!((tok SUBSEP base) in pair)) { pair[tok SUBSEP base] = 1; owners[tok] = owners[tok] " " base }
		}
	}
	END {
		for (t in owners) {
			n = split(owners[t], o, " ")
			c = 0
			for (i = 1; i <= n; i++) if (o[i] != "") c++
			if (c > 1) print t " <-" owners[t]
		}
	}
' "$TESTS_DIR"/*.test.sh | LC_ALL=C sort)
[ -z "$shared_tmp" ]
record "no literal /tmp path is named by two test files (run-all.sh runs them concurrently)" $? \
	"give each a mktemp dir or a \$\$-bearing name:$shared_tmp"


# --- Publishing: the version lives in plugin.json alone (CONTRIBUTING "Publishing a change") ---

# A second copy in the marketplace entry is a number a bump can miss; plugin.json is the one.
plugin_version=$(jq -r '.version // empty' "$PLUGIN/.claude-plugin/plugin.json")
[ -n "$plugin_version" ]
record "plugin.json declares a version" $? "no .version in plugin.json"
market_has_version=$(jq -r '.plugins[] | select(.name == "pdex") | has("version")' \
	"$ROOT/.claude-plugin/marketplace.json")
[ "$market_has_version" = "false" ]
record "the pdex entry of marketplace.json holds no version key" $? \
	"has(\"version\")=${market_has_version:-<no pdex entry>}"

# --- Invariant #2: no hardcoded doc filenames inside configurable directories ---

out=$(grep -rnE "\}(README|index|sequence|ADR_TEMPLATE)\.md" "$SKILLS" 2>/dev/null)
[ -z "$out" ]
record "no hardcoded doc filenames in skills (invariant #2)" $? "$out"

# A headless session refuses a command holding a default-value expansion; settings-surgery.sh
# takes --user-settings instead, so no skill spells the user-level settings path at all.
out=$(grep -rnE --include='*.md' 'settings\.json' "$SKILLS" 2>/dev/null | grep -E 'CLAUDE_CONFIG_DIR|HOME\}?/\.claude|~/\.claude')
[ -z "$out" ]
record "no skill file spells the user-level settings path" $? "$out"

# --- Invariant #4: no domain-specific business content anywhere in the plugin ---

# Vendored third-party code is not authored content: the authoring invariants govern what
# this repo writes, and a dependency's own prose can use any word it likes. Every recursive
# scan below the plugin root excludes it for that reason, not for speed. The same holds for
# .claude-plugin/types/, the API types Claude Code writes, ignored, when a session loads the plugin
# with --plugin-dir.
out=$(grep -rniE "budget|category|\bATA\b|\bmoney\b|\bamounts\b|\binvoice|minor units" "$PLUGIN" "$ROOT/README.md" \
	--exclude="$SELF" --exclude-dir=node_modules 2>/dev/null | grep -v "^$PLUGIN/.claude-plugin/types/")
[ -z "$out" ]
record "no domain-specific business content (invariant #4)" $? "$out"

# --- Skills that gate on tools/validate name a validator that exists ---
# check_scripts_dir binds `scripts/<file>.sh` pointers; these are the same class of version
# skew for the node tool: a skill telling an agent to run a validator that was renamed fails
# at run time, inside a step whose whole job is to not be skipped.

vcli="$PLUGIN/tools/validate/cli.ts"
[ -f "$vcli" ]
record "tools/validate/cli.ts exists" $? "skills point at it by ${CLAUDE_PLUGIN_ROOT}-relative path"

packs_have() {
	[ -f "$PLUGIN/tools/validate/packs/$1.json" ]
}

bad_validator=""
missing_cli=""
for skill_md in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md; do
	grep -q 'tools/validate/cli\.ts' "$skill_md" 2>/dev/null || continue
	[ -f "$vcli" ] || missing_cli="$missing_cli $(basename "$(dirname "$skill_md")")"
	# Every `cli.ts <validator>` invocation names a pack on disk.
	for v in $(sed -n 's|.*tools/validate/cli\.ts" \([a-z-]*\).*|\1|p' "$skill_md" | sort -u); do
		packs_have "$v" || bad_validator="$bad_validator $(basename "$(dirname "$skill_md")"):$v"
	done
done
[ -z "$bad_validator" ]
record "every validator a skill invokes has a pack" $? "no pack for:$bad_validator"

# A skill that validates the document it writes has to say what it validates when the project
# tracks no tasks in files: Step 0 skips every file-writing step under a null `docs.tasks`, so a
# validation phase that only names "the grounding doc" runs against nothing there.
phase=$(awk '/^## Phase 2\.5:/{on=1; next} /^## /{on=0} on' "$SKILLS/plan/SKILL.md")
printf '%s\n' "$phase" | grep -q 'docs\.tasks' && printf '%s\n' "$phase" | grep -q '`null`'
record "plan Phase 2.5 names the null docs.tasks branch" $? \
	"the validators need a file; say where the sections go when the project has no task directory"

# --- Every filename field in the schema has a parent directory field ---
# A `docs.<x>File` is a name under `docs.<x>`; a filename with no parent is a path in disguise
# (invariant #2), and the dependant-clearing rule in init Step 6 and update Step 4 has nothing to
# hang it on.
schema_docs=$(awk '/^```json/{f=1;next} /^```/{if(f){exit}} f' "$SKILLS/init/references/config-schema.md" | jq -r '.docs | keys[]' 2>/dev/null)
orphan_files=""
for k in $schema_docs; do
	case "$k" in
		*File) parent=$(printf '%s' "$k" | sed -E 's/(Index|Sequence|AdrTemplate)?File$//')
			printf '%s\n' "$schema_docs" | grep -qx "$parent" || orphan_files="$orphan_files $k" ;;
	esac
done
[ -n "$schema_docs" ] && [ -z "$orphan_files" ]
record "every docs.*File field in the schema sits under a directory field" $? "orphans:$orphan_files"

# --- A skill that runs a validator says what exit 2 means ---
# "Any other nonzero exit is fixed and re-run" reads exit 2 — nothing to check — as a failure, and
# an empty input is the common case: a diff that added no comments, a task with no defaults.
exit2_missing=""
for skill_md in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md "$ROOT"/.claude/skills/*/SKILL.md; do
	grep -q 'tools/validate/cli\.ts' "$skill_md" 2>/dev/null || continue
	grep -qiE 'exit 2|exits (0 or )?2' "$skill_md" || exit2_missing="$exit2_missing $(basename "$(dirname "$skill_md")")"
done
[ -z "$exit2_missing" ]
record "every skill that runs a validator says what exit 2 means" $? "missing:$exit2_missing"
# The exit table under a validator command, the first table after it, has a row for exit 2. The grep
# above passes on any "exit 2" in the file, another script's included, while that table can still send
# exit 2 to its fix-and-re-run row.
exit2_rowless=$(for f in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md "$ROOT"/.claude/skills/*/SKILL.md; do
	[ -f "$f" ] || continue
	awk '
		/^ *```/ { if (infence) { infence = 0; validator = block_cli } else { infence = 1; block_cli = 0 }; next }
		infence { if ($0 ~ /tools\/validate\/cli\.ts/) block_cli = 1; next }
		validator && /^\|/ {
			if (!intable) { intable = 1; has2 = 0; tline = FNR; next }
			if ($0 ~ /^\| *-+ *\|/) next
			cell = $0; sub(/^\| */, "", cell); sub(/ *\|.*/, "", cell)
			if (cell ~ /(^|[^0-9])2([^0-9]|$)/) has2 = 1
			next
		}
		intable { if (!has2) print " " FILENAME ":" tline; intable = 0; validator = 0 }
		END { if (intable && !has2) print " " FILENAME ":" tline }' "$f"
done)
[ -z "$exit2_rowless" ]
record "every exit table under a validator command has a row for exit 2" $? "no exit-2 row:$exit2_rowless"

# A pack nothing invokes is either dead or a step someone forgot to wire. The repo-local dev
# skills count as wiring: a pack whose subject is this repo's own prose is consumed from there
# and nowhere a project runs, and it still ships, because the tool is one tier.
unwired=""
for pack_file in "$PLUGIN/tools/validate/packs"/*.json; do
	v=$(basename "$pack_file" .json)
	grep -rqE "tools/validate/cli\.ts\"? $v" "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md "$ROOT"/.claude/skills/*/SKILL.md 2>/dev/null || unwired="$unwired $v"
done
[ -z "$unwired" ]
record "every validator pack is invoked by at least one skill" $? "unwired:$unwired"

# --- Every skill invokes the validator the same way, and the root README knows tools/ exists ---
# The call is carried literally in each skill (a skill may not cite another's SKILL.md), so
# parity is the rule: one drifted prefix is a step that dies at run time in that skill only.

forms=$(grep -ohE 'node "[^"]*tools/validate/cli\.ts"' "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md \
	2>/dev/null | sort -u)
[ "$(printf '%s\n' "$forms" | grep -c .)" -le 1 ]
record "every skill invokes tools/validate identically" $? "forms found: $forms"

case "$forms" in
	'node "${CLAUDE_PLUGIN_ROOT}/tools/validate/cli.ts"'|"") ok=0 ;;
	*) ok=1 ;;
esac
record "the validator is invoked through \${CLAUDE_PLUGIN_ROOT}" $ok \
	"found '$forms' — a relative path resolves against the project, not the plugin"

# --- Every ${CLAUDE_PLUGIN_ROOT} path a run executes is one quoted word ---
# The placeholder is substituted as text, so an install path with a space splits an unquoted one into
# several words. Flagged: after whitespace, `=` or line start, or opening a code span that holds a
# space (a command with arguments). A backticked bare path names a location and is left alone.
unquoted_root=$(grep -rnE --include='*.md' --exclude-dir=node_modules \
	'(^|[[:space:]=])\$\{?CLAUDE_PLUGIN_ROOT|`\$\{?CLAUDE_PLUGIN_ROOT[^` ]* [^`]*`' "$PLUGIN" 2>/dev/null)
[ -z "$unquoted_root" ]
record "no plugin .md runs a \${CLAUDE_PLUGIN_ROOT} path unquoted" $? \
	"quote the path word, as sh \"\${CLAUDE_PLUGIN_ROOT}/…\" — $unquoted_root"

# The project-side path a plugin script is handed splits the same way: count-tasks.sh reports section
# filenames with spaces whole, and the line that passes one on writes it as a `{placeholder}`.
unquoted_arg=$(grep -rnE --include='*.md' --exclude-dir=node_modules \
	'CLAUDE_PLUGIN_ROOT\}/[^"]*\.sh"[^`]*[[:space:]]\{[^}]+\}' "$PLUGIN" 2>/dev/null)
[ -z "$unquoted_arg" ]
record "no plugin script line hands it an unquoted {placeholder} path" $? \
	"quote the placeholder, as --check \"{file}\" — $unquoted_arg"

# A skill that relays finalize-stamp.sh's verdict spells it as the script prints it, read from the
# script's own --help, so a reader matching the status word against the prose finds it.
stamp_words=$(sh "$PLUGIN/skills/finalize-plan/scripts/finalize-stamp.sh" --help 2>/dev/null \
	| sed -n 's/.*finalize: \([a-z|-]*\) <doc>.*/\1/p' | head -1)
[ -n "$stamp_words" ]
record "finalize-stamp.sh --help names its verdict words" $? "the 'finalize: …|… <doc>' line moved"
respelled=""
for word in $(printf '%s' "$stamp_words" | tr '|' ' '); do
	spaced=$(printf '%s' "$word" | tr '-' ' ')
	[ "$spaced" = "$word" ] && continue
	hit=$(grep -rln --include='*.md' "$spaced" "$PLUGIN/skills" 2>/dev/null)
	[ -n "$hit" ] && respelled="$respelled $word:$hit"
done
[ -z "$respelled" ]
record "no skill respells a finalize-stamp verdict with spaces" $? "spell it as the script prints it —$respelled"

missing_dir=""
for d in "$PLUGIN"/*/; do
	name=$(basename "$d")
	# Anchored to the tree's own indentation for a plugin subdirectory: a bare name match
	# also hits the repo-root `tools/skill-usage.sh` line and passes for the wrong reason.
	grep -qE "^  $name/" "$ROOT/README.md" 2>/dev/null || missing_dir="$missing_dir $name"
done
[ -z "$missing_dir" ]
record "the root README's tree names every top-level plugin directory" $? \
	"absent from README.md:$missing_dir"

# --- --soft is a property of the pack, not of the caller who happened to type it ---
# A pack marked soft has a correct answer without the model; one that is not exists to verify,
# and running it soft would let it report nothing and read as clean. Either mismatch is a
# behaviour change nothing else would catch.
soft_mismatch=""
for pack_file in "$PLUGIN/tools/validate/packs"/*.json; do
	v=$(basename "$pack_file" .json)
	declared=$(jq -r '.soft // false' "$pack_file" 2>/dev/null)
	for skill_md in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md; do
		call=$(sed -n "s|.*tools/validate/cli\.ts\" $v .*|&|p" "$skill_md" 2>/dev/null)
		[ -n "$call" ] || continue
		# The flag may sit on a continuation line, so search the whole invocation block.
		used=$(awk -v v="$v" '
			index($0, "tools/validate/cli.ts\" " v " ") { inv = 1 }
			inv { buf = buf $0 " " ; if ($0 !~ /\\$/) { inv = 0 } }
			END { print (buf ~ /--soft/) ? "true" : "false" }
		' "$skill_md")
		[ "$declared" = "$used" ] || soft_mismatch="$soft_mismatch $(basename "$(dirname "$skill_md")"):$v(pack=$declared,call=$used)"
	done
done
[ -z "$soft_mismatch" ]
record "each skill's --soft use matches the pack's own declaration" $? "$soft_mismatch"

# --- No vendored code, or the exclusion above hides authored files ---

vendored=$(find "$PLUGIN" -type d -name node_modules -prune 2>/dev/null | sed "s|^$PLUGIN/||" | sort)
[ -z "$vendored" ]
record "no node_modules folder exists under the plugin" $? \
	"found: $vendored — the authoring scans skip node_modules, so files there would go unchecked"

# --- Invariant #1: one config file, one filename, no second config surface ---

others=$(grep -rhoE '[A-Za-z.-]+\.config\.json' "$SKILLS" 2>/dev/null \
	| sort -u | grep -v '^workflow\.config\.json$')
[ -z "$others" ]
record "skills name no config file other than workflow.config.json (invariant #1)" $? "$others"

# Every skill but these three runs the lookup in its first step: init and update write the config and
# name it (the allow-list check near the end of this file holds that), and personal-setup reads none
# (the no-config block below holds that).
for skill_dir in "$SKILLS"/*/; do
	skill=$(basename "$skill_dir")
	case "$skill" in init|update|personal-setup) continue ;; esac
	awk '/^## / && n { exit } /^## Step/ { n = 1 } n' "$skill_dir/SKILL.md" \
		| grep -qxF 'sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root .'
	record "$skill runs the config lookup" $? "its first ## Step section holds no resolve-config.sh --project-root . line"
done

# --- Skill frontmatter: name matches directory, description present ---

for skill_dir in "$SKILLS"/*/; do
	skill=$(basename "$skill_dir")
	declared=$(sed -n 's/^name: *//p' "$skill_dir/SKILL.md" | head -1)
	[ "$declared" = "$skill" ]
	record "$skill frontmatter name matches its directory" $? "declared '$declared'"
	grep -q '^description:' "$skill_dir/SKILL.md"
	record "$skill has a frontmatter description" $?
done

# --- The front page and CONTRIBUTING list every skill (step 7 of "Adding a new skill") ---

# Match the table row / command-list entry specifically, not the name appearing anywhere in
# the file — prose and bare fenced invocations elsewhere in both files mention these skills,
# so a looser grep passes even with the entry deleted (two versions of this check did exactly
# that until a mutation test caught them).

# The table rows of one section: from the heading line given up to the next heading of its level or
# higher. A roster row anchored to its section cannot pass on a same-named row of another table.
section_rows() {   # <file> <heading line>
	awk -v head="$2" '
		BEGIN { level = index(head, " ") - 1 }
		$0 == head { on = 1; next }
		on && /^#+ / { if (index($0, " ") - 1 <= level) exit }
		on && /^\| /' "$1"
}
#
# `init` is the documented exception: it's presented in the Bootstrap section as a one-off
# invocation, not in the day-to-day command list, so it's exempted by name rather than
# letting a bare `/pdex:init` line satisfy the check for every skill.
readme_list_exempt="init"

for skill_dir in "$SKILLS"/*/; do
	skill=$(basename "$skill_dir")

	section_rows "$ROOT/CONTRIBUTING.md" "### The shipped skills" | grep -qE "^\| *\`$skill\` *\|"
	record "CONTRIBUTING's shipped-skills table has a row for $skill" $?

	case " $readme_list_exempt " in
		*" $skill "*)
			# Still must be documented *somewhere* as an invocable command.
			grep -qE "^/pdex:$skill( |\$)" "$ROOT/README.md"
			record "root README documents /pdex:$skill (list-exempt)" $?
			;;
		*)
			# The day-to-day block's entries are `/pdex:<name>` + whitespace +
			# a description on one line; a bare invocation in a fenced example is not that.
			grep -qE "^/pdex:$skill[[:space:]]+[^[:space:]]" "$ROOT/README.md"
			record "root README's command list has a described entry for $skill" $?
			;;
	esac
done

# --- commands/ holds prompt shorthands: the owner's prompt verbatim, nothing more ---
# The directory is the declaration (CONTRIBUTING "Adding a prompt shorthand"): a command has no
# steps and reads no config, except that fix-comments runs the lookup for its one comments: line,
# so the skill rules above skip it. A command that grows a heading or past
# its cap is a skill, and moves to skills/.

command_files=0
for cmd in "$PLUGIN"/commands/*.md; do
	[ -f "$cmd" ] || continue
	command_files=$((command_files + 1))
	name=$(basename "$cmd" .md)
	grep -q '^description:' "$cmd" && grep -q 'TRIGGER when:' "$cmd"
	record "command $name has a frontmatter description with a TRIGGER line" $?
	! awk 'NR == 1 && /^---$/ { fm = 1; next } fm && /^---$/ { fm = 0; next } !fm' "$cmd" | grep -q '^#'
	record "command $name stays a prompt: no headings, no steps" $? \
		"a command with steps is a skill — move it to skills/<name>/SKILL.md"
	words=$(wc -w < "$cmd" | tr -d ' ')
	[ "$words" -le 200 ]
	record "command $name is within the 200-word prompt cap" $? "words=$words"
	unresolved=""
	for ref in $(grep -oE '\.\./[A-Za-z0-9_./-]+\.md' "$cmd"); do
		[ -f "$PLUGIN/commands/$ref" ] || unresolved="$unresolved $ref"
	done
	[ -z "$unresolved" ]
	record "command $name's relative paths resolve from commands/" $? "unresolved:$unresolved"
	unresolved_root=""
	for ref in $(grep -oE '\$\{CLAUDE_PLUGIN_ROOT\}/[A-Za-z0-9_./-]+' "$cmd" | sort -u); do
		rel=${ref#*\}/}
		[ -e "$PLUGIN/${rel%.}" ] || unresolved_root="$unresolved_root $ref"
	done
	[ -z "$unresolved_root" ]
	record "command $name's \${CLAUDE_PLUGIN_ROOT} paths resolve from the plugin root" $? \
		"unresolved:$unresolved_root"
	section_rows "$ROOT/CONTRIBUTING.md" "## Adding a prompt shorthand" | grep -qE "^\| *\`$name\` *\|"
	record "CONTRIBUTING's prompt-shorthand table has a row for $name" $?
	grep -qE "^/pdex:$name[[:space:]]+[^[:space:]]" "$ROOT/README.md"
	record "root README's command list has a described entry for $name" $?
done
[ "$command_files" -ge 1 ]
record "…and commands/ is non-empty, so the checks above examined something" $? "files=$command_files"

# --- Everything the plugin ships is documented where a list claims to name it ---
# The skill tables above were the only documented-coverage check, so a pack, an agent, a slot or a
# hook could ship with nothing naming it: a list reads as complete because a roster always does.
# Each of these is a list a human is expected to trust. Coverage is the mechanical half — the prose
# describing each item stays hand-written, which is the half a generator would make worse.

# The pack rosters use human labels ("CSS design tokens"), not filenames, so each pack declares its
# own label INSIDE the `<!-- placeholders: … -->` authoring comment — the one place that is stripped
# at render time, so a project's rule file never carries it. Anchored to the paragraph that does the
# listing: the front page mentions packs elsewhere, and a file-wide grep passes on those mentions alone.
prose_para() {   # <file> <anchor phrase> — the paragraph containing it, whitespace squeezed
	awk -v anchor="$2" 'BEGIN { RS = ""; ORS = "\n" }
	     index($0, anchor) { gsub(/[[:space:]]+/, " "); print; exit }' "$1"
}

# How many paragraphs match — more than one and the loop below reads the wrong (first) paragraph,
# failing every label against prose that is correct, with nothing naming the real cause.
prose_para_count() {
	awk -v anchor="$2" 'BEGIN { RS = "" } index($0, anchor) { n++ } END { print n + 0 }' "$1"
}

root_packs_para=$(prose_para "$ROOT/README.md" "stack packs apply")
[ -n "$root_packs_para" ]
paras_found=$?
record "the front page still has a findable pack-list paragraph" "$paras_found" \
	"anchor: 'stack packs apply' — reword it and every label below fails against correct prose, so
	fix this line first"

root_para_n=$(prose_para_count "$ROOT/README.md" "stack packs apply")
[ "$root_para_n" = 1 ]
record "…and the anchor matches exactly one paragraph" $? \
	"root=$root_para_n — a second match means the labels are checked against the wrong paragraph"

for pack in "$STACKS"/*.md; do
	pack_name=$(basename "$pack" .md)
	label=$(sed -n 's/^ *label: *\(.*[^ ]\) *-->.*/\1/p' "$pack" | head -1)

	# With the anchor gone there is no paragraph to check against; one failure above is the finding.
	[ "$paras_found" -eq 0 ] || continue

	[ -n "$label" ]
	record "$pack_name declares a label: in its authoring comment" $?
	[ -z "$label" ] && continue

	# Delimited, not substring: `auth` is inside "authentication" and "authoring", and `Zero` inside
	# "ZeroCache" — both plausible words for this very paragraph, so a plain grep let a pack drop
	# out of the roster while still reporting green.
	printf '%s' "$root_packs_para" | grep -qE "[(, ]$label[,)]"
	record "root README's pack list names $pack_name (as \"$label\")" $?
done

# A pack with no `paths:` frontmatter binds no files at all: it installs, reads as active, and never
# loads. The rendered-glob checks all assume the block exists.
for pack in "$STACKS"/*.md; do
	pack_name=$(basename "$pack" .md)
	grep -q '^paths:' "$pack"
	record "$pack_name declares a paths: frontmatter block" $?
done

# ...and no entry in that block may be subsumed by another entry of the same pack. A redundant glob
# adds no routing power (a match is a boolean OR) and does add a failure: render-pack.sh --check-paths
# reports exit 7 per UNBOUND ENTRY, `update` Step 2 counts an entry binding nothing as drift, and Step
# 3's question-free exit then becomes unreachable on a project where nothing is wrong — the pack's own
# conventions can make a narrower glob legitimately empty (a project whose serializers are all nested
# in their views has no serializers.py to bind). Subsumption is tested by matching one entry's literal
# text against another as a `case` pattern, which is exact for the shape that recurs here
# (`<P>/**/*.py` beside `<P>/**/views*.py`) and quiet on genuinely disjoint globs.
for pack in "$STACKS"/*.md; do
	pack_name=$(basename "$pack" .md)
	entries=$(awk '/^---$/ { n++; next } n == 1' "$pack" \
		| sed -n "s/^ *- *'\(.*\)' *\$/\1/p")
	subsumed=""
	for entry in $entries; do
		for other in $entries; do
			[ "$entry" = "$other" ] && continue
			case "$entry" in
				$other) subsumed="$subsumed $entry(by:$other)" ;;
			esac
		done
	done
	[ -z "$subsumed" ]
	record "$pack_name lists no paths: entry another entry already subsumes" $? \
		"a redundant glob is a separate exit-7 trigger, never extra coverage:$subsumed"
done

# Non-vacuity: an empty entry list makes the loop above examine nothing while reporting green, which
# is what a changed quoting style in a pack's frontmatter would silently produce.
entry_total=0
for pack in "$STACKS"/*.md; do
	n=$(awk '/^---$/ { n++; next } n == 1' "$pack" | sed -n "s/^ *- *'.*' *\$/x/p" | grep -c '')
	entry_total=$((entry_total + n))
done
[ "$entry_total" -ge 12 ]
record "…and that check read a populated set of paths: entries" $? "entries seen=$entry_total"

# A pack whose rules govern the service layer must BIND it. {{SERVICE_LAYER_DIR}} names a directory
# of plain source files, so no extension glob elsewhere in the block reaches them and no other token
# is guaranteed to contain them — a diff touching only services then matches nothing and the pack's
# own reviewer never sees it, while the pack's prose and its `## Reviewer` line both claim coverage.
# Scoped to this token: a body-only directory token is legitimate where the pack governs what is
# WRITTEN INTO that directory rather than the code there (paraglide's {{MESSAGES_DIR}}).
for pack in "$STACKS"/*.md; do
	pack_name=$(basename "$pack" .md)
	body_has=$(awk '/^---$/ { n++; next } n >= 2' "$pack" | grep -c 'SERVICE_LAYER_DIR')
	fm_has=$(awk '/^---$/ { n++; next } n == 1' "$pack" | grep -c 'SERVICE_LAYER_DIR')
	[ "$body_has" -eq 0 ] || [ "$fm_has" -gt 0 ]
	record "$pack_name binds {{SERVICE_LAYER_DIR}} in paths: if its rules govern it" $? \
		"the service layer's files match no extension glob, so nothing else routes them"
done

for agent_file in "$PLUGIN"/agents/reviewer-*.md; do
	agent_name=$(basename "$agent_file" .md)
	section_rows "$ROOT/CONTRIBUTING.md" "### The shipped reviewer agents" | grep -qE "^\| *\`$agent_name\` *\|"
	record "CONTRIBUTING's shipped-agents table has a row for $agent_name" $?
done

for slot_file in "$SLOTS"/*.md; do
	slot_id=$(sed -n 's/^slot: *//p' "$slot_file" | head -1)
	[ -n "$slot_id" ] && section_rows "$ROOT/CONTRIBUTING.md" "## Adding a new slot (skill-extension point)" \
		| grep -qE "^\| *\`$slot_id\` *\|"
	record "CONTRIBUTING's slot table has a row for ${slot_id:-<unnamed>}" $?
done

# The front page's Hooks table documents what each wired hook does; an undocumented one is invisible to
# anyone deciding whether to install this plugin. A row names the hook in its first cell, without .sh. Read from hooks.json rather than from the directory: a
# script that exists but is wired nowhere is hooks-wiring.test.sh's finding, not this file's.
# The commands quote their path ("${CLAUDE_PLUGIN_ROOT}/…"), so the quotes go before the name is cut.
wired_hooks=$(jq -r '.. | objects | select(has("command")) | .command' "$PLUGIN/hooks/hooks.json" \
	2>/dev/null | tr -d '"' | sed 's#.*/##' | sort -u)
wired_hook_n=$(printf '%s' "$wired_hooks" | grep -c '')
[ "$wired_hook_n" -ge 5 ]
record "hooks.json yields a wired-hook list to check the README against" $? \
	"wired=$wired_hook_n — an empty or unparseable hooks.json silently skips every check below"

for wired in $wired_hooks; do
	section_rows "$ROOT/README.md" "## Hooks" | awk -F'|' -v h="\`${wired%.sh}\`" 'index($2, h) { found = 1 } END { exit !found }'
	record "the front page's Hooks table has a row for $wired" $?
done

# --- Every field the schema documents is a field init actually asks for ---
# CONTRIBUTING: "add it to config-schema.md AND to init's interview steps so it actually gets asked."
# Only the first half was enforced (validate-config.sh's list is compared to the example), so a field
# could be documented, validated, reported missing by `update` — and never once asked by `init`.
#
# The obvious check — every field named in init's prose — is the WRONG one, and writing it is how
# this got understood: six fields are asked in shorthand ("`check` and `test` commands", "their
# extension lists"), and demanding the dotted key would push a copy of the schema into init, which is
# the anti-drift rule inverted. So init sweeps the reference itself at Step 6, the way `update` does,
# and what is asserted is that the sweep is still there. Derivation beats enumeration here too.

# Anchored to Step 6's own block: the phrase alone is satisfiable by any stray line, so deleting the
# sweep imperative and leaving the words elsewhere passed. Both halves must sit in the step that runs
# the sweep — the reference it reads, and the instruction to ask for what the interview missed.
init_step6=$(awk '/^## Step 6:/ { grab = 1; next } grab && /^## Step / { exit } grab { print }' "$INIT")
printf '%s' "$init_step6" | grep -qF 'references/config-schema.md' \
	&& printf '%s' "$init_step6" | grep -qF "no interview step of its own"
record "init Step 6 sweeps the schema reference for fields its interview steps missed" $? \
	"Step 6 must name references/config-schema.md AND carry the sweep clause ending
	'no interview step of its own'"

# --- The reviewers' verdict vocabulary is what `review` Step 4 aggregates on ---
# "all Approve = ready to ship; any Request Changes = needs work" is a parse of every reviewer agent
# this plugin ships. An agent that renames its verdict line, or drops a section, degrades to "a
# launched reviewer that returned no verdict" — reported, but silently weaker than a real review.

for agent_file in "$PLUGIN"/agents/reviewer-*.md; do
	agent_name=$(basename "$agent_file" .md)

	grep -qF '**Verdict:** Approve | Request Changes | Comment' "$agent_file"
	record "$agent_name emits the verdict line review aggregates on" $?

	missing_sections=""
	for section in "Critical" "Warning" "Suggestion"; do
		grep -qF "### $section" "$agent_file" || missing_sections="$missing_sections '$section'"
	done
	[ -z "$missing_sections" ]
	record "$agent_name emits the three severity headings review groups on" $? "missing:$missing_sections"
done

# The other end of the same contract. Pinning only the producers let the aggregator be renamed
# ("Ship It" / "Needs Work") with every reviewer still emitting a verdict it no longer recognizes —
# the same silently-weaker-review failure, approached from the reading side.
missing_verdicts=""
for verdict in "Approve" "Request Changes" "Comment"; do
	grep -qF "$verdict" "$SKILLS/review/SKILL.md" || missing_verdicts="$missing_verdicts '$verdict'"
done
[ -z "$missing_verdicts" ]
record "review Step 4 aggregates on the vocabulary its reviewers emit" $? "missing:$missing_verdicts"

# --- The kit contract: its headings, the kit's five sections and the feature file's four ---
# verify-kit Step 3 writes every kit and feature file by these headings.
KIT_CONTRACT="$SKILLS/verify-kit/references/kit-contract.md"
kit_headings=$(grep '^## ' "$KIT_CONTRACT" | tr '\n' '|')
[ "$kit_headings" = '## Where a kit lives|## Frontmatter and status|## The SKILL.md sections|## Feature files|## Login|## Rules every drive keeps|## Verdicts|' ]
record "kit-contract.md has its seven headings, in order" $? "found: $kit_headings"
kit_sections=$(awk '/^## The SKILL.md sections$/ { grab = 1; next } grab && /^## / { exit } grab && /^### / { print }' \
	"$KIT_CONTRACT" | tr '\n' '|')
[ "$kit_sections" = '### Launch|### Doctor|### Drive|### Evidence|### Cleanup|' ]
record "kit-contract.md declares the kit's five sections, in order" $? "found: $kit_sections"
feature_sections=$(awk '/^## Feature files$/ { grab = 1; next } grab && /^## / { exit } grab && /^### / { print }' \
	"$KIT_CONTRACT" | tr '\n' '|')
[ "$feature_sections" = '### How a user reaches it|### Driving it|### Proof|### Gotchas|' ]
record "kit-contract.md declares the feature file's four sections, in order" $? "found: $feature_sections"

# --- The comment-style rule is one file with three kinds of reader, and no reader carries a copy ---
# `review/references/comment-style.md` is the rule every comment and doc paragraph follows. Three
# kinds of reader point at it: every writing skill names its `## Comments` section at the step that
# writes (a long-context run has forgotten CLAUDE.md by then; the fresh read is the point); `review`
# Step 3 appends the whole file to every reviewer prompt (a fresh reviewer is the last reader with
# room for it); and the CLAUDE.md template appends its `## Comments` section to a consuming project.
# The alternative — the same paragraph pasted into every agent file, every skill and the template — is
# the anti-drift invariant inverted, so every reader is pinned to POINT, and the phrases only the
# rule itself would use are grepped out of every other runtime file.

COMMENT_STYLE="$SKILLS/review/references/comment-style.md"
# Phrases that read as a second copy of the rule wherever they appear outside it.
comment_style_copy='never redundant|future-facing|ledger ID outside|directive line always stands alone'

# The `comments:` line picks one of the first two sections, and a slice runs from its heading to the
# next `## `, so the order is part of the contract: `## Agentic comments` between the other two.
cs_headings=$(grep -E '^## ' "$COMMENT_STYLE" 2>/dev/null | tr '\n' '|')
[ "$cs_headings" = '## Comments|## Agentic comments|## Reviewing against it|' ]
record "comment-style.md has the three headings its readers slice on, in order" $? \
	"needs '## Comments', '## Agentic comments', '## Reviewing against it' in that order; has: $cs_headings"

# The opening lines are what a reader reads before it knows which section applies: they map each
# value of the lookup's `comments:` line to its section and name the value taken without the line.
cs_opening=$(awk '/^## /{ exit } { print }' "$COMMENT_STYLE" 2>/dev/null | tr '\n' ' ')
printf '%s' "$cs_opening" | grep -qF '`comments:` line' \
	&& printf '%s' "$cs_opening" | grep -qF '`default` names `## Comments`' \
	&& printf '%s' "$cs_opening" | grep -qF '`agentic` names `## Agentic comments`' \
	&& printf '%s' "$cs_opening" | grep -qF 'whose line is `invalid`, or with no such line, takes `default`'
record "comment-style.md's opening lines map both comments: values to their sections" $? \
	"before the first heading: the \`comments:\` line, \`default\` names \`## Comments\`, \`agentic\` names \`## Agentic comments\`, and \`default\` for an \`invalid\` line or none"

# `## Agentic comments` is pasted into briefs and appended to a project's instructions file without
# the rest of the file, so it names no other section, and its directive list is the closed list of
# comment-forms.awk (the hook's only copy) named in full: an open list lets a writer use a directive
# the hook then quotes as fitting no form.
cs_agentic=$(awk '/^## Agentic comments$/ { grab = 1; next } grab && /^## / { exit } grab { print }' \
	"$COMMENT_STYLE" 2>/dev/null)
[ -n "$cs_agentic" ] && ! printf '%s\n' "$cs_agentic" | grep -qF '## '
record "comment-style.md's ## Agentic comments names no other ## section" $? \
	"the text from '## Agentic comments' to the next '## ' heading must not name a '## ' heading"
[ -n "$cs_agentic" ] && ! printf '%s\n' "$cs_agentic" | grep -qiF 'such as'
record "comment-style.md's ## Agentic comments holds no open 'such as' list" $?
# The hook refuses a reason with code after it on its line (`/* why: x */ code()`), so the Reason
# bullet names where a reason stands and the one place it never stands.
cs_reason=$(printf '%s\n' "$cs_agentic" \
	| awk '/^- \*\*Reason\.\*\*/ { grab = 1; print; next } grab && /^(- |$)/ { exit } grab { print }' \
	| tr '\n' ' ' | tr -s ' ')
printf '%s' "$cs_reason" | grep -qF 'It stands alone or last on its line, never before code.'
record "comment-style.md's Reason bullet says a reason never stands before code on its line" $? \
	"the - **Reason.** bullet of ## Agentic comments must hold: It stands alone or last on its line, never before code."
cf_directives=$(sed -n 's/.*text ~ \/\^(\(.*\))\/.*/\1/p' "$PLUGIN/hooks/scripts/comment-forms.awk" 2>/dev/null \
	| tr '|' '\n' | sed 's/[[:space:]]*$//' | grep -v '^$')
# The section lists them comma separated in a fence; each item is matched whole.
cs_items=$(printf '%s\n' "$cs_agentic" | awk '{ gsub(/,/, "\n"); print }' \
	| sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
cf_missing=""
cf_count=0
while IFS= read -r d; do
	[ -n "$d" ] || continue
	cf_count=$((cf_count + 1))
	printf '%s\n' "$cs_items" | grep -qxF "$d" || cf_missing="$cf_missing [$d]"
done <<EOF
$cf_directives
EOF
[ "$cf_count" -ge 10 ] && [ -z "$cf_missing" ]
record "comment-style.md's ## Agentic comments names every directive of comment-forms.awk" $? \
	"directives read from cf_directive: $cf_count (needs at least 10); not an item of the section's comma list:$cf_missing"

# The PARAGRAPH that names the file must be the one that says where it goes: Step 3 also injects the
# `review.additionalCriteria` slot "to every reviewer's prompt", so a step-wide grep for that phrase
# passes with the rule read and then never injected.
review_step3=$(awk '/^## Step 3:/ { grab = 1; next } grab && /^## Step / { exit } grab { print }' \
	"$SKILLS/review/SKILL.md")
injection_para=$(printf '%s\n' "$review_step3" | awk 'BEGIN { RS = ""; ORS = "\n" }
	index($0, "references/comment-style.md") { gsub(/[[:space:]]+/, " "); print; exit }')
[ -n "$injection_para" ] && printf '%s' "$injection_para" | grep -qF "reviewer's prompt"
record "review Step 3 injects comment-style.md into every reviewer prompt" $? \
	"the Step 3 paragraph naming references/comment-style.md must say it goes into each reviewer's prompt"

# The reviewer runs no lookup, so the mode and the public entries reach it only as lines of its
# prompt, in the same paragraph that appends the file.
printf '%s' "$injection_para" | grep -qF 'append the line `Comments: {comments}`' \
	&& printf '%s' "$injection_para" | grep -qF '`comments:` line' \
	&& printf '%s' "$injection_para" | grep -qF '`Public entries: {globs}`' \
	&& printf '%s' "$injection_para" | grep -qF '`comments.publicEntries`'
record "review Step 3 appends the Comments: and Public entries: lines" $? \
	"the Step 3 paragraph naming references/comment-style.md must append \`Comments: {comments}\` from the \`comments:\` line and \`Public entries: {globs}\` from \`comments.publicEntries\`"

criteria_copies=$(grep -rlniE "$comment_style_copy" "$PLUGIN/agents" 2>/dev/null)
[ -z "$criteria_copies" ]
record "no reviewer agent carries its own copy of the comment-style rule" $? "$criteria_copies"

# CLAUDE_PLUGIN_ROOT is replaced only in a skill's own text, never set in a shell, so a command built
# on it in this appended file is a missing path; the reviewer gets its folders from a Step 3 line.
! grep -qF 'CLAUDE_PLUGIN_ROOT' "$COMMENT_STYLE"
record "comment-style.md names no CLAUDE_PLUGIN_ROOT command a reviewer cannot run" $?
grep -qF 'Exempt folders:' "$SKILLS/review/SKILL.md" && grep -qF 'Exempt folders:' "$COMMENT_STYLE"
record "review Step 3 and comment-style.md both name the Exempt folders line" $?

# --- The finding format: one shape for the finder and the reporter (CONTRIBUTING has the why) ---
# The same injection contract as comment-style.md, and the same failure if it slips: a reviewer that
# never receives the shape falls back to whatever prose it likes, and Step 4 has nothing to comb.
FINDING_FORMAT="$SKILLS/review/references/finding-format.md"
[ -f "$FINDING_FORMAT" ] \
	&& grep -q '^## A finding$' "$FINDING_FORMAT" \
	&& grep -q '^## Nothing to report$' "$FINDING_FORMAT" \
	&& grep -q '^## Aggregating$' "$FINDING_FORMAT" \
	&& grep -qF '**Headline**' "$FINDING_FORMAT" && grep -qF '**What**' "$FINDING_FORMAT" \
	&& grep -qF '**Why**' "$FINDING_FORMAT" && grep -qF '**Fix**' "$FINDING_FORMAT" \
	&& grep -qF 'Zero findings is a complete review' "$FINDING_FORMAT"
record "finding-format.md carries the shape, the clean-reviewer line and the aggregating rules" $? \
	"needs '## A finding' with the four labels, '## Nothing to report' saying zero findings is complete, '## Aggregating'"

injection_para=$(printf '%s\n' "$review_step3" | awk 'BEGIN { RS = ""; ORS = "\n" }
	index($0, "references/finding-format.md") { gsub(/[[:space:]]+/, " "); print; exit }')
[ -n "$injection_para" ] && printf '%s' "$injection_para" | grep -qF "reviewer's prompt"
record "review Step 3 injects finding-format.md into every reviewer prompt" $? \
	"the Step 3 paragraph naming references/finding-format.md must say it goes into each reviewer's prompt"

# The reporter side: Step 4 groups on the three severities, keeps a clean reviewer's line, and combs
# rather than rewrites — the Fix-length rule is the one an aggregating agent quietly drops first.
review_step4=$(awk '/^## Step 4:/ { grab = 1; next } grab && /^## / { exit } grab { print }' \
	"$SKILLS/review/SKILL.md")
review_step4=$(printf '%s' "$review_step4" | tr -s '[:space:]' ' ')   # a rewrap must not break a pinned phrase
missing=""
for phrase in '########### Critical ###########' '########### Warnings ###########' \
	'########### Suggestions ###########' '**Nothing to report**' '**Reviewers run**' '**Notes**' 'one-line Why' \
	'two lines or fewer' 'without a concrete Why is dropped'; do
	printf '%s' "$review_step4" | grep -qF -- "$phrase" || missing="$missing '$phrase'"
done
[ -z "$missing" ]
record "review Step 4 groups by severity and combs by the finding format's rules" $? "missing:$missing"

# The fork boundary: the orchestrator's report reaches the USER only through the calling agent, whose
# own harness tells it to "relay what matters" — i.e. summarize. A banner that only forbids acting
# leaves the shape to die there, which is exactly what happened on the first live run. So the banner
# has to ask for a verbatim relay, and the format has to close the report to its sections (or a
# cleared-items paragraph reappears as prose).
printf '%s' "$review_step4" | grep -qF 'FOR THE RELAYING AGENT — NOT FOR THE USER' \
	&& printf '%s' "$review_step4" | grep -qF 'reproduce it in full, unsummarized' \
	&& printf '%s' "$review_step4" | grep -qF 'this banner; add at most one line of your own'
record "review Step 4's banner asks the calling agent to relay the report verbatim and keep the banner" $?
grep -qF 'The report is the sections `## Layout` names and nothing else' "$FINDING_FORMAT"
record "finding-format.md closes the report to its sections — no cleared-items prose" $?
# The second live run: the banner reached the user and the report was a wall of text. Layout is
# a contract too — separators a reader can scan by, air between the four parts, one place for caveats.
grep -q '^## Layout$' "$FINDING_FORMAT" && grep -qF '###########' "$FINDING_FORMAT" \
	&& grep -qF '...........' "$FINDING_FORMAT" && grep -qF '**Notes**' "$FINDING_FORMAT" \
	&& grep -qF 'a blank line between the four parts' "$FINDING_FORMAT"
record "finding-format.md lays the report out: category and finding separators, blank-lined parts, Notes" $?

# The unit of prose review is the section, not the hunk (CONTRIBUTING, "what counts as a finding").
# Two readers apply it — the dev review skill and every reviewer via the comment-style rule — and one
# phrase pins both so a rewording in one place shows up here.
for reader in "$ROOT/.claude/skills/workspace-review/SKILL.md" "$COMMENT_STYLE"; do
	[ -f "$reader" ] || continue
	grep -qF 'the whole section it sits in' "$reader"
	status=$?
	reader_name=$(basename "$(dirname "$reader")")/$(basename "$reader")
	record "$reader_name reads a changed paragraph with the whole section it sits in" "$status"
done

# What every agent must and must not carry. The removed lines are the ones a "helpful" round tends
# to put back: a checklist transcript, a positive-notes section, a scope re-derived from git that can
# widen past Step 2's exclusions, a per-agent no-op block, a second statement of read-only. The one
# read-only sentence stays in the agent file because that is what a directly-invoked reviewer loads —
# and it is the line a new agent gets written without.
for agent_file in "$PLUGIN"/agents/reviewer-*.md; do
	agent_name=$(basename "$agent_file" .md)

	grep -qF 'Your scope is the file list in your prompt' "$agent_file" \
		&& ! grep -q -- '--name-only' "$agent_file"
	record "$agent_name reviews the passed file list and never re-derives scope from git" $?

	[ "$(grep -cF 'never edit files or run verification' "$agent_file")" -eq 1 ] \
		&& ! grep -q '^Never run ' "$agent_file" && ! grep -q 'Do NOT run any formatter' "$agent_file"
	record "$agent_name states read-only exactly once" $?

	grep -qF 'in the finding format `review` appends to your prompt' "$agent_file" \
		&& ! grep -qF '**Why**' "$agent_file" && ! grep -qF '**Headline**' "$agent_file"
	record "$agent_name points at the finding format and carries no copy of it" $?

	leftovers=$(grep -nE 'Checklist Results|Positive Notes|Issues Found|changes are found in any changed file' "$agent_file")
	[ -z "$leftovers" ]
	record "$agent_name carries none of the retired output sections" $? "$leftovers"
done

# Reachability, the way the state grid means it: the fan-out can decide that NO reviewer applies, and
# a diff of nothing but decision records or knowledge docs is exactly the shape that lands there —
# the files most likely to carry narration are the ones no pack's `paths:` claims. Step 2.5 is where
# that branch stops, so the pass has to be named in Step 2.5's own block; an injection reachable only
# through a launched reviewer is unreachable for the diffs it matters most on.
review_step25=$(awk '/^## Step 2.5:/ { grab = 1; next } grab && /^## Step / { exit } grab { print }' \
	"$SKILLS/review/SKILL.md")
printf '%s' "$review_step25" | grep -qF 'comment-style pass'
record "review Step 2.5 keeps the comment-style pass reachable with no reviewer in scope" $? \
	"the no-reviewer branch must run the pass itself before it stops"

# …and reads the finding format there: the branch stops before Step 3, which is otherwise the only
# read of the file, so without its own read the pass reports in whatever shape it likes.
printf '%s' "$review_step25" | grep -qF 'references/finding-format.md'
record "review Step 2.5 reads finding-format.md before its own comment-style pass" $? \
	"the no-reviewer branch never reaches Step 3's read, so it needs one of its own"

# Why the fan-out never asks: CONTRIBUTING, "`review` launches its fan-out without asking".
printf '%s' "$review_step25" | grep -qF 'without asking' \
	&& ! printf '%s' "$review_step25" | grep -qiE 'confirm|wait for'
record "review Step 2.5 launches its fan-out without a confirmation stop" $? \
	"Step 2.5 must say 'without asking' and never ask to confirm"

# Step 2 picks reviewer-api and a whole-diff reviewer without any glob match, so an empty `stacks`
# or an unmatched diff is no reason to stop: the no-reviewer branch counts those rules first.
review_step25_flat=$(printf '%s' "$review_step25" | LC_ALL=C tr -s '\n[:space:]' ' ')
case "$review_step25_flat" in
	*'empty `stacks`'*) false ;;
	*'whole-diff'*'`reviewer-api`'*) true ;;
	*) false ;;
esac
record "review Step 2.5 decides no reviewer only after Step 2's whole-diff and reviewer-api rules" $? \
	"Step 2.5 must count both rules and never stop on an empty stacks alone"

# The orchestrated runs (CONTRIBUTING, "`review` hands back once"): a fork that waited on timers left them
# running past its hand-back and re-sent the report on each wake; forks added helper, judge and fork
# agents of their own; a validator re-run for its JSON shape disagreed with the first run.
review_step3_flat=$(printf '%s' "$review_step3" | tr -s '[:space:]' ' ')
printf '%s' "$review_step3_flat" | grep -qF 'Launch no other agent' \
	&& printf '%s' "$review_step3_flat" | grep -qF 'more than 40 files' \
	&& printf '%s' "$review_step3_flat" | grep -qF 'Never wait with a sleep, a timer or a Monitor' \
	&& printf '%s' "$review_step3_flat" | grep -qF 'stop every task you started' \
	&& printf '%s' "$review_step3_flat" | grep -qF 'Return it once'
record "review Step 3 bounds the fan-out, waits on reports not timers, and returns once" $?
# The agents Step 3's ban allows: each subagent agent-judge.md starts, its retry included. A ban
# without the exception leaves every keyless review choosing between the ban and agent-judge.md.
printf '%s' "$review_step3_flat" \
	| grep -qE 'Launch no other agent[^|]{0,120}only exception is each subagent that `references/agent-judge\.md` starts for a handed-over check' \
	&& ! printf '%s' "$review_step3_flat" | grep -qF 'at most one per check'
record "review Step 3's agent ban names each subagent agent-judge.md starts as its only exception" $?
review_step35=$(awk '/^## Step 3.5:/ { grab = 1; next } grab && /^## Step / { exit } grab { print }' \
	"$SKILLS/review/SKILL.md" | tr -s '[:space:]' ' ')
printf '%s' "$review_step35" | grep -qF 'Run each once, in the foreground' \
	&& [ "$(printf '%s' "$review_step35" | grep -oF -- '--root . --out {temp json}' | wc -l | tr -d ' ')" -eq 2 ] \
	&& printf '%s' "$review_step35" | grep -qF 'If more are, judge none'
record "review Step 3.5 runs each validator once with --out and caps the DECIDE rows it judges" $?
# A line the change did not add is an old defect or a caller the change broke; the validator marks it, the
# lead reads the Why, and only a tagged finding leaves the verdict. Step 3.5 writes the tag; the other two honor it.
printf '%s' "$review_step35" | grep -qF 'outside the diff' \
	&& printf '%s' "$review_step35" | grep -qF 'tag the finding `[pre-existing]`' \
	&& printf '%s' "$review_step35" | grep -qF 'When unsure, leave it untagged'
record "review Step 3.5 tags a finding outside the diff pre-existing only when its Why says the change did not cause it" $?
review_step4=$(awk '/^## Step 4:/ { grab = 1; next } grab && /^## Step / { exit } grab { print }' \
	"$SKILLS/review/SKILL.md" | tr -s '[:space:]' ' ')
printf '%s' "$review_step4" | grep -qF 'rests only on `[pre-existing]` findings counts as Comment'
record "review Step 4 keeps a Request Changes that rests only on pre-existing findings out of the verdict" $?
awk '/^## Aggregating/ { grab = 1; next } grab && /^## / { exit } grab { print }' "$FINDING_FORMAT" | tr -s '[:space:]' ' ' \
	| grep -qF 'tagged `[pre-existing]` keeps its severity and its place, and carries the tag after its reviewer tags. It sets no verdict'
record "finding-format.md's Aggregating gives a pre-existing finding its tag, its place and no verdict" $?
REVIEW_ARGS="$SKILLS/review/references/arguments.md"
grep -qF '`--worktree <dir>`' "$REVIEW_ARGS" && grep -qF '`--range <base>..<head>`' "$REVIEW_ARGS" \
	&& grep -qF '`--report [<dir>]`' "$REVIEW_ARGS" && grep -qF 'Every Critical stays in full' "$REVIEW_ARGS" \
	&& grep -qF 'outside the Critical entries' "$REVIEW_ARGS" \
	&& grep -qF 'inside the root' "$REVIEW_ARGS" && grep -qF "Step 4's rules" "$REVIEW_ARGS" \
	&& grep -qF "Step 2.5's included" "$REVIEW_ARGS" \
	&& grep -qF 'If ARGUMENTS carry `--report`, deliver by `references/arguments.md`' "$SKILLS/review/SKILL.md"
record "review's arguments carry --worktree, --range and --report, and --report keeps the verdict rules, every Critical in full, and leaves the work tree" $?
# The config and rule files come from the worktree, whose branch may change them.
review_wt=$(awk '/^## `--worktree`$/ { grab = 1; next } grab && /^## / { exit } grab { print }' "$REVIEW_ARGS" | tr -s '[:space:]' ' ')
printf '%s' "$review_wt" | grep -qF -- '`--project-root <dir>`' \
	&& awk '/^## Step 0:/ { on = 1; next } on && /^## / { exit } on' "$SKILLS/review/SKILL.md" \
		| awk '/references\/arguments\.md/ && !a { a = NR } /resolve-config\.sh/ && !r { r = NR } END { exit !(a && r && a < r) }'
record "review --worktree runs the lookups from <dir>, and Step 0 reads arguments.md before the lookup it reroots" $?
# The flags are found only where a caller looks: an agent reads the description, an owner the `/` menu's hint.
review_front=$(awk 'NR == 1 && /^---$/ { grab = 1; next } grab && /^---$/ { exit } grab { print }' "$SKILLS/review/SKILL.md")
printf '%s' "$review_front" | grep -qF -- '--report' \
	&& printf '%s' "$review_front" | grep -qF 'a commit range, or another worktree' \
	&& printf '%s' "$review_front" | grep -qE "^argument-hint: '.*--range <base>\.\.<head>.*--worktree <dir>.*--report \[<dir>\]"
record "review's description names --report and its scopes, and its argument-hint lists all three flags" $?
for field in id severity kind file line summary fix reviewer; do
	grep -qE "^\| (\`[a-z]+\`, )?\`$field\`" "$REVIEW_ARGS"
	record "review's findings.json names its $field field" $?
done

# A project with its own comments convention keeps it (init never appends over one), and where that
# convention is stricter than the rule, the reviewer applies the stricter one. The file has to say so.
[ -f "$COMMENT_STYLE" ] && grep -qF 'CLAUDE.md' "$COMMENT_STYLE"
record "comment-style.md defers to a project's own comments convention where stricter" $? \
	"must name CLAUDE.md as the authority where a project's section is stricter"

# The exemption is a config lookup, not a path list: a project names its ledgers in `docs.tasks` and
# `docs.debugLogs`, and this file is injected into projects whose directories are named anything at
# all. A literal ledger path here is invariant #1 one level down — a second config surface, written
# in prose, that no `/pdex:init` answer can move.
[ -f "$COMMENT_STYLE" ] \
	&& grep -qF 'docs.tasks' "$COMMENT_STYLE" && grep -qF 'docs.debugLogs' "$COMMENT_STYLE" \
	&& ! grep -qE '(^|[^.a-zA-Z])docs/[a-z]' "$COMMENT_STYLE"
record "comment-style.md derives its review exemptions from config, not literal paths" $? \
	"must name docs.tasks and docs.debugLogs, and no literal docs/<dir> path"

# A comment-style finding is a must-fix. An orchestrating agent triages a prose finding as a nit and
# drops it unless the finding arrives with weight it can't wave off, and the downgrade can happen at
# two independent points: the reviewer's severity and review's aggregation. Both carry the wording,
# so a "Suggestion" downgrade anywhere in the chain fails here.
grep -qF 'must-fix' "$COMMENT_STYLE" && grep -qF 'Request Changes' "$COMMENT_STYLE" \
	&& ! grep -qiE 'never Critical|verdict `Comment`' "$COMMENT_STYLE"
record "comment-style.md makes every finding a must-fix Warning that forces Request Changes" $? \
	"the Severity paragraph must say must-fix and Request Changes, with no Comment ceiling"
review_step4=$(awk '/^## Step 4:/ { grab = 1; next } grab && /^## / { exit } grab { print }' \
	"$SKILLS/review/SKILL.md")
printf '%s' "$review_step4" | grep -qF 'comment-style finding is a must-fix'
record "review Step 4 keeps comment-style findings must-fix when aggregating" $?

# The CLAUDE.md template is the third reader: it appends the `## Comments` section by pointer. A
# literal copy there is the drift this whole block exists to prevent, and it is the one that would
# ship into every consuming project.
grep -qF 'review/references/comment-style.md' "$CLAUDE_MD_REF" \
	&& grep -qF 'append the section the `comments:` line names in' "$CLAUDE_MD_REF"
record "claude-md-sections.md appends the section the comments: line names by pointer" $?

# The shorthand has no Step 0, so it runs the lookup itself; without it the line it names is absent.
# A command's body carries no path to its own file, so a `../` path from it reaches nothing.
FIX_COMMENTS="$PLUGIN/commands/fix-comments.md"
fc_lookup='sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root .'
fc_rule='${CLAUDE_PLUGIN_ROOT}/skills/review/references/comment-style.md'
grep -qF "\`$fc_lookup\`, \`--help\` first" "$FIX_COMMENTS" \
	&& grep -qF 'read its `comments:` line' "$FIX_COMMENTS" \
	&& grep -qF '`invalid` or no line means `default`' "$FIX_COMMENTS" \
	&& grep -qF "the section the \`comments:\` line names in \`$fc_rule\` first" "$FIX_COMMENTS"
record "fix-comments runs the lookup and reads the section its comments: line names" $? \
	"the command runs \`$fc_lookup\`, --help first, reads its comments: line, takes default for invalid or none, and reads the section that line names in \`$fc_rule\` first"

! grep -qF '../' "$FIX_COMMENTS" && ! grep -qF 'relative to this file' "$FIX_COMMENTS"
record "fix-comments names no ../ path: a command's body carries no path to its own file" $? \
	"$(grep -nF -e '../' -e 'relative to this file' "$FIX_COMMENTS")"

grep -qF "$fc_lookup" "$FIX_COMMENTS" && [ -f "$SKILLS/init/scripts/resolve-config.sh" ] \
	&& grep -qF "\`$fc_rule\`" "$FIX_COMMENTS" && [ -f "$SKILLS/review/references/comment-style.md" ]
record "fix-comments names the lookup script and the rule file through \${CLAUDE_PLUGIN_ROOT}, and both exist" $?

template_copy=$(grep -niE "$comment_style_copy" "$CLAUDE_MD_REF")
[ -z "$template_copy" ]
record "…and carries no copy of the rule's own text" $? "$template_copy"

# Every skill that writes code or project documentation names the rule at the step that writes. The
# exempt list is closed and each entry has a reason: commit's message is where the narration the rule
# bans belongs;
# init and update reach the rule through the CLAUDE.md template they render, checked above;
# personal-setup's script copies bytes, and the skill writes no prose into a project. A new skill
# either cites the section the lookup's `comments:` line names or joins this list.
comment_style_exempt="commit init update personal-setup"
comment_style_citers=0
for skill_dir in "$SKILLS"/*/; do
	skill=$(basename "$skill_dir")
	[ "$skill" = review ] && continue   # the owner: check_references_dir pins its pointer
	cites=1
	cs_file=$(procedure_file "$skill")
	grep -qF '../review/references/comment-style.md' "$cs_file" \
		&& grep -qF 'the section the `comments:` line names' "$cs_file" && cites=0
	case " $comment_style_exempt " in
		*" $skill "*)
			[ "$cites" -ne 0 ]
			record "$skill is exempt from citing comment-style.md, and doesn't — the list is current" $? \
				"$skill cites it: drop it from comment_style_exempt"
			;;
		*)
			[ "$cites" -eq 0 ] && comment_style_citers=$((comment_style_citers + 1))
			record "$skill names the comment-style.md section its comments: line names at the step that writes" "$cites" \
				"must name ../review/references/comment-style.md and the section the \`comments:\` line names, or be exempted with a reason"
			;;
	esac
done
[ "$comment_style_citers" -ge 6 ]
record "…and the writing skills that cite it are a populated set" $? "citers=$comment_style_citers"

# --- Invariant #5: the `## Reviewer` heading contract in every stack pack ---

for pack in "$STACKS"/*.md; do
	name=$(basename "$pack" .md)

	heading_line=$(grep -n '^## Reviewer$' "$pack" | head -1 | cut -d: -f1)
	[ -n "$heading_line" ]
	record "$name pack has an exact '## Reviewer' heading (invariant #5)" $?

	if [ -n "$heading_line" ]; then
		guard=$(sed -n "$((heading_line - 1))p" "$pack")
		case "$guard" in
			*pdex:review*) status=0 ;;
			*) status=1 ;;
		esac
		record "$name pack keeps the guard comment directly above '## Reviewer'" $status "$guard"

		# Every reviewer agent the pack routes to must actually exist.
		agents=$(sed -n "$heading_line,\$p" "$pack" | grep -oE 'reviewer-[a-z0-9-]+' | sort -u)
		missing=""
		for agent in $agents; do
			[ -f "$PLUGIN/agents/$agent.md" ] || missing="$missing $agent"
		done
		[ -n "$agents" ] && [ -z "$missing" ]
		record "$name pack routes to reviewer agents that exist" $? "missing:${missing:-none} found:${agents:-none}"

		# A pack names its agents BARE — that's the `agents/<name>.md` filename, and the check
		# above resolves it that way. `review` Step 3 is the single place that prefixes one to the
		# `pdex:<name>` a launch needs. A prefix written here instead renders into every
		# consuming project, where only /pdex:update could ever take it back out.
		! grep -q 'pdex:reviewer-' "$pack"
		record "$name pack names its reviewer agents bare, unprefixed" $?

		# Agents without the plugin read the rendered rule file too (invariant #5). A whitespace run
		# compares as one space, so a wrap may fall anywhere.
		reviewer_para=$(sed -n "$((heading_line + 1)),\$p" "$pack" | awk '
			/^[[:space:]]*$/ { if (para != "") exit; next }
			{ para = para " " $0 }
			END { gsub(/[[:space:]]+/, " ", para); sub(/^ /, "", para); sub(/ $/, "", para); print para }')
		case "$reviewer_para" in
			"Only with the pdex plugin: "*"Without the plugin, skip this section.") status=0 ;;
			*) status=1 ;;
		esac
		record "$name pack's reviewer paragraph opens with the plugin and ends with the skip sentence (invariant #5)" \
			$status "paragraph: $reviewer_para"
	fi
done

# --- One namespacing site: the plugin prefix is applied at launch, nowhere else ---
# These agents live in this plugin's agents/, so they register as `pdex:reviewer-*` and a
# bare `subagent_type` errors with "unknown agent" — which is exactly what shipped, because every
# name a routing decision produces is bare. The fix is one resolution point, so both halves are
# asserted: `review` names the prefixed form, and no other skill names a reviewer at all (a second
# launch site would be a second place to forget the prefix).

grep -q 'pdex:reviewer-' "$SKILLS/review/SKILL.md"
record "review names the plugin-namespaced form its reviewers launch under" $?

named_elsewhere=""
for skill_md in "$SKILLS"/*/SKILL.md; do
	case "$skill_md" in
		*/review/SKILL.md) continue ;;
	esac
	if grep -qE 'reviewer-[a-z0-9]' "$skill_md"; then
		other=$(basename "$(dirname "$skill_md")")
		named_elsewhere="$named_elsewhere $other"
	fi
done
[ -z "$named_elsewhere" ]
record "no skill but review names a reviewer agent by name" $? "also names one:${named_elsewhere:-none}"

# A reviewer paragraph may name an agent the plugin does not ship; `review` finds it in the project.
grep -qF '.claude/agents/' "$SKILLS/review/SKILL.md"
record "review names the project folder its own reviewer agents live in" $?

# --- The placeholder contract: authoring comment ↔ rendered body ↔ init's mapping table ---

for pack in "$STACKS"/*.md; do
	name=$(basename "$pack" .md)
	stripped="/tmp/pack-stripped.$$"
	strip_authoring_comment "$pack" > "$stripped"

	declared=$(tokens_in "$pack")     # comment + body
	rendered=$(tokens_in "$stripped") # body only — what substitution actually reaches

	# A token declared but never used in the body is an answer init collects and discards:
	# the comment is stripped at render time, so the value lands nowhere. (Shipped once,
	# as e2e's {{E2E_TEST_CMD}}.)
	unused=""
	for token in $declared; do
		printf '%s\n' "$rendered" | grep -qxF "$token" || unused="$unused $token"
	done
	[ -z "$unused" ]
	record "$name pack uses every token it declares (none stripped with the comment)" $? \
		"declared but unrendered:$unused"

	# Both directions against the documented mapping table in the config-schema reference. Anchor to
	# a table row for *this* stack — a bare grep over the whole file passes on any token merely
	# mentioned in the surrounding prose, which is not what "has a mapping-table row" means.
	rows=$(grep -E "^\| *\`$name\` *\|" "$SCHEMA_REF")
	unmapped=""
	for token in $rendered; do
		printf '%s\n' "$rows" | grep -qF "$token" || unmapped="$unmapped $token"
	done
	[ -z "$unmapped" ]
	record "$name pack's tokens all have a mapping-table row for $name" $? "unmapped:$unmapped"

	claimed=$(grep -E "^\| *\`$name\` *\|" "$SCHEMA_REF" | grep -oE '\{\{[A-Z0-9_]+\}\}' | sort -u)
	absent=""
	for token in $claimed; do
		printf '%s\n' "$declared" | grep -qxF "$token" || absent="$absent $token"
	done
	[ -z "$absent" ]
	record "the mapping table claims no token $name lacks" $? "claimed but absent:$absent"

	rm -f "$stripped"
done

# --- The Config schema example must be valid JSON and internally coherent ---

schema_json="/tmp/init-schema.$$"
awk '/^```json$/ { n++; if (n == 1) { grab = 1; next } }
     grab && /^```$/ { exit }
     grab { print }' "$SCHEMA_REF" > "$schema_json"

jq empty "$schema_json" 2>/dev/null
record "the Config schema example is valid JSON" $?

if jq empty "$schema_json" 2>/dev/null; then
	# stackConfig holds the answers for active stacks, so its keys must be real packs
	# that the example also lists as active.
	bad=""
	for key in $(jq -r '.stackConfig | keys[]' "$schema_json"); do
		[ -f "$STACKS/$key.md" ] || bad="$bad $key(no-pack)"
		jq -e --arg k "$key" '.stacks | index($k)' "$schema_json" >/dev/null \
			|| bad="$bad $key(not-in-stacks)"
		# The INNER keys must match the mapping table too — a renamed example key otherwise
		# drifts silently AND blanks the alias/trailing-slash guards for that whole pack.
		for inner in $(jq -r --arg k "$key" '.stackConfig[$k] | keys[]' "$schema_json"); do
			grep -qE "^\| *\`$key\` *\| *\`$inner\` *\|" "$SCHEMA_REF" \
				|| bad="$bad $key.$inner(no-mapping-row)"
		done
	done
	[ -z "$bad" ]
	record "schema example's stackConfig keys are real packs listed in stacks" $? "$bad"

	# The reverse direction of the check above: an entry in `stacks` with no pack file. Iterating
	# stackConfig alone misses it, since a stack needs no placeholder answers to be listed.
	bad=""
	for name in $(jq -r '.stacks[]' "$schema_json"); do
		[ -f "$STACKS/$name.md" ] || bad="$bad $name(no-pack)"
	done
	[ -z "$bad" ]
	record "schema example's stacks entries all have a pack file" $? "$bad"

	# --- A `paths:` token answered with a build-time alias binds zero files ---
	# `zeroLibDir: "$lib/zero"` renders `paths: ['$lib/zero/*.ts']` — an import specifier sitting in a
	# real-path glob, so the rule loads and matches nothing, with no leftover {{TOKEN}} to show for it.
	# Shipped in this example for `zero` and `sveltekit-api`, where it read as correct for a release.
	# Scoped to tokens inside a pack's `paths:` frontmatter: prose tokens may carry an alias, because
	# the prose is quoting an import. Each frontmatter token is mapped back to its config key through
	# the same mapping table the checks above enforce, so a renamed key can't slip past this.
	aliased=""
	trailing_slash=""
	unresolved=""
	for pack in "$STACKS"/*.md; do
		name=$(basename "$pack" .md)
		fm_tokens=$(awk '/^---$/ { n++; next } n == 1' "$pack" \
			| grep -oE '\{\{[A-Z0-9_]+\}\}' | sort -u)
		for token in $fm_tokens; do
			# sed -n…p yields empty on no-match; the -E-without-n form returned the whole
			# unmatched row, which read as a key and silently skipped nothing — an
			# un-backticked table cell then blanked both guards below for the pack.
			key=$(grep -E "^\| *\`$name\` *\|" "$SCHEMA_REF" | grep -F "$token" \
				| sed -nE 's/^\| *`[^`]*` *\| *`([^`]*)`.*/\1/p' | head -1)
			[ -n "$key" ] || { unresolved="$unresolved $name:$token"; continue; }
			for val in $(jq -r --arg s "$name" --arg k "$key" \
				'.stackConfig[$s][$k] // empty | if type == "array" then .[] else . end' \
				"$schema_json" 2>/dev/null); do
				case "$val" in
					'$'*) aliased="$aliased $name.$key=$val" ;;
				esac
				case "$val" in
					*/) trailing_slash="$trailing_slash $name.$key=$val" ;;
				esac
			done
		done
	done
	[ -z "$aliased" ]
	record "schema example's paths:-feeding values are real paths, not build-time aliases" $? \
		"$aliased"

	# --- A `paths:` token answered with a trailing slash binds zero files, same failure mode ---
	# `dbPackageDir: "packages/database/"` renders `paths: ['packages/database//**']` — a doubled
	# separator that matches nothing. Same token→value extraction as the alias check above, so it's
	# scoped the same way: a prose-only value like paraglide's `messagesDir: "messages/"` is never a
	# frontmatter token (paraglide.md's `paths:` doesn't reference {{MESSAGES_DIR}}), so it can't
	# reach this loop at all.
	[ -z "$trailing_slash" ]
	record "schema example's paths:-feeding values have no trailing slash" $? \
		"$trailing_slash"

	[ -z "$unresolved" ]
	record "every paths:-frontmatter token resolves to a backticked mapping-table key" $? \
		"$unresolved"

	# --- Anti-drift: the schema lives in init, so no other skill may restate a field of it ---
	# Naming a field in prose (`classifier`) is how update is supposed to reference it; writing it
	# as a JSON key ("classifier": …) is a second copy of the schema, which is what drifts. The key
	# set comes from the example itself, so it includes stackConfig's keys — the stack names — on
	# purpose: a copied stackConfig block is the same defect.
	schema_keys=$(jq -r '[paths | .[-1] | select(type == "string")] | unique | .[]' "$schema_json")
	copies=""
	for skill_dir in "$SKILLS"/*/; do
		[ "$(basename "$skill_dir")" = "init" ] && continue
		for key in $schema_keys; do
			grep -qF "\"$key\":" "$skill_dir/SKILL.md" \
				&& copies="$copies $(basename "$skill_dir"):$key"
		done
	done
	[ -z "$copies" ]
	record "no skill outside init restates a schema field as a JSON key" $? "$copies"

	# The example must not carry `extensions`: init and update never write that key; help writes it on the owner's request.
	jq -e 'has("extensions") | not' "$schema_json" >/dev/null
	record "schema example omits the hand-written extensions key" $?

	# Same for `packDeclines`, which update owns: it records hunks the user turned down during a
	# pack re-render, so init has nothing to write and must never ask. Both keys are documented in
	# init's schema section outside this block on purpose — update reads its ask-list from the block.
	jq -e 'has("packDeclines") | not' "$schema_json" >/dev/null
	record "schema example omits the update-owned packDeclines key" $?

	# `hooks` is hand-written by the owner, so the example must not carry it either.
	jq -e 'has("hooks") | not' "$schema_json" >/dev/null
	record "schema example omits the owner-written hooks key" $?

	# init Step 6 writes configVersion as the installed plugin version, so the example must
	# show the current one — otherwise it reads as stale the moment version is bumped.
	example_version=$(jq -r '.configVersion' "$schema_json")
	[ "$example_version" = "$plugin_version" ]
	record "schema example's configVersion matches plugin.json" $? \
		"example=$example_version plugin.json=$plugin_version"
fi
rm -f "$schema_json"

# --- The `## Workflow` template's skill list is derived, not enumerated ---
# The template is workflow-block.md; workflow-block.sh renders it, and its --help states each
# substituted value. The template's main part is its lines before the subsection marker line.
WB_REF="$REFS/workflow-block.md"
wb_help=$(sh "$SKILLS/init/scripts/workflow-block.sh" --help 2>/dev/null)
wb_marker=$(printf '%s\n' "$wb_help" | sed -n 's/^[[:space:]]*\(<!-- subsection:.*-->\)[[:space:]]*$/\1/p' | head -1)
workflow_template="$WORK/init-workflow-template"
awk -v m="$wb_marker" '$0 == m { exit } { print }' "$WB_REF" > "$workflow_template"

[ -s "$workflow_template" ] && [ "$(head -1 "$workflow_template")" = "## Workflow" ]
record "the ## Workflow template is findable in workflow-block.md, first line ## Workflow" $?

# The sentence itself, not the whole block: the block mentions `/pdex:update` and
# `/pdex:init` in prose either way, so a block-wide grep would pass on a gutted sentence.
skills_sentence=$(grep -F 'the skills are:' "$workflow_template")
printf '%s' "$skills_sentence" | grep -qF '{skills}'
record "the ## Workflow template's skill list is the {skills} token" $? \
	"sentence: $skills_sentence"

# {list} has one rendering, an empty `stacks` included: without the form, cold runs wrote
# `Active stacks: .` and `Active stacks: none` from one template.
printf '%s\n' "$wb_help" | grep -qF '{list}     the config'"'"'s stacks, in order, joined with ", "; none when empty or absent'
record "workflow-block.sh --help fixes {list}'s form, an empty stacks included" $?

# `init` is outside that token's list — a project reading its own CLAUDE.md is already
# initialized — so the block still has to name it, as the full-re-interview escape hatch.
grep -qF '/pdex:init' "$workflow_template"
record "the ## Workflow template still mentions init as the escape hatch" $?

# `personal-setup` writes the owner's profile, not a project; listed in a project's CLAUDE.md it
# would be re-rendered into every consumer on the next update as a skill the project cannot use.
printf '%s\n' "$wb_help" | grep -qF 'except init and personal-setup'
record "the {skills} derivation excludes personal-setup alongside init" $?

# The token is nothing without the rule that expands it.
printf '%s\n' "$wb_help" | grep -qF 'each folder under <plugin root>/skills/' \
	&& printf '%s\n' "$wb_help" | grep -qF 'each file' \
	&& printf '%s\n' "$wb_help" | grep -qF 'under <plugin root>/commands/'
record "…and workflow-block.sh --help states how {skills} is derived" $? \
	"the --help must say it lists the skills/ and commands/ directories"

# A tracked CLAUDE.md is read by agents without the plugin too: the section's first paragraph tells
# them to skip it, the next-task subsection included, before any command name reaches them.
workflow_opening=$(awk 'NR == 1 { next }
	!started && /^$/ { next }
	/^$/ { exit }
	{ started = 1; printf "%s%s", sep, $0; sep = " " }' "$workflow_template")
[ "$workflow_opening" = "This project uses the pdex plugin. If it is not installed in your session, skip this section." ]
record "the ## Workflow template opens with the plugin's name and the skip sentence" $? \
	"first paragraph: $workflow_opening"

# A fence in claude-md-sections.md is rendered text with no such opening.
unguarded_commands=$(awk '/^```/ { fence = !fence; next }
	fence && /\/pdex:/ { print NR }' "$CLAUDE_MD_REF")
[ -z "$unguarded_commands" ]
record "no claude-md-sections.md fence names a /pdex: command" $? \
	"lines: $unguarded_commands"
rm -f "$workflow_template"

# --- Cross-skill references must resolve (paths are relative to the referring skill) ---

for skill_dir in "$SKILLS"/*/; do
	skill=$(basename "$skill_dir")
	refs=$(grep -ohE '\.\.(/[A-Za-z0-9._-]+)+' "$skill_dir/SKILL.md" 2>/dev/null \
		| tr -d '`' | sort -u)
	# No `../` references → nothing to assert. Recording a pass here would be vacuous (12 of 14
	# skills have none), so skip instead — a skill only appears below when it actually cites one.
	[ -z "$refs" ] && continue
	broken=""
	for ref in $refs; do
		case "$ref" in
			*/) ref=${ref%/} ;;
		esac
		[ -e "$skill_dir$ref" ] || broken="$broken $ref"
	done
	[ -z "$broken" ]
	record "$skill's ../-relative plugin references resolve" $? "broken:$broken"
done

# The `references/` files carry `../`-relative paths too, and both directions of the pointer contract
# (SKILL.md → file, file → a step that loads it) are asserted together in the references/ hygiene
# section further down, for every skill that has a references/ directory rather than for init alone.

# --- Both CLAUDE.md writers read it with the Read tool ---
# block-bulk-read.sh refuses a Bash read of any CLAUDE.md, and an Edit needs a Read of the file first,
# so a step that says only "fetch" or "read" costs every run a refused command before the agent
# finds the tool.
# Each writer names the tool at the step that first reads the file: update Step 2, init Step 8.
for pair in "update:2" "init:8"; do
	renderer=${pair%%:*}; step=${pair#*:}
	awk -v h="^## Step $step:" '$0 ~ h { on = 1; next } on && /^## / { exit } on' "$SKILLS/$renderer/SKILL.md" \
		| tr '\n' ' ' | tr -s ' ' | grep -qiF 'CLAUDE.md` with the `Read` tool'
	record "$renderer Step $step reads the root CLAUDE.md with the Read tool" $?
done

# --- Both summaries announce the comments-style append ---
# init and update append the ## Comments section to a project's text file when the owner accepts
# the offer; a summary line without a slot for it adds about 30 lines to that file unannounced.
for renderer in init update; do
	grep -E '^CLAUDE\.md: ' "$SKILLS/$renderer/SKILL.md" | grep -qF '## Comments appended'
	record "$renderer's summary CLAUDE.md line names the ## Comments append" $?
done

# --- Every skill init's close offers, update's close offers too ---
# A project initialized before a skill existed never sees init's close again; update is the only
# skill it runs on an upgrade. verify-kit shipped in 0.29.0 with an offer in init's close only, and a
# project updated from 0.27 learned of it only when its owner asked. So every `/pdex:<skill>`
# that init's close names must appear by name in update's Step 10. A skill init offers that update
# must not offer gets an exemption here with its reason, never a silent pass.
init_close=$(awk '/^Then close by pointing at/ { on = 1 } on && /^## / { exit } on' "$SKILLS/init/SKILL.md")
update_close=$(awk '/^## Step 10:/ { on = 1; next } on && /^## / { exit } on' "$SKILLS/update/SKILL.md")
[ -n "$init_close" ] && [ -n "$update_close" ]
record "init's closing offers and update's Step 10 are findable" $?
for offered in $(printf '%s\n' "$init_close" | grep -oE '/pdex:[a-z-]+' | sort -u); do
	printf '%s\n' "$update_close" | grep -qF "$offered"
	record "update's Step 10 offers $offered, as init's close does" $?
done

grep -q '^## Config schema$' "$SCHEMA_REF"
record "config-schema.md has the '## Config schema' heading update reads its field list from" $?

# --- update reads the extracted references, never init/SKILL.md ---
# The schema, the CLAUDE.md templates and the enablement procedure now live in references/. A
# citation of `../init/SKILL.md` would resolve (the file still exists) while pointing at prose that
# no longer contains what update needs — the anti-drift rule failing silently. Step-number citations
# in prose (`init` Step 4) are the supported form and are checked separately below.
badref=$(grep -n 'init/SKILL\.md' "$SKILLS/update/SKILL.md")
[ -z "$badref" ]
record "update references init's references/ files, not init/SKILL.md" $? "$badref"

# No skill's SKILL.md and no references/ file reads another skill's SKILL.md; skills share text only
# through references/ files. A path to another skill's references/ file and `/pdex:<skill>` stay allowed.
cross_skill_md=$(grep -nE '\.\./(\.\./)?[A-Za-z0-9_-]+/SKILL\.md|\$\{CLAUDE_PLUGIN_ROOT\}/skills/[A-Za-z0-9_-]+/SKILL\.md' \
	"$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md 2>/dev/null)
[ -z "$cross_skill_md" ]
record "no skill file reads another skill's SKILL.md" $? "$cross_skill_md"

# --- A config key the plugin writes rather than asks needs a carve-out, or update asks for it ---
# update Step 2 raises every schema field a config lacks. A key nothing interviews for (written by
# the plugin, or owned by a later step of the same run) therefore has to be excluded by name, or the
# user is asked to supply a value they don't have — or asked twice for one another step owns. Each
# such key must also be documented in config-schema.md, since that file is the single schema copy.

carveouts=$(awk '/\*\*Missing schema fields\.\*\*/ { grab = 1 }
                 grab && /\*\*Pack drift\.\*\*/ { exit }
                 grab { print }' "$SKILLS/update/SKILL.md")
uncarved=""
for key in configVersion stacks stackConfig extensions packDeclines checkMutationAck hooks \
	comments.style comments.publicEntries; do
	printf '%s' "$carveouts" | grep -qF "\`$key\`" || uncarved="$uncarved $key(not-carved-out)"
	grep -qF "\`$key\`" "$SCHEMA_REF" || uncarved="$uncarved $key(undocumented-in-schema)"
done
[ -z "$uncarved" ]
record "config keys the plugin writes rather than asks are carved out of update's ask-list" $? \
	"$uncarved"

# --- Filename config fields are names, not paths: every interpolation carries its directory ---
# `docs.tasksIndexFile` and friends hold a bare filename (invariant #2 keeps them separate from the
# directory precisely so both can change independently), so a skill writing `{docs.tasksIndexFile}`
# on its own points at the repo root. Shipped once, in iterate's ADR-template lookup, where the
# consequence was silent: the template isn't found and the skill falls back to a plain shape.
# Prose that merely names a field (`docs.tasksIndexFile` in backticks, no braces) is not a path and
# is not matched.

# Matched per *occurrence*, not per line: the optional leading group means a correct interpolation
# elsewhere on the same line can't vouch for a bare one beside it (a line-granular version of this
# check passed on exactly that case).

badpath=$(grep -rnoE '(\{docs\.(tasks|decisions|features)\})?\{docs\.(tasksIndexFile|tasksSequenceFile|decisionsIndexFile|decisionsAdrTemplateFile|featuresIndexFile)\}' \
	"$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md 2>/dev/null | grep -vE ':\{docs\.(tasks|decisions|features)\}\{docs\.')
[ -z "$badpath" ]
record "filename config fields are always interpolated under their directory" $? "$badpath"

# --- Invariant #6's prose analogue: no SKILL.md prints a command with a config value spliced in ---
# Invariant #6 forbids splicing an externally-influenced value into a string handed to `sh -c`. A
# skill that shows the model a literal `ls -t {docs.debugLogs} 2>/dev/null | head -3` asks for
# exactly that at runtime, against a value the project's config controls — project-status shipped
# that line. The fix is always to name the outcome instead of printing the command template.
#
# Deliberately narrow: the flagged shape is a backticked inline span that BOTH carries a config
# placeholder AND reads as a command — it opens with a command word, or contains a pipe. A path
# template (`{docs.tasks}{docs.tasksIndexFile}`, `{docs.tasks}{section-slug}.md`) is neither, and
# every one of the ~27 placeholder-bearing spans in the tree today is one of those. A broad "any
# placeholder near any backtick" match would flag all of them, which is why this isn't that.
# Spans are the even fields of a backtick split, i.e. the text between backtick pairs.

spliced=$(awk -F'`' '{ for (i = 2; i <= NF; i += 2) { span = $i; if (span !~ /\{(docs|commands|stackConfig|extensions)\.[A-Za-z]/) continue; if (span ~ /^(ls|cat|head|tail|find|grep|sed|awk|wc|sort|git|rm|mv|cp|echo|jq)([ \t]|$)/ || index(span, "|") > 0) print FILENAME ":" FNR ": " span } }' \
	"$SKILLS"/*/SKILL.md "$ROOT"/.claude/skills/*/SKILL.md 2>/dev/null)
[ -z "$spliced" ]
record "no SKILL.md embeds a config placeholder in a backticked shell command (invariant #6)" $? \
	"$spliced"

# --- Invariant #7: a bang immediately before a backtick is executed at skill-load time ---
# Claude Code preprocesses a SKILL.md and runs its bang-backtick substitutions before the body ever
# reaches the model, as a raw text scan that does NOT respect markdown inline-code spans — not even
# double-backtick ones. So the escaped form used to WARN against the pattern is itself executed: the
# shell reports `command not found` and the skill aborts before its first step. Three skills shipped
# unloadable that way, in the sentences telling the reader not to do it, which is why this is an
# assertion and not three fixes.
#
# Two consequences shape the check. It's a whole-repo *.md sweep rather than a skills-only one: the
# blast radius is any file the loader might preprocess, and a warning sentence copied into a doc is
# how the pattern travels. And the flagged unit is the two-character sequence with no exceptions,
# because every escape a markdown author would reach for — inline code, a double-backtick span — is
# invisible to a raw text scan, and backticking the bare character still ends in a backtick.
#
# The sequence is assembled from character codes so this program cannot match itself, the same trick
# the `shift` check below uses; written literally it would be a permanent false positive here (a .sh
# file the loader never reads) and would tempt someone to add an exclusion that also blanks the .md
# coverage.
bang_tick=$(printf '\41\140')
md_scanned=$(find "$ROOT" -name '*.md' -not -path '*/.git/*' -not -path '*/node_modules/*' | sort)
# -H, not bare -nF: `-exec … {} +` batches, and a final batch holding exactly one file prints
# without a filename prefix — the detail below is the only thing that says WHICH file to fix.
bang_tick_hits=""
[ -n "$md_scanned" ] && bang_tick_hits=$(printf '%s\n' "$md_scanned" | tr '\n' '\0' \
	| xargs -0 grep -HnF -- "$bang_tick" 2>/dev/null)
[ -z "$bang_tick_hits" ]
record "no markdown file writes a bang immediately before a backtick (invariant #7)" $? \
	"$bang_tick_hits"

# Non-vacuity: an empty scan set passes the check above while examining nothing. The realistic way
# that happens is someone narrowing the sweep to `$SKILLS/*/SKILL.md`, which drops references/,
# stacks/, slots/, the dev skills and this repo's own docs — i.e. every route by which a warning
# sentence carrying the pattern travels back in. CONTRIBUTING.md is the pinned witness because it is
# where the rule is written down, and therefore the file most tempted to demonstrate it.
md_count=$(printf '%s' "$md_scanned" | grep -c '')
witness=no
# Not grep -q: it exits at the first match and printf then writes into a closed pipe.
printf '%s\n' "$md_scanned" | grep -xF "$ROOT/CONTRIBUTING.md" >/dev/null && witness=yes
[ "$witness" = yes ] && [ "$md_count" -gt 1 ]
record "…and that sweep is repo-wide, not scoped to the skills directory" $? \
	"scanned=$md_count files, CONTRIBUTING.md among them: $witness"

# --- Runtime prose carries instructions, never this repo's development history ---
# The budgets below cap how BIG a prompt gets; this caps what KIND of prose is in it. The growth
# they exist to stop arrives as narration — a sentence explaining that something used to work
# differently, that a check was added after a bug, or why a rule exists at all. Every word of it is
# paid on every invocation, competes with the instructions for the model's attention, and tells the
# model nothing it can act on. CONTRIBUTING is where that belongs.
#
# The banned phrases are ones with no legitimate use in a runtime prompt, which is why this is a
# blunt list rather than a judgment call: a skill never needs to name this repo's contributor doc,
# its test suite, its numbered invariants, a review round, or a defect it once shipped. What is NOT
# banned is prose about a PROJECT's state — "previously declined", "a config that predates 0.6", "a
# stack no longer in `stacks`" — which is the state-grid vocabulary every migrating skill needs.
#
# Script SOURCE is deliberately out of scope: skills invoke a script through `--help` and never read
# it, so its comments cost a run nothing and are the right home for exactly this kind of history.
# So are the repo-local dev skills: `/workspace-review`'s subject IS this repo, so naming its
# contributor doc, its suite and its review rounds is that skill's instruction. The shipped plugin
# gets no such exemption — it runs in projects that have none of those things.

narration_phrases='CONTRIBUTING|skills-invariants|invariant #|a real bug|real bugs|shipped (broken|unloadable)|review round|first draft|mutation-test|regression suite|run-all\.sh|used to carry|rather than carrying|in 0\.[0-9]|as of 0\.[0-9]|since 0\.[0-9]'

narration_hits=""
narration_scanned=0
for prose_file in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md "$SLOTS"/*.md "$STACKS"/*.md \
	"$PLUGIN"/agents/*.md; do
	[ -f "$prose_file" ] || continue
	narration_scanned=$((narration_scanned + 1))
	hit=$(grep -inE "$narration_phrases" "$prose_file" 2>/dev/null | head -1)
	[ -n "$hit" ] && narration_hits="$narration_hits $(basename "$prose_file"):$hit"
done
[ -z "$narration_hits" ]
record "no runtime prose narrates this repo's own history" $? \
	"move it to CONTRIBUTING — the skill says what to do, that file says why:$narration_hits"

# Non-vacuity: an empty scan set passes while examining nothing, and the realistic way that happens
# is someone narrowing the sweep to SKILL.md files and dropping references/, slots/, packs, agents.
[ "$narration_scanned" -ge 35 ]
record "…and that sweep covers every file a run loads" $? "scanned=$narration_scanned files"

# --- Prompt-size budgets: a SKILL.md is paid on every invocation ---
# `update` grew to ~4,100 words because each review round appended its own justification to the
# runtime file, enlarging the surface the next round read. These caps are that loop's stop: they sit
# a little above each skill's real size, so ordinary edits pass and a dumped rationale section
# doesn't. When one trips, move the prose to CONTRIBUTING (see "A SKILL.md is a runtime prompt") —
# raising the number is for a skill that genuinely gained instructions, and belongs in the same
# commit as those instructions. Measured on SKILL.md only — the on-demand references/ files are
# capped separately below, so moving prose there is a real reduction in what every run pays for.

skill_budget() {
	case "$1" in
		init)           echo 3750 ;;   # +90: the no-manifest branch of the commands.check inspection; Step 5 asks docs.features and its index; +30: Step 8 says what a dropped: line is; +90: Step 0 stops on a main: line, Step 9 removes the personal ignore block in project scope and Step 10 reports it; +7: Step 10 writes the plan store's Plan store: line from references/plan-store.md; +3: Step 5 asks the comment mode last, by references/comments-interview.md
		update)         echo 4050 ;;   # Step 2's restatement prose moved into tools/validate; Step 10's verify-kit offer paid for by moving Step 4's commands.check rationale out; +40: Step 8 says what a dropped: line is, Step 2 relays a failed ignore-block inspect; Step 2's ESLint rule copy check (install-rule.sh --check) paid for by leaving the plugin-enablement bullet's reasons to plugin-enablement.md item 1, Step 9 and CONTRIBUTING's grid
		commit)         echo 1500 ;;
		plan)           echo 2059 ;;   # task-spec field block moved to references/task-spec-fields.md; +610: the Finalize and Spec report lines; Phase 0 reads references/story-interview.md for a user-facing feature; Phase 2.5 validates the decision log via tools/validate (provenance, conflicts, gaps), the three record shapes it reads; +22: Step 0 runs the config lookup; +10: Step 0 reads every docs.tasks as the plans: line, a folder or none for null; +35: Output runs finalize-plan first and prints the report block as the last text, and the Finalize line has a form per outcome (stamped, not stamped, pending); +39: Step 0 reads references/tracker.md when the tracker: line is not none and names no missing task location in a tracker project, Output writes a ticket's plan file, the report block gains the Ticket: line and Ready to start its tracker branch; +36: Phase 2.5 reports a check that exits 7 unverified and never re-runs it; +19: Phase 2.5 does the same for a check that exits 6 and gives the owner its message as a defect to report
		help)           echo  662 ;;   # Step 0 runs the config lookup and reads the config it names, continues without a config and stops on one that does not parse; a table row names the field of a hook switch, or init with no config; Step 1 lists the skills and commands from their frontmatter, routes by one table whose extension row follows config-schema.md's extensions section, and the report; +2: the extension row writes by the section the comments: line names; +59: a row runs tools/eslint/install-rule.sh, adds its lines to the config: file or shows them, names a mode other than agentic and the rerun after a plugin update, and the ESLint row may write; +38: the ESLint row passes --dest for a copy at another path and adds no lines to a config that already loads the rule, the TRIGGER line names the rule's set-up and refresh, and the report's Help value for that row; +43: the ESLint row moves only the copy's folder, sets publicEntries in a config that loads the rule, adds the lines only to an ES-module config and shows them for a CommonJS one, and the report gains updated; +6: the ESLint row adds nothing when mode: is not agentic and shows the lines; +13: the ESLint row first relays a non-zero exit's stderr line and changes no lint config
		finalize-plan)  echo 2767 ;;   # +520: Step 0 continues without a config and reads its update pointers as init; Steps 2 and 7 gate on tools/validate (citations, specs); Step 1 stops on a fresh stamp and Output writes it via scripts/finalize-stamp.sh; Step 2.5 traces tasks against the sources of truth, Step 7 makes missing tooling a task, Output reports Questions and refuses to stamp an open one; Step 2.5 says where the sources live under a null docs.features; +20: Step 0 runs the config lookup; +50: Step 2's exit table: exit 7; +10: Step 0 reads every docs.tasks as the plans: line, a folder or none for null; +19: Step 2's exit table: exit 9 follows review/references/agent-judge.md at every validator run, and Output's Citations and Specs lines take unverified; +29: Step 1 reads ../plan/references/tracker.md when the tracker: line is not none and names no missing task location in a tracker project, and Output's Finalized line does the same; +39: Step 7 reports a specs run that exits 7 not done and never re-runs it; +80: Steps 2 and 7 gain an exit 6 row: never re-run, report the check not done, give the owner its message as a defect to report
		review)         echo 2122 ;;   # +410: Step 0 continues without a config and Step 2 infers stacks from init's dependency table and unrendered packs; Step 3.5 machine-checks findings and added comments via tools/validate; Step 3.5 tags a finding outside the diff pre-existing and Step 4 keeps such findings out of the verdict; +10: Step 0 runs the config lookup; +14: the Exempt folders line; +22: Step 2 takes a named agent the plugin lacks from the project's .claude/agents/, Step 3 launches it bare; +10: Step 0 reads every docs.tasks as the plans: line, a folder or none for null; +43: Step 2 looks each stack's rule file up with --path rule, Step 3's brief carries a Rule file: line per routing stack; +11: Step 3 says a reviewer gets no Rule file: line when Step 2 ran without a config; +30: Step 0 keeps the comments: line, Step 3 appends the Comments: line below the Exempt folders line, and Step 2.5 applies the pass with that value; +22: Step 3 appends Comments: default for an invalid line and, in agentic mode, the Public entries: line, and Step 2.5 passes both; +41: Step 3.5 reports a validator that exits 7 unverified and never re-runs it; +23: Step 3.5 does the same for a validator that exits 6 and puts its message in Notes as a defect to report
		lead)           echo 1870 ;;   # the grounding, decision-point, ADR, done and report procedures live in references/ground-decide-verify.md, read at Step 2; the comment-style section carried into each writing brief; Step 0 continues without a config, and Step 5 asks for the gate commands; Step 1 reads a mission-file path beside a led skill and takes unambiguous conversation work when handed only how to work, Step 3 files an answered escalation as an ADR, Step 4 sends checkers and reviewers to the judgment tier, Step 5 reads a subagent's changed tests and fixtures, and the TRIGGER phrases; Step 1 passes a path to the led skill unless it names a handoff brief, decisions follow the led skill's record, a gate-less item is done with the gap stated; +42: Step 5 gives each drive to a judgment-tier verifier briefed from references/runtime-evidence.md, and Step 6 carries Observed per item and BLOCKED tasks under Awaiting you; +24: Step 0 runs the config lookup; +25: Step 0 runs lead-mode.sh on and Step 6 runs it off, which the lead-gate hook reads; +10: Step 0 reads every docs.tasks as the plans: line, a folder or none for null; +2: the Rounds line of the report and how to count it; +19: the Ready to move line of the report; +14: Step 1's ledger row takes a mission that names a ticket key when the tracker: line is not none; +4: Step 0 names the tracker: line; +6: Step 0 keeps the comments: line, and a writing brief carries the section that line names
		handoff)        echo 1435 ;;   # +210: no-config exception, unattended-pickup protocol, per-shape write targets; +20: the completion protocol updates each durable home and, in a tracker project, adds the Writing to the tracker and Status rules of ../plan/references/tracker.md; +4: the completion protocol follows ../plan/references/tracker.md from its top, so an invalid tracker: line stops it; +2: Step 1 gives the counter's exit 6 the rule of its exit 4; +64: Step 1 acts on the counter's exits by a table that gives exit 3 the rule of exits 4 and 6 and exit 5 under an uncommitted docs.tasks its own row, and Step 2 asks once where task entries go when that row found the plan store missing; +18: a row for the counter's exits 1, 2 and any other 5; +47: Step 0 names a config jq cannot parse to the owner, reads every field as null and the comments: line as default, and runs Step 1's counter for the parse error
		debug)          echo  911 ;;   # +15: Step 3 greps every caller before editing a function and fixes the root cause in the shared code (evals case debug-shared-callers); +101: Step 1 observes the failure by lead/references/runtime-evidence.md before any hypothesis, Step 2 carries Reproduced, Step 3 shows it before Proceed and drives again after check and test, the log gains ## Reproduced and Output gains Observed; reworks a fix whose drive ends FAIL; `other` for a file no domain covers; the ADR line's values bound to Step 1b's state; +24: Step 0 runs the config lookup; +10: Step 0 reads every docs.tasks as the plans: line, a folder or none for null; +5: Step 1 reads a stack's paths: from the file --path rule names; +14: the log writes each evidence path's project key as the literal <project key>; +2: Step 3 reads the section the comments: line names
		comment-audit)  echo  587 ;;   # Step 0 stops without a config and on an invalid comments: line; Step 1 checks the text file's comments section through comments-section.sh and acts per line, asking before it overwrites an edited one, and reports Step 3's whole section to add by hand on a no and on refused: edited after --force; Step 2 lists every comment through list-comments.sh --all and cuts batches by file; Step 3 gives each batch to a judgment-tier agent with references/audit-brief.md pasted whole and the section the comments: line names; Step 4 asks the folder of the findings file (the project root without an answer), names it COMMENT-AUDIT-<date>.md, writes its template and runs count-findings.sh with its exit table; Step 5 relays the section line, the script's lines and the file's path, points an agentic project with an eslint.config.* file and no agentic-comments.mjs to help, and asks the owner what to do with the findings
		personal-setup) echo  420 ;;   # preflight via settings-surgery.sh inspect, imprint.sh's exit table, the report
		verify-kit)     echo 1168 ;;   # the detect, confirm, write and prove spine; the kit contract, drive profiles and detection sources live in references/; Step 1 finds the apps and records each fact's evidence, sending an app that already has a kit to Step 5, Step 2 asks login, features and slug clashes, Step 3 fills Launch and Drive and copies the Launch table, the Rules list and the Verdicts table into the kit, Step 4 blocks a Browser kit with no Playwright MCP and retries a mechanical failure once; Step 5 refreshes an existing kit: one Explore per feature file against source, one live pass over every feature, triage by references/refresh.md, Status only after the live pass; +42: Step 1 takes each app's kit folder from the lookup's --path kit, and Output names the settings file of the lookup's scope for the allow rule; +24: Step 0 stops on a main: line
		*)              echo    0 ;;   # a new skill needs a budget entry — 0 forces the choice
	esac
}

for skill_dir in "$SKILLS"/*/; do
	skill=$(basename "$skill_dir")
	words=$(wc -w < "$skill_dir/SKILL.md" | tr -d ' ')
	budget=$(skill_budget "$skill")
	[ "$budget" -gt 0 ] && [ "$words" -le "$budget" ]
	status=$?
	record "$skill's SKILL.md is within its prompt-size budget" "$status" \
		"words=$words budget=${budget} (0 = no budget entry for this skill)"
done

# --- references/ hygiene: capped, loaded by name, and resolving — for ANY skill that has one ---
# references/ holds shared DATA and shared PROCEDURES two skills both need — never a skill's own
# step spine. A run pays for one only at the step that reads it, which makes it the obvious place to
# park rationale the SKILL.md caps rejected. Three things have to hold, for every skill with a
# references/ directory:
#   - a cap, on the same forcing function as the skill budgets (a new file gets 0 until someone
#     chooses a number) — otherwise the prose just moves and keeps growing;
#   - both directions of the pointer contract: every `references/x.md` a SKILL.md names exists, and
#     every file in references/ is named by the SKILL.md that owns it. A file nothing loads is prose
#     no run ever reads, which is the failure mode progressive disclosure invites;
#   - the file's own `../`-relative paths resolve from its own directory — it sits one level deeper
#     than the SKILL.md the content was extracted from, so depth is exactly what a move gets wrong.
# Caps are keyed `<owner>/<file>` so two skills' references can't collide on a basename.

reference_cap() {
	case "$1" in
		init/config-schema.md)      echo 2997 ;;   # +59: a pack value skipped at a question, for a stack in stacks, is a packDeclines anchor stackConfig.<stack>.<key>, which init and update write and drop when they write a value, update asks again only at a new plugin version or when the owner names the stack, and re-opening hunks clears only the hunk anchors; +101: a table of the five states of a slot (no entry; entry and file; entry, file missing; file without this slot's header; file with an older header) and what is written in each; +41: an existing entry's file is added to, a diff is shown and asked before content is replaced, and no second path is registered for one slot unasked; init and update never write extensions, help does; +171: the extensions section says how an extension file and its config entry are written, with one worked example: the stop without a config, the main checkout from a linked worktree, the path lookup by scope, a path outside the ignore lines; the path-form constraint on paths:-feeding values; docs.features semantics; docs.tasks as uncommitted, the plan store under the home folder; +102: the hooks key, its switches and capExemptAgentTypes; +12: the list of every switch; +22: init writes the hooks block from hook-switches.sh list, update adds a missing switch; +87: classifier, its question and what each value sends; +44: hooks.leadCommands, the prefixes lead-gate refuses, and the lead-gate switch; +21: a leadCommands entry whose last word ends in / names a folder; +4: a none project hands its questions to an agent in a file; +33: packDeclines.workflow records a declined ## Comments offer, which init writes; +1: the hooks.worktree-personal-files switch; +138: docs.tracker, its three keys, where a reader takes the pattern, and one example; +173: comments in the example, its two keys, what each style names, the glob syntax, where a reader takes the mode, and one example; +33: what a validator sends to a classifier service, that it sends nothing without the classifier's key, and that an absent classifier takes PDEX_CLASSIFIER before decider
		init/plan-store.md)         echo  370 ;;   # the plan store: the inspect call update Step 2 reads, the apply call init Step 6 and update Step 9 run, and the allow-rules table init Step 6 reads; +70: the Plan store: line init Step 10 writes, one form per row of that table
		init/claude-md-sections.md) echo  263 ;;   # the ## Workflow section points at workflow-block.sh; the comments-style section is offered once and a decline recorded; +23: which mode holds when the offer runs, in init and in update
		init/workflow-block.md)     echo  468 ;;   # the ## Workflow template and its next-task subsection, read by workflow-block.sh, never by a skill; +7: the sentence on several startable items asks before the one that eases the others is started in place of the first; +3: the next task is worked on request; +80: the tracker part, rendered in place of the next-task subsection when docs.tracker is set: a ticket key names a task, a ticket is read as docs.tracker.read says, the tracker is written only on the owner's request, and a ticket's plan file is its working checklist when docs.tasks is set; the bullets, tracker and plans marker lines; +37: the ready bullet, rendered after the five bullets with the plans line: when every box of a ticket's plan file is checked and verified, say that the ticket is ready to be moved, and name its key; the ready marker line
		init/comments-interview.md) echo  198 ;;   # the comment-mode question: style, and the public entry points as globs when agentic, a recorded value as the default answer — read by init Step 5; +9: the field is written as exactly its two keys, replacing the recorded one; the words of ** matching no folder as /**/ or a leading **/ offset by a cut in the opening lines and by "For default"; +25: an agentic project with an eslint.config.* file is told once that /pdex:help sets up the ESLint rule
		init/tracker-interview.md)  echo  198 ;;   # the questions of a project whose tasks live in an outside tracker: keyPattern, read, create, and whether a local plan file is kept for each ticket — read by init Step 5; +24: a tracker project with plan files is asked no ledger question
		init/plugin-enablement.md)  echo  790 ;;   # +54: inspect's exit table, whose exit 5 row reads a settings file not yet created as no entry, outside the fix-and-re-run rule
		personal-setup/imprint.md)  echo  480 ;;   # the section imprinted into a personal CLAUDE.md: 457 words between the markers (personal-setup.test.sh caps them at 460) plus 23 in the two marker lines, among them an agent's report capped like a workflow's, and reading only the part of a details file the lead acts on
		init/rendered-packs.md)     echo  208 ;;   # the damaged-plugin exits and the merge into an edited copy — read by init Step 7 and update Steps 2 and 7
		review/comment-style.md)    echo 1199 ;;   # +40: a changed paragraph is judged with its whole section; +359: the opening lines map each comments: value to its section; ## Agentic comments: the three one-line forms, a reason's content, an example of each form and one refused comment; a reviewer handed Comments: agentic applies it to code and ## Comments to documentation prose; +80: an invalid comments: line takes default, ## Agentic comments names every allowed directive in a list and ends with the documentation-prose rule, and a reviewer allows a doc comment only in a file the Public entries: line matches
		comment-audit/audit-brief.md) echo 369 ;;   # the brief of one comment-audit batch, pasted whole by its Step 3: the agent judges and changes no file; the six rules that test each comment's truth before its form, rule 3 counting what the language and its standard library do as shown by the code and rule 5 naming the outside systems a project's files do not hold; a comment in a form takes the same rules; the return: one row per comment with outcome and cause, the new comment fenced under a rewrite row, and a line per unverified claim
		review/finding-format.md)   echo  906 ;;   # +310: the ## Layout rules and one full example — the second live run was a wall of text; a pre-existing finding keeps its place and sets no verdict
		review/agent-judge.md)      echo  384 ;;   # what a skill does when a validator run exits 9: the judgment-tier subagent and its brief, the --answers re-run, one fresh retry on exit 7 or 10, then an unverified check, which ends a wait for a clean run — read by every skill and reference that runs a validator; +50: the retry hands over afresh before the fresh subagent, the table comes before the calling step's own, and answers belong to one hand-over; +30: the session reads neither file and changes no validated text until the answered run ends; +34: the subagent call sets run_in_background to false, and an item about another text is a check item, no reason to report unverified
		review/validator-exits.md)  echo  240 ;;   # the rows every validator caller shares: exit 6 a defect to report, 7 --no-cache, 8 the config's classifier, 9 agent-judge.md and the key-failure line; each not-done check unverified — read by every skill and reference that runs a validator
		review/arguments.md)        echo  490 ;;   # +25: the --report summary carries every Critical in full; --worktree, --range and --report: what each changes, the report files and the summary an orchestrator gets — read only when ARGUMENTS carry one; findings.json carries scope; +68: --worktree runs the lookup and the rule lookups from <dir>, and gives Rule file: lines absolute paths
		finalize-plan/sources-of-truth.md) echo 885 ;;   # a mock settles only what its story confirmed it for; precedence, the block, the trace, the question order, where an answer goes, the Owner questions table — read by finalize-plan Step 2.5 and ground-decide-verify.md § Decision points; +10: the ownership run's exit 9 points to review/references/agent-judge.md; +11: each candidate of an unverified ownership check is a DECIDE row; +25: the question order reports an ownership run that exits 7 unverified and never re-runs it; +19: the same for an ownership run that exits 6, quoting its message to the owner as a defect to report
		plan/sequence-order.md)     echo  269 ;;   # the sequence file's bullet format, never-number, by-name rule, and the numbered-list conversion — read by plan's Output and update Step 3
		plan/story-interview.md)    echo  866 ;;   # the stories-first interview, documents, spec-only and re-spec dispositions — read at Phase 0 only for a user-facing feature; +30: the re-spec check reports a dispositions run that exits 7 unverified and never re-runs it; +18: the same for a dispositions run that exits 6, handing the owner its message as a defect to report
		plan/task-spec-fields.md)   echo   79 ;;   # the task-spec fields, in order, under their names — read by plan Phase 4 and finalize-plan Step 7
		plan/tracker.md)            echo  248 ;;   # the ticket procedure of a tracker project: the key, reading the ticket, the plan file, no key, writing to the tracker only on the owner's request, creating a ticket as create says, the ticket as the only status — read by plan Step 0, finalize-plan Step 1 and lead/references/task-ledger.md; +18: an invalid tracker: line reports the lookup's reason and stops, a plan file {KEY}.md argument names its key
		lead/ground-decide-verify.md) echo 816 ;;   # grounding, decision points, ADR capture, done and the report lines — read by lead Steps 2-6; +27: § Done points at runtime-evidence.md, § Report carries the Observed line; +8: the drive runs with null commands; +17: the ownership table's exit 9 row points to review/references/agent-judge.md and names an unverified check on the Conventional defaults line; +2: ADR capture follows the section the comments: line names; +38: the decision-point table reports an ownership run that exits 7 unverified and never re-runs it; +40: the decision-point table's exit 6 row: the same, and the owner gets its message as a defect to report
		lead/task-ledger.md)        echo  968 ;;   # +13: a task this run found blocked is not offered again, and the owner is asked only when the choice differs from the table's; the task rules for a ledger under docs.tasks: the next task, the stamp check, the choice among startable tasks, the tick, when a run ends — read by lead Step 1; +84: a fault outside the task takes the place of lead Step 5's fix, blocks the task for the run and has its end row; the next task after a blocked first_open:; the owner asked only when the choice is not first_open:; the stamp check run as a plain step; +20: a row for every nonzero exit of the counter, the no-config exit naming /pdex:init; +3: the end row names the section the run worked; +53: the next task reads ../../plan/references/tracker.md, a ticket key mission counts its plan file with --section, a key with no plan file goes to plan, and the run names no next task in a tracker project; +48: exit 6 asks for a ticket key and offers none, exit 4 in a tracker project takes the ticket's plan from the chat and reports nothing as missing; +1: a key with no plan where tracker.md puts it goes to plan; +33: the stamp check's material run that exits 6 is never re-run, reported unverified, and its message goes to the owner as a defect to report
		lead/runtime-evidence.md)   echo  655 ;;   # the runtime-evidence gate: when a drive is due, the kit lookup, who drives, the Observed line, the no-kit line, the BLOCKED rule and the verifier brief — read through ground-decide-verify.md § Done, lead Step 5 and debug Steps 1 and 3; +21: the single-kit case and the null-command case; the debug drive before the first write; +73: kits found by Glob or ls, never Grep, and the kit patch asked first, written to the main checkout's kit in a linked worktree, and only reported with nobody present; +41: with no kit at the root, kits found under the lookup's main: folder, each kit's path taken from --path kit --name <app>
		verify-kit/kit-contract.md) echo 1475 ;;   # the drive's terms, where a kit lives, its frontmatter and status, its five sections (evidence under /tmp), the key through the git common dir, feature files, login, drive rules, verdicts; the three copies a kit carries, the run-id kept across a restart, and the precedence of a Doctor failure, a mechanical failure, a FAIL and a relaunch; +40: the kit folder from the lookup's --path kit, a kit never holds a resolved project key or an absolute checkout path, and the Evidence bullet copied verbatim into the kit
		verify-kit/drive-profiles.md) echo 470 ;;   # the Browser, HTTP and CLI profiles: driver, ready, one step, evidence files, surface-only BLOCKED states; the Playwright .mcp.json entry as one JSON object and the other runners
		verify-kit/detection.md)   echo  388 ;;   # where verify-kit Step 1 looks for each fact and what it pre-fills: launch, readiness, login, surface, Playwright MCP, features, isolation
		verify-kit/refresh.md)     echo  329 ;;   # the refresh triage: which pass found a difference decides its class (doc drift, harness gap, product gap), the Do per class, the Status table — read by verify-kit Step 5
		*)                          echo    0 ;;
	esac
}

# check_references_dir <owner-key> <skill-dir> — no-ops for a skill with no references/ directory.
check_references_dir() {
	owner=$1
	skill_dir=$2
	refs_dir="$skill_dir/references"
	[ -d "$refs_dir" ] || return 0

	# A `../<other>/references/x.md` pointer is another skill's file (the comment-style rule, init's
	# schema) — asserted to resolve elsewhere, and never this skill's own to hold.
	pointed=$(grep -ohE '(\.\./[A-Za-z0-9_-]+/)?references/[A-Za-z0-9._-]+\.md' "$skill_dir/SKILL.md" 2>/dev/null \
		| grep -v '^\.\./' | sort -u)
	missing_ref=""
	for ref in $pointed; do
		[ -f "$skill_dir/$ref" ] || missing_ref="$missing_ref $ref"
	done
	[ -n "$pointed" ] && [ -z "$missing_ref" ]
	record "$owner's references/ pointers resolve, and it has some" $? "missing:$missing_ref"

	for ref_file in "$refs_dir"/*.md; do
		[ -f "$ref_file" ] || continue
		ref_name=$(basename "$ref_file")
		key="$owner/$ref_name"

		printf '%s\n' "$pointed" | grep -qxF "references/$ref_name"
		record "$owner's SKILL.md names references/$ref_name at the step that reads it" $?

		words=$(wc -w < "$ref_file" | tr -d ' ')
		cap=$(reference_cap "$key")
		[ "$cap" -gt 0 ] && [ "$words" -le "$cap" ]
		status=$?
		record "reference $key is within its size cap" "$status" \
			"words=$words cap=$cap (0 = no cap entry for this file)"

		# Skipped when the file cites nothing: recording a pass there is vacuous, and a file that
		# LOSES its citations would read as fixed.
		refs=$(grep -ohE '\.\.(/[A-Za-z0-9._-]+)+' "$ref_file" 2>/dev/null | tr -d '`' | sort -u)
		[ -z "$refs" ] && continue
		broken=""
		for ref in $refs; do
			case "$ref" in
				*/) ref=${ref%/} ;;
			esac
			[ -e "$refs_dir/$ref" ] || broken="$broken $ref"
		done
		[ -z "$broken" ]
		status=$?
		record "reference $key's ../-relative references resolve" "$status" "broken:$broken"
	done
}

# --- scripts/ hygiene: the same three-ended contract, for deterministic mechanics ---
# A bundled script carries a step whose output is computed rather than judged (init Step 7's pack
# render), so its failure modes are version skew, not prose: a SKILL.md pointing at a name that moved,
# a script nothing invokes, a syntax error that only surfaces mid-interview after the config is
# written, or a script with no test. Written against the directory exactly as check_references_dir is,
# and run for every plugin and dev skill, so the second script gets all four checks for free. Keys are
# `<owner>/<file>` so two skills' scripts can't collide on a basename.

# The suite's own naming rule, applied rather than tabulated: `<script>.sh` is covered by
# `<script>.test.sh` in this directory. A hand-maintained table said the same thing in four rows
# that could each be wrong on its own, and a new script's row could be added pointing at a file
# that never existed. Derivation cannot drift; the existence check below is what still forces the
# choice, because a bundled script with no test file names one that isn't there.
script_test_file() {
	stf_name=${1##*/}
	printf '%s\n' "${stf_name%.sh}.test.sh"
}

# A script that lands before the step that runs it, as space-separated `<owner>/<file>` keys.
# An entry must leave the list in the change that makes its SKILL.md name the script.
SCRIPTS_NOT_YET_NAMED=""

# A script a person runs by hand on a path only they know, in the same key form. No step runs
# it, so no .md file of its skill names it: agent-time.sh measures a session's logs by path, and a
# skill has no path to its own session's log.
SCRIPTS_RUN_BY_HAND="lead/agent-time.sh"

# check_scripts_dir <owner-key> <skill-dir> — no-ops for a skill with no scripts/ directory.
check_scripts_dir() {
	owner=$1
	skill_dir=$2
	scripts_dir="$skill_dir/scripts"
	[ -d "$scripts_dir" ] || return 0

	# What the OWNER names. A cross-skill consumer's citation (update runs init's renderer) proves the
	# path resolves — asserted separately below — but can never stand in for the owner's own pointer:
	# the owning skill is the one whose step the script implements. So another skill's script, cited
	# through its own `skills/<name>/scripts/` path, is not a pointer this skill has to resolve —
	# a skill can run finalize-plan's stamp check while shipping a scripts/ directory of its own.
	pointed=$(grep -ohE '(skills/[A-Za-z0-9_-]+/)?scripts/[A-Za-z0-9._-]+\.sh' "$skill_dir/SKILL.md" 2>/dev/null \
		| awk -v o="$owner" '{ if ($0 ~ /^skills\//) { n = split($0, p, "/"); if (p[2] == o) print p[3] "/" p[4] } else print }' | sort -u)
	missing_script=""
	for script_ref in $pointed; do
		[ -f "$skill_dir/$script_ref" ] || missing_script="$missing_script $script_ref"
	done
	[ -n "$pointed" ] && [ -z "$missing_script" ]
	record "$owner's scripts/ pointers resolve, and it has some" $? "missing:$missing_script"

	for script_file in "$scripts_dir"/*.sh; do
		[ -f "$script_file" ] || continue
		script_name=$(basename "$script_file")
		key="$owner/$script_name"

		case "$script_name" in
		_*) is_library=1 ;;
		*) is_library=0 ;;
		esac
		case " $SCRIPTS_NOT_YET_NAMED " in
		*" $key "*) not_yet=1 ;;
		*) not_yet=0 ;;
		esac
		case " $SCRIPTS_RUN_BY_HAND " in
		*" $key "*) by_hand=1 ;;
		*) by_hand=0 ;;
		esac

		if [ "$is_library" = 1 ]; then
			# A sourced library has no step of its own: a script beside it must source it.
			sourced_by=""
			for other_file in "$scripts_dir"/*.sh; do
				[ -f "$other_file" ] || continue
				other_name=$(basename "$other_file")
				case "$other_name" in _*) continue ;; esac
				if grep -E '^[[:space:]]*\.[[:space:]]' "$other_file" | grep -qF "$script_name"; then
					sourced_by="$sourced_by $other_name"
				fi
			done
			[ -n "$sourced_by" ]
			record "library $key is sourced by a script beside it" $? "no script sources it"
		elif [ "$by_hand" = 1 ]; then
			# A reference the skill loads is runtime prose as much as its SKILL.md.
			by_hand_namers=$(grep -rlF --include='*.md' -- "$script_name" "$skill_dir" 2>/dev/null | tr '\n' ' ')
			[ -z "$by_hand_namers" ]
			record "no .md file of $owner holds the file name $script_name (listed in SCRIPTS_RUN_BY_HAND)" $? \
				"named in: $by_hand_namers"
		elif [ "$not_yet" = 1 ]; then
			! printf '%s\n' "$pointed" | grep -qxF "scripts/$script_name"
			record "$owner's SKILL.md does not yet name scripts/$script_name (listed in SCRIPTS_NOT_YET_NAMED)" $?
		else
			printf '%s\n' "$pointed" | grep -qxF "scripts/$script_name"
			record "$owner's SKILL.md names scripts/$script_name at the step that runs it" $?
		fi

		# Every caller invokes it as `sh <path>`, so the exec bit is deliberately not trusted — but
		# that also means a syntax error waits until run time, halfway through a live interview.
		sh -n "$script_file" 2>/dev/null
		record "script $key is syntactically valid under sh -n" $?

		[ "$is_library" = 1 ] && continue
		test_file=$(script_test_file "$key")
		[ -n "$test_file" ] && [ -f "$TESTS_DIR/$test_file" ]
		status=$?
		record "script $key has a test file in the suite" "$status" \
			"expected $TESTS_DIR/$test_file (derived from the script's name)"
	done
}

for skill_dir in "$SKILLS"/*/; do
	check_references_dir "$(basename "$skill_dir")" "${skill_dir%/}"
	check_scripts_dir "$(basename "$skill_dir")" "${skill_dir%/}"
done

# Every listed key names a real script, so a rename or deletion cannot leave a stale entry.
unlisted=""
for listed_key in $SCRIPTS_NOT_YET_NAMED $SCRIPTS_RUN_BY_HAND; do
	[ -f "$SKILLS/${listed_key%%/*}/scripts/${listed_key#*/}" ] || unlisted="$unlisted $listed_key"
done
[ -z "$unlisted" ]
record "every SCRIPTS_NOT_YET_NAMED and SCRIPTS_RUN_BY_HAND entry is a script that exists" $? "no such script:$unlisted"

# check_scripts_dir tests SCRIPTS_RUN_BY_HAND first, so a key in both lists would skip the other check.
in_both=""
for listed_key in $SCRIPTS_RUN_BY_HAND; do
	case " $SCRIPTS_NOT_YET_NAMED " in
	*" $listed_key "*) in_both="$in_both $listed_key" ;;
	esac
done
[ -z "$in_both" ]
record "no key is in both SCRIPTS_NOT_YET_NAMED and SCRIPTS_RUN_BY_HAND" $? "in both:$in_both"

# --- `shift` is a POSIX special builtin: its failure can never be caught ---
# In dash — and any conformant `sh` — shifting past `$#` terminates the whole shell, so
# `shift 2 2>/dev/null || shift $#` never reaches its fallback: it aborted the entire file, which
# then reported nothing at all rather than failing. That is worse than a red assertion, and it is
# invisible under bash, where the same line works. Branch on `$#` explicitly instead. Greppable, so
# it is an assertion rather than a note; comment lines are exempt so the rule can be written down.
shift_offenders=""
for sh_file in "$SKILLS"/*/scripts/*.sh "$ROOT"/.claude/skills/*/scripts/*.sh \
	"$PLUGIN"/hooks/scripts/*.sh "$TESTS_DIR"/*.sh; do
	[ -f "$sh_file" ] || continue
	# The builtin's name is carried in a variable so this program does not match itself.
	hit=$(awk -v w="shift" '
		$0 ~ /^[ \t]*#/ { next }
		index($0, w) && (/\|\|/ || /2>[ \t]*\/dev\/null/) { printf " %d:%s", FNR, $0 }
	' "$sh_file")
	[ -n "$hit" ] && shift_offenders="$shift_offenders $(basename "$sh_file"):$hit"
done
[ -z "$shift_offenders" ]
record "no script or test catches a \`shift\` failure (fatal for a special builtin under dash)" $? \
	"$shift_offenders"

# A skill invoking another skill's script cites it through `${CLAUDE_PLUGIN_ROOT}` rather than a
# `../`-relative path (that's the documented cross-skill form, and CLAUDE_PLUGIN_ROOT moves with a
# plugin update), so the `../`-resolution loop above never sees it. Collected from every SKILL.md,
# shipped and dev-only, in whichever prefix form it was written.
crossref_broken=""
for skill_md in "$SKILLS"/*/SKILL.md "$ROOT"/.claude/skills/*/SKILL.md; do
	[ -f "$skill_md" ] || continue
	citer=${skill_md%/SKILL.md}
	citer=${citer##*/}
	for script_ref in $(grep -ohE 'skills/[A-Za-z0-9._-]+/scripts/[A-Za-z0-9._-]+\.sh' "$skill_md" \
		2>/dev/null | sort -u); do
		[ -f "$SKILLS/${script_ref#skills/}" ] \
			|| crossref_broken="$crossref_broken $citer:$script_ref"
	done
done
[ -z "$crossref_broken" ]
record "every skills/<name>/scripts/<file>.sh path a SKILL.md cites resolves" $? "$crossref_broken"

# --- The two scripts READ the schema reference; they no longer carry copies of it ---
# render-pack.sh used to carry the stackConfig-key → token mapping and validate-config.sh the schema
# field list, each compared here against config-schema.md as sets. Both now parse that file at run
# time (a markdown table for one, the JSON example for the other), so the duplication — and the two
# parity assertions that policed it — are gone. What replaces them is smaller, because the behavior
# suites do the heavy lifting: a table this file's regex can no longer read renders nothing, so
# render-pack.test.sh's 200 cases and validate-config.test.sh's 159 fail loudly, and each suite has
# an explicit missing-reference case pinning the exit code. Pinned here: that each script still names
# the file it reads, and that the column its parse depends on is still declared.

RENDER_PACK="$SKILLS/init/scripts/render-pack.sh"
VALIDATE_CONFIG="$SKILLS/init/scripts/validate-config.sh"

# The ASSIGNMENT, not a mention: both scripts name the file in their header comments too, so a plain
# grep passes even when SCHEMA_DOC has been re-pointed at a private copy — which is the drift this
# was meant to catch.
for reader in "$RENDER_PACK" "$VALIDATE_CONFIG"; do
	reader_name=$(basename "$reader")
	grep -qE '^SCHEMA_DOC=.*\.\./references/config-schema\.md' "$reader"
	record "$reader_name resolves SCHEMA_DOC to the shared schema reference" $?
done

# The renderer's fourth capture. Dropping the column leaves rows that still LOOK complete to a
# reader, and parse to nothing at all.
grep -qE '^\| *Stack .*\| *Renders as *\|' "$SCHEMA_REF"
record "the mapping table declares its 'Renders as' column" $?

# --- The renderer is invoked from two skills, so the two invocations must be one command ---
# `update` cannot cite `init/SKILL.md` (asserted above), so it carries the invocation literally — a
# duplication the anti-drift rule tolerates only with a parity check. Normalized by collapsing
# whitespace and folding away the two arguments that legitimately differ: init writes to the rule
# file, update Step 2 to a scratch path; init's config is the scope's, from the lookup.

render_invocation() {
	awk '/^ *sh .*render-pack\.sh/ { grab = 1 }
	     grab { line = $0; sub(/\\$/, "", line); buf = buf " " line
	            if ($0 !~ /\\[[:space:]]*$/) { print buf; exit } }' "$1" \
		| tr -s '[:space:]' ' ' | sed -E 's/--config [^ ]+ /--config /; s/--out .*--check-paths/--check-paths/; s/^ +//; s/ +$//'
}

init_invocation=$(render_invocation "$INIT")
update_invocation=$(render_invocation "$SKILLS/update/SKILL.md")
[ -n "$init_invocation" ] && [ "$init_invocation" = "$update_invocation" ]
record "init's and update's render-pack.sh invocations are the same command" $? \
	"init:   $init_invocation
update: $update_invocation"

# Folding `--out` away can't be allowed to fold away the path check with it: both invocations must
# actually ask for it, or a rendered glob binding nothing stops being reported in either skill.
paths_check_count=$(printf '%s\n' "$init_invocation" "$update_invocation" \
	| grep -c -- '--check-paths --project-root' | tr -d ' ')
[ "$paths_check_count" = "2" ]
record "both render-pack.sh invocations request the paths check" $? \
	"init:   $init_invocation
update: $update_invocation"

# --- The re-ask set is the renderer's to compute, and update's to read ---
# An unbound entry is not by itself a question: a literal glob has no token behind it, and a token
# that bound a sibling entry in the same render is already answered. "Re-ask that token" had no
# referent in the first case and named a correct answer in the second, so the renderer decides and
# emits the set. Both halves are pinned — the producer's line and the consumer naming it — because
# either alone is a contract with one end.
grep -q '^echo "re-ask: none"' "$RENDER_PACK" && grep -q '"re-ask: " (reask' "$RENDER_PACK"
record "render-pack.sh emits a re-ask: line on both the clean and the unbound path" $?

# BOTH callers, not just update: init Step 7 reaches the same exit 7 on a fresh interview, and a
# pack's literal glob binds nothing on plenty of correct projects.
for caller in init update; do
	grep -qF 're-ask:' "$SKILLS/$caller/SKILL.md"
	record "$caller's unbound-glob step reads the renderer's re-ask: line" $?
done

# The line is worth nothing if the skill still tells the model to re-ask per unbound ENTRY: that is
# the instruction the classification replaces, and both could sit in the prose at once.
! grep -qE 'Step 4 re-asks that token' "$SKILLS/update/SKILL.md"
record "…and no longer re-asks a token per unbound entry" $?

# --- A skipped value leaves a pack unwritten, and a partly-bound pack is no drift ---
# No pack template holds a fallback phrase: a skipped value leaves its token unrendered.
iu_init_s3=$(awk '/^## Step 3:/{on=1; next} /^## /{on=0} on' "$INIT" | tr '\n' ' ' | tr -s ' ')
! printf '%s' "$iu_init_s3" | grep -qi 'fallback'
record "init Step 3 promises no fallback for a skipped placeholder" $?

iu_init_vm=$(grep '^Rules:' "$INIT" | grep -oE 'not rendered — values missing: \{[a-z ]+\}')
iu_update_vm=$(grep '^Rules:' "$SKILLS/update/SKILL.md" | grep -oE 'not rendered — values missing: \{[a-z ]+\}')
[ -n "$iu_init_vm" ] && [ "$iu_init_vm" = "$iu_update_vm" ]
record "init's and update's Rules: lines name a pack left unwritten the same way" $? \
	"init: ${iu_init_vm:-none}; update: ${iu_update_vm:-none}"

# A stack in stacks with no stackConfig entry makes the render exit 3; Step 2 settles it.
iu_update_s2=$(awk '/^## Step 2:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md" | tr '\n' ' ' | tr -s ' ')
printf '%s' "$iu_update_s2" | grep -qE 'exit(s|ed)? 3([^0-9]|$)'
record "update Step 2 names the render's exit 3" $?

# Only a render binding none is drift; Step 2 quotes the renderer's own count line.
grep -qF 'echo "paths checked: $bound bound / $unbound unbound"' \
	"$SKILLS/init/scripts/render-pack.sh" \
	&& printf '%s' "$iu_update_s2" | grep -qF '`paths checked: 0 bound / <m> unbound`' \
	&& printf '%s' "$iu_update_s2" | grep -qE 'partly bound[^.]*information line'
record "update's exit-7 bullet calls a partly-bound render an information line" $?

# A render binding nothing is drift only when a token feeds an unbound entry: with `re-ask: none`
# Step 4 has nothing to ask, and the pack would stay drift on every run.
printf '%s' "$iu_update_s2" | grep -qE '`paths checked: 0 bound / <m> unbound`[^.]*`re-ask:` line names a token' \
	&& printf '%s' "$iu_update_s2" | grep -qE '`re-ask:` line reads `none`[^.]*information line'
record "update Step 2 calls unbound paths drift only when nothing binds and re-ask: names a token" $?

# --- A skipped pack value is asked once per plugin version ---
# The schema defines the record; init writes it; update reads it and, at the installed version,
# reminds instead of asking, so "already current" stays reachable.
sk_schema=$(awk '/^A second optional top-level key, `packDeclines`/{on=1} /^A third optional/{on=0} on' "$SCHEMA_REF" \
	| tr '\n' ' ')
printf '%s' "$sk_schema" | grep -qF '`stackConfig.<stack>.<key>`'
record "config-schema.md's packDeclines section defines the skipped-value anchor" $?
printf '%s' "$iu_init_s3" | grep -qF 'packDeclines' && ! printf '%s' "$iu_init_s3" | grep -qF 'next `/pdex:update` asks'
record "init Step 3 records a skip in packDeclines and promises no ask on every update run" $?
printf '%s' "$iu_update_s2" | grep -qF '`stackConfig.<stack>.<key>`' \
	&& printf '%s' "$iu_update_s2" | grep -qF 'and `version_relation:` is `equal`. A skipped key is a Step 3 line, never drift, and Step 4 does not ask it'
record "update Step 2 keeps a value skipped at the installed version out of drift and out of Step 4" $?
# A missing rule file is drift only when its render ran: a skipped stack's file stays absent.
printf '%s' "$iu_update_s2" | grep -qE 'no rendered copy\*\*[^.]*whose render exits 0 or 7 is drift'
record "update Step 2 calls a missing rule file drift only when its render exits 0 or 7" $?
printf '%s' "$iu_update_s2" | grep -qE '`re-ask:` line names a token whose key is not skipped' \
	&& printf '%s' "$iu_update_s2" | grep -qE 'or one whose every token is skipped, is a Step 3 information line'
record "update Step 2's exit-7 row reads the skip records" $?
awk '/^## Step 2:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md" | grep -qE '^ *\| 1, 2 or 6 \|'
record "update Step 2's exit table has a row for exits 1, 2 and 6" $?
sk_update_s10=$(awk '/^## Step 10:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md")
printf '%s' "$sk_update_s10" | grep -qF 'not rendered — exit {1|2|6}: {its first line}'
record "update Step 10's Rules line reports a render that exits 1, 2 or 6" $?
sk_update_s5b=$(awk '/^## Step 5:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md" | tr '\n' ' ' | tr -s ' ')
printf '%s' "$sk_update_s5b" | grep -qF 'keeping its `stackConfig.` anchors' \
	&& ! printf '%s' "$sk_update_s5b" | grep -qF "clear that stack's \`packDeclines\` entry"
record "update Step 5 re-opens declined hunks without clearing the stack's skip records" $?
sk_update_s6=$(awk '/^## Step 6:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md" | tr '\n' ' ' | tr -s ' ')
printf '%s' "$sk_update_s6" | grep -qE 'skip[^.]*Step 4 or 5[^.]*`packDeclines`' \
	&& printf '%s' "$sk_update_s6" | grep -qE 'drop[^.]*anchor of each key this run gave a value'
record "update Step 6 writes each skip record and drops it when the key gets a value" $?
printf '%s' "$(awk '/^## Step 7:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md" | tr '\n' ' ' | tr -s ' ')" \
	| grep -qE 'only the packs Step 2 called drift or whose values Step 5 asked'
record "update Step 7 renders a stack whose skipped values Step 5 asked" $?
printf '%s' "$sk_schema" | grep -qF 'for a stack in `stacks`' \
	&& printf '%s' "$sk_schema" | grep -qF 'drop it when they write a value for that key' \
	&& ! printf '%s' "$sk_schema" | grep -qF 'once that key holds a value' \
	&& printf '%s' "$sk_schema" | grep -qF "clearing a stack's hunk anchors"
record "config-schema.md: a skip record is for a stack in stacks, dropped on a written value, kept on re-opening hunks" $?
sk_update_s3=$(awk '/^## Step 3:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md" | tr '\n' ' ')
printf '%s' "$sk_update_s3" | grep -qF '`<stack>: not rendered — values missing: <names>`'
record "update Step 3 names each stack left unrendered by a skip" $?
sk_update_s5=$(awk '/^## Step 5:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md" | tr '\n' ' ')
printf '%s' "$sk_update_s5" | grep -qE 'Naming an active stack asks each value Step 2 found skipped'
record "update Step 5 asks a skipped value again when the owner names the stack" $?

# --- update's renders: a scratch folder outside the project, one exit table for Steps 2 and 7 ---
iu_update_s2_raw=$(awk '/^## Step 2:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md")
printf '%s' "$iu_update_s2" | grep -qE 'scratch file\*?\*? in a folder `mktemp -d` makes, outside the project'
record "update Step 2 renders to a scratch folder from mktemp -d, outside the project" $?
sk_update_s7=$(awk '/^## Step 7:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md")
printf '%s\n' "$iu_update_s2_raw" | grep -qE '^ *\| Exit \| Do \|' \
	&& printf '%s' "$sk_update_s7" | tr '\n' ' ' | grep -qF "by Step 2's exit table" \
	&& ! printf '%s\n' "$sk_update_s7" | grep -qE '^ *\| Exit '
record "update Step 7 acts on its render's exit by Step 2's exit table, holding no copy" $?

# An invalid or unchecked classifier is reported from update's own checks, never edited.
printf '%s' "$iu_update_s2" | grep -qF 'The report'"'"'s `classifier: invalid` or `classifier: unchecked` line is a Step 3 line' \
	&& printf '%s' "$iu_update_s2" | grep -qF 'Never edit `classifier`'
record "update Step 2 reports an invalid or unchecked classifier as a Step 3 line and never edits it" $?

# --- The counter is invoked from several runtime files, so the command core must be one command ---
# Same shape as the renderer's parity check: no skill reads another's `SKILL.md`, so each skill or
# reference that runs the counter (`lead/references/task-ledger.md`, `handoff`) carries the call
# literally. The script's
# own flags (`--open-list`, `--section`, `--task`) legitimately differ by consumer and are folded
# away; the project root is not allowed to, and no call names a config file, because a skill that
# drifts onto either counts a different ledger than the others and nothing in the report would say so.

count_invocations=$(awk '/^ *sh .*count-tasks\.sh/ { grab = 1 }
	grab { line = $0; sub(/\\$/, "", line); buf = buf " " line
	       if ($0 !~ /\\[[:space:]]*$/) { print buf; buf = ""; grab = 0 } }' \
	"$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md 2>/dev/null \
	| sed -E 's/[[:space:]]+/ /g; s/ --open-list//; s/ --section [^ ]+//; s/ --task [^ ]+//; s/^ +//; s/ +$//' \
	| sort -u)
count_citers=$(grep -lE 'scripts/count-tasks\.sh' "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md 2>/dev/null | grep -c '')
distinct_calls=$(printf '%s\n' "$count_invocations" | grep -c '')
[ "$distinct_calls" = "1" ] && [ "$count_citers" -ge 2 ]
record "every count-tasks.sh invocation is the same command once its own flags are folded away" $? \
	"citers=$count_citers distinct=$distinct_calls
$count_invocations"

# The folded form itself, pinned: folding `--section` away must not be able to fold the project root
# away with it, and a `--project-root` that stopped being the project's own would read as agreement.
[ "$count_invocations" = \
	"sh \"\${CLAUDE_PLUGIN_ROOT}/skills/lead/scripts/count-tasks.sh\" --project-root ." ]
record "…and that command names the project's own root and no config file" $? \
	"$count_invocations"

# --- Every counter consumer reads the completeness channel, not just the counts ---
# `count-tasks.sh` reports partial counts on purpose: a file it could not read, or a filename its
# record stream cannot carry, is named and left out of every number, with `totals_complete: no`
# saying so. A consumer that reads `total_counts:`/`first_open:` and not that line declares a ledger
# complete on the strength of counts that are short, and a hand-over omits "what I didn't scan":
# cite the counter, cite its completeness channel.
missing_channel=""
for skill_md in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md; do
	grep -qE '^ *sh .*scripts/count-tasks\.sh' "$skill_md" || continue
	grep -q 'totals_complete' "$skill_md" || missing_channel="$missing_channel ${skill_md#"$SKILLS"/}"
done
[ "$count_citers" -ge 2 ] && [ -z "$missing_channel" ]
record "every skill that runs the counter also reads its totals_complete: channel" $? \
	"citers=$count_citers missing:$missing_channel"

# Exit 6 (a tracker project) counts nothing, as exit 4 does: a file with a rule for 4 and none for 6
# leaves a tracker project's run with no rule. "Exit 4 or 6" names both codes.
missing_exit6=""
for skill_md in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md; do
	grep -qE '^ *sh .*scripts/count-tasks\.sh' "$skill_md" || continue
	exit_codes=$(LC_ALL=C tr '\n' ' ' < "$skill_md" | LC_ALL=C tr -s '[:space:]' ' ' \
		| grep -oiE '(^|[^[:alnum:]])exits? [0-9]+((, | or | and )[0-9]+)*' | grep -oE '[0-9]+' | sort -u)
	printf '%s\n' "$exit_codes" | grep -qx 4 || continue
	printf '%s\n' "$exit_codes" | grep -qx 6 || missing_exit6="$missing_exit6 ${skill_md#"$SKILLS"/}"
done
[ "$count_citers" -ge 2 ] && [ -z "$missing_exit6" ]
record "every skill that runs the counter and names its exit 4 also names its exit 6" $? \
	"citers=$count_citers missing:$missing_exit6"

# --- The task rules: lead's task-ledger reference, and their short form in the ## Workflow block ---
# A session that works a plan's tasks follows one set of rules whether lead runs or not: lead Step 1
# reads the reference for a file under docs.tasks, and the block's next-task part carries the short
# form for a session without lead. Three rules are pinned by their whole sentences in each file, so a
# sentence with the rule turned round fails: a plan with no finalize stamp is read and reported,
# never built; a blocked task holds back only the tasks that depend on it; a task whose own check
# fails for a fault outside it stays unticked and the fault is named where it sits. Lead Step 1's
# ledger row sends each task through Steps 2 to 5 and runs Step 6 once, and the reference's end
# table has the row for a fault outside the task. A fourth rule: the owner is asked only when the
# choice is another task than the first `[ ]` item. Line wrapping flattened; an edit to a pinned
# sentence updates its string here.
TASK_LEDGER="$SKILLS/lead/references/task-ledger.md"
[ -f "$TASK_LEDGER" ] && [ "$(reference_cap lead/task-ledger.md)" -gt 0 ]
record "lead/references/task-ledger.md exists and has a word cap" $?
flat() { LC_ALL=C tr '\n' ' ' | LC_ALL=C tr -s '[:space:]' ' '; }
awk '/^## Step 1:/{on=1; next} /^## /{on=0} on' "$SKILLS/lead/SKILL.md" | flat \
	| grep -qF 'Work the task ledger under `docs.tasks`: read `references/task-ledger.md`, and work the ledger by it, each task through Steps 2 to 5. Run Step 6 once, when the ledger run ends.'
record "lead Step 1 reads references/task-ledger.md for a file under docs.tasks, each task through Steps 2 to 5 and Step 6 once" $?
# In a tracker project a mission that names a ticket key ("ABC-123", "work ABC-123") takes the
# ledger row, not the row for a mission in words: the clause sits in the row that reads the reference.
awk '/^## Step 1:/{on=1; next} /^## /{on=0} on' "$SKILLS/lead/SKILL.md" | grep -F 'references/task-ledger.md' \
	| grep -qF 'or, if the lookup'"'"'s `tracker:` line is not `none`, one that names a ticket key |'
record "lead Step 1's ledger row takes a mission that names a ticket key when the tracker: line is not none" $?
ledger_flat=$({ flat < "$TASK_LEDGER"; } 2>/dev/null)
# The reference takes the same missions as that row: a mission worded "work ABC-123" counts its
# ticket's plan file, not the whole ledger, which in a tracker project exits 6 and asks for the key.
printf '%s' "$ledger_flat" | grep -qF 'If the mission names a ticket key, add `--section {KEY}` with that key to each counter run.'
record "task-ledger.md passes the ticket key a mission names to the counter as --section" $?
# Every lookup line lead or its references read is named in Step 0, where the lookup runs. The
# lookup's line names come from the Report list of resolve-config.sh --help.
lookup_names=$(sh "$SKILLS/init/scripts/resolve-config.sh" --help 2>/dev/null \
	| awk '/^Report,/ { on = 1; next } on && /^  [a-z]+: / { sub(/:.*/, "", $1); print $1 }')
lead_step0=$(awk '/^## Step 0:/{on=1; next} /^## /{on=0} on' "$SKILLS/lead/SKILL.md" | flat)
lead_lines_unnamed=""
for lookup_line in $(grep -ohE '`[a-z]+:` line' "$SKILLS/lead/SKILL.md" "$SKILLS"/lead/references/*.md | cut -d'`' -f2 | sort -u); do
	printf '%s\n' "$lookup_names" | grep -qx "${lookup_line%:}" || continue
	printf '%s' "$lead_step0" | grep -qF "\`$lookup_line\` line" || lead_lines_unnamed="$lead_lines_unnamed $lookup_line"
done
[ -n "$lookup_names" ] && [ -z "$lead_lines_unnamed" ]
record "lead Step 0 names every lookup line lead and its references read" $? "not named in Step 0:${lead_lines_unnamed:- (none)}"
next_task_flat=$(awk -v m="$wb_marker" 'f; $0 == m { f = 1 }' "$WB_REF" | flat)
for rule_sentence in \
	'| 2 | Read the plan document. Report that it is not finalized and each fault you find in it, suggest `/pdex:finalize-plan`, and stop before writing code |' \
	'If a task is blocked, report it unticked. Carry on only with tasks that do not depend on it.' \
	'If the task'"'"'s own check fails because of a fault outside the task, leave that fault untouched, in place of `lead` Step 5'"'"'s fix. Never tick the task, and name the fault with its file and line in the reply.' \
	'| Only blocked tasks and their dependents remain, one blocked by a fault outside it | Name that fault with its file and line |'; do
	printf '%s' "$ledger_flat" | grep -qF -- "$rule_sentence"
	record "task-ledger.md holds the rule sentence: $rule_sentence" $?
done
awk '/^## Choosing the task/ { on = 1; next } on && /^## / { exit } on' "$TASK_LEDGER" 2>/dev/null | flat \
	| grep -qF 'If your choice is another task, ask the owner with `AskUserQuestion`, your choice first and labeled `(Recommended)`.'
record "task-ledger.md's Choosing the task asks the owner only when the choice is another task" $?
for rule_sentence in \
	'If a task'"'"'s plan document has an `Acceptance criteria` field and no `> Finalized` line, read it, report it as not finalized with its faults, and write no code.' \
	'If a task is blocked, carry on only with tasks that do not depend on it.' \
	'If a task'"'"'s check fails because of a fault outside the task, leave the fault and the box as they are, and name the fault with its file and line.' \
	'When several items there can start, propose the one that, done first, makes the others easier, and ask before you start it in place of the first.'; do
	printf '%s' "$next_task_flat" | grep -qF -- "$rule_sentence"
	record "the ## Workflow block's next-task part holds the rule sentence: $rule_sentence" $?
done
# The counter sits with its one runtime reader's skill; the status band and handoff run it there.
[ -f "$SKILLS/lead/scripts/count-tasks.sh" ]
record "count-tasks.sh lives in lead/scripts/" $?
ct_old_path=$(grep -rlF "skills/project-sta""tus/scripts/count-tasks.sh" "$PLUGIN" 2>/dev/null \
	| grep -v -e '/node_modules/' | sed "s|^$PLUGIN/||" | tr '\n' ' ')
[ -z "$ct_old_path" ]
record "no file under plugins/ runs count-tasks.sh from project-status/scripts/" $? "found in: $ct_old_path"
# Every nonzero exit count-tasks.sh --help lists has a row in the reference's next-task table, so a
# session that meets one is told what to do; one row may hold several exits, worded Exit or Exits.
ct_exits=$(sh "$SKILLS/lead/scripts/count-tasks.sh" --help 2>/dev/null \
	| awk '/^Exit codes:/ { on = 1; next } on && /^  [1-9][0-9]*  / { printf "%s ", $1 }')
ct_rows=$(awk '/^## The next task/ { on = 1; next } on && /^## / { exit } on && /^\| Exits? / { print $0 }' \
	"$TASK_LEDGER" 2>/dev/null | cut -d'|' -f2 | tr -c '0-9\n' ' ')
ct_unrowed=""
for code in $ct_exits; do
	printf '%s\n' "$ct_rows" | tr ' ' '\n' | grep -qx "$code" || ct_unrowed="$ct_unrowed $code"
done
[ -n "$ct_exits" ] && [ -z "$ct_unrowed" ]
record "task-ledger.md's next-task table has a row for every nonzero exit count-tasks.sh --help lists" $? \
	"exits from --help: ${ct_exits:-none}; without a row:${ct_unrowed:- (none)}"
# Exit 6 is a tracker project's counter run without a ticket key: its row picks no task and asks
# for a key, as plan/references/tracker.md does, in a row of its own.
awk '/^## The next task/ { on = 1; next } on && /^## / { exit } on' "$TASK_LEDGER" 2>/dev/null \
	| grep -qxF '| Exit 6 | Pick no task. Ask the owner for a ticket key, and offer none |'
record "task-ledger.md's next-task table has a row for exit 6 that asks for a ticket key and offers none" $?

# --- A project whose tasks live in an outside tracker: one reference, three pointers ---
# Each file that locates a plan or a task points to tracker.md by the relative-path form its other
# cross-skill pointers use.
TRACKER_REF="$SKILLS/plan/references/tracker.md"
[ -f "$TRACKER_REF" ] && [ "$(reference_cap plan/tracker.md)" -gt 0 ]
record "plan/references/tracker.md exists and has a word cap" $?
for tracker_pointer in \
	"plan/SKILL.md|references/tracker.md" \
	"finalize-plan/SKILL.md|../plan/references/tracker.md" \
	"lead/references/task-ledger.md|../../plan/references/tracker.md"; do
	tp_file=${tracker_pointer%%|*}
	tp_path=${tracker_pointer#*|}
	flat < "$SKILLS/$tp_file" 2>/dev/null | grep -qF "read \`$tp_path\` and follow it"
	record "$tp_file reads $tp_path and follows it" $?
done
# handoff's brief takes the tracker rules from tracker.md and restates none of them: two wordings
# of one rule drift apart. handoff follows tracker.md from its top, so its rule for an invalid
# tracker: line stops the run before the brief is written.
handoff_flat=$(flat < "$SKILLS/handoff/SKILL.md")
printf '%s' "$handoff_flat" \
	| grep -qF 'follow `../plan/references/tracker.md` from its top, then add its `## Writing to the tracker` and `## Status` rules' \
	&& grep -qx '## Writing to the tracker' "$TRACKER_REF" && grep -qx '## Status' "$TRACKER_REF" \
	&& ! printf '%s' "$handoff_flat" | grep -qiE 'write to (a|the) (ticket|tracker)|ready to be moved'
record "handoff follows tracker.md from its top, adds its Writing to the tracker and Status rules and restates none of them" $?
# tracker.md and the Workflow block's tracker part state one write rule: any write to the tracker
# waits for the owner's request. A rule for one kind of write followed by a "never write ...
# otherwise" sentence allows that kind alone, so tracker.md holds no such sentence.
tracker_ref_flat=$(flat < "$TRACKER_REF")
printf '%s' "$tracker_ref_flat" | grep -qF 'Write to the tracker only when the owner asks.' \
	&& ! printf '%s' "$tracker_ref_flat" | grep -qiE 'never write [^.]*otherwise' \
	&& flat < "$WB_REF" | grep -qF 'Never write to the tracker unless the owner asks.'
record "tracker.md and workflow-block.md each write to the tracker only on the owner's request, and tracker.md forbids no other write" $?
# A tracker project is never told that its tasks or its ledger are missing: a sentence holding
# such a phrase carries a tracker branch, recognised as the word "tracker" in that same sentence.
# "not configured" and "is missing" count only with a task or ledger word at most three words
# before them, so a missing command or debug log is not such a phrase. Report templates in fences
# are read too. plan/references/tracker.md is skipped: a run reads it only in a tracker project.
MISSING_TASKS_PATTERNS='no task ledger
no ledger configured
no configured task
no docs\.tasks configured
(task|ledger)\S*\s+(\S+\s+){0,2}not configured
(task|ledger)\S*\s+(\S+\s+){0,2}(is|are)\s+missing
there (is|are) no\s+(\S+\s+){0,2}(task|ledger)
no\s+(\S+\s+){0,1}(task|ledger)\S*\s+(is|are)\s+configured'
missing_unbranched=$(SKILLS="$SKILLS" PATTERNS="$MISSING_TASKS_PATTERNS" node -e '
	const fs = require("fs"), path = require("path");
	const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) =>
		e.isDirectory() ? walk(path.join(d, e.name)) : e.name.endsWith(".md") ? [path.join(d, e.name)] : []);
	const missing = new RegExp(process.env.PATTERNS.split("\n").join("|"), "i");
	for (const f of walk(process.env.SKILLS)) {
		if (path.relative(process.env.SKILLS, f) === path.join("plan", "references", "tracker.md")) continue;
		const chunks = [];
		let cur = "", start = 0;
		const flush = () => { if (cur.trim()) chunks.push([start, cur]); cur = ""; };
		fs.readFileSync(f, "utf8").split("\n").forEach((l, i) => {
			if (/^\s*$/.test(l) || /^\s*(```|~~~)/.test(l)) return flush();
			if (/^\s*([-*+]|\d+\.)\s|^\s*\||^\s*[A-Z][A-Za-z ]*: /.test(l)) flush();
			if (!cur) start = i + 1;
			cur += " " + l.trim();
		});
		flush();
		for (const [line, text] of chunks)
			for (const s of text.split(/(?<=[.!?])\s+(?=[A-Z`"{(])/))
				if (missing.test(s) && !/tracker/i.test(s))
					console.log(`${path.relative(process.env.SKILLS, f)}:${line}: ${s.trim().slice(0, 100)}`);
	}' 2>&1)
[ -z "$missing_unbranched" ]
record "no skill file says tasks or a ledger are missing in a sentence without a tracker branch" $? "$missing_unbranched"

# --- CONTRIBUTING's validators table has a row for every validator, by its pack id ---
unnamed_packs=""
validator_rows=$(section_rows "$ROOT/CONTRIBUTING.md" "## The validators")
for pack_file in "$PLUGIN"/tools/validate/packs/*.json; do
	pack_id=$(basename "$pack_file" .json)
	printf '%s\n' "$validator_rows" | grep -qE "^\| *\`$pack_id\` *\|" || unnamed_packs="$unnamed_packs $pack_id"
done
[ -z "$unnamed_packs" ]
record "CONTRIBUTING's validators table has a row for every validator pack, by its id" $? "missing:$unnamed_packs"

# --- The dev docs face forward: no marker of narrated history ---
# comment-style.md's documentation rule, held mechanically: a decision date, "used to", "a review
# found" and their kin state history, which belongs in commit messages. Quoted text and code spans
# are skipped, since that is where the rule quotes its own examples. The markers are a filter, not
# a proof: a sentence can narrate without one, and review still reads for that. The documents are
# the ones /workspace-review Step 6 names, read from there so the two lists are one.
dev_docs=$(awk '/^For each touched developer document/{on=1} on && /^$/{exit} on{print}' \
	"$ROOT/.claude/skills/workspace-review/SKILL.md" | grep -oE '`[A-Za-z0-9_./-]+\.md`' | tr -d '`')
missing_docs=""
for d in $dev_docs; do
	[ -f "$ROOT/$d" ] || missing_docs="$missing_docs $d"
done
[ "$(printf '%s\n' $dev_docs | grep -c .)" -ge 4 ] && [ -z "$missing_docs" ]
record "/workspace-review Step 6 names the developer documents, and each exists" $? "named: $(echo $dev_docs) missing:$missing_docs"
# The names are repo-relative and carry no space; node resolves them under ROOT, which may.
# shellcheck disable=SC2086
narration_hits=$(ROOT="$ROOT" node -e '
	const fs = require("fs");
	const marker = /\b20\d\d-\d\d\b|\(decided\b|\bdecided 20|\bused to\b|\b(was|were) (found|caught)\b|\breview (found|caught)\b|\bcaught by review\b|\bfound by (adversarial )?review\b|\b(an|the) earlier version\b|\bearlier versions\b|\bthe first (draft|version)\b/i;
	const oldName = /\b[Tt]he old [A-Z]/;
	for (const f of process.argv.slice(1)) {
		fs.readFileSync(require("path").join(process.env.ROOT, f), "utf8").split("\n").forEach((line, i) => {
			const prose = line.replace(/`[^`]*`/g, "").replace(/"[^"]*"/g, "");
			if (marker.test(prose) || oldName.test(prose)) console.log(`${f}:${i + 1}: ${line.trim().slice(0, 90)}`);
		});
	}' $dev_docs 2>&1)
[ -z "$narration_hits" ]
record "the dev docs carry no marker of narrated history" $? "$narration_hits"

# --- No test loop word-splits a list of paths ---
# grep -l, find and ls print paths, and a `for` over their unquoted output splits a checkout path
# that holds a space, so the loop reads files that do not exist and its assertions go quiet. Loop
# over the glob instead: a glob expands to whole paths.
split_loops=$(grep -nE 'for [a-z_]+ in \$\((grep -[a-zA-Z]*l|find |ls )' "$TESTS_DIR"/*.sh 2>/dev/null)
[ -z "$split_loops" ]
record "no test script loops over the word-split output of grep -l, find or ls" $? "$split_loops"

# --- Repo-local dev skills: not shipped, still capped ---
# `.claude/skills/` at the repo root is workspace-only — the consumer cache holds the contents of
# plugins/pdex/ and nothing else — so the plugin-skill loops above deliberately don't reach
# these: no README row, no config read, no CLAUDE.md template entry. The one rule that does carry
# over is the size cap, since a skill whose whole purpose is stopping the prose-growth loop is the
# last place that loop should be allowed to run.

dev_skill_cap() {
	case "$1" in
		workspace-review) echo 1787 ;;   # +626: Step 1.5 has an agent read the staged change for private names where the local check exists; the placement classification and the whole-section read in Step 3 are instructions; Step 3.5 runs the changed step with a cold agent, and routes a how-often question to an evals/run.sh case; Step 6 judges each sentence through tools/validate (narration, and history for the dev docs); +34: Step 6 reports a narration or history run that exits 7 not done and never re-runs it; +17: Step 6 does the same for a run that exits 6 and gives the owner its message as a defect to report
		*)                echo   0 ;;   # same forcing function as the plugin skills' caps
	esac
}

for skill_dir in "$ROOT"/.claude/skills/*/; do
	[ -f "$skill_dir/SKILL.md" ] || continue
	skill=$(basename "$skill_dir")

	declared=$(sed -n 's/^name: *//p' "$skill_dir/SKILL.md" | head -1)
	[ "$declared" = "$skill" ]
	record "dev skill $skill's frontmatter name matches its directory" $? "declared '$declared'"

	words=$(wc -w < "$skill_dir/SKILL.md" | tr -d ' ')
	cap=$(dev_skill_cap "$skill")
	[ "$cap" -gt 0 ] && [ "$words" -le "$cap" ]
	status=$?
	record "dev skill $skill's SKILL.md is within its prompt-size cap" "$status" \
		"words=$words cap=$cap (0 = no cap entry for this skill)"

	# A dev skill may split into references/ or bundle a scripts/ on the same terms as a shipped one;
	# keyed `dev-<name>` so its cap and test-table entries can never collide with a plugin skill's.
	check_references_dir "dev-$skill" "${skill_dir%/}"
	check_scripts_dir "dev-$skill" "${skill_dir%/}"
done

# The loop above records nothing when the directory is empty — unlike the pack/slot loops, whose
# glob-literal paths fail loudly — so the one skill this repo requires is asserted by name.
[ -f "$ROOT/.claude/skills/workspace-review/SKILL.md" ]
record "the dev-only workspace-review skill is present" $?

# The cold run's agent is not inside a plugin run, so CLAUDE_PLUGIN_ROOT is unset for it and every
# `${CLAUDE_PLUGIN_ROOT}/...` path a skill invokes resolves to nothing — a step that "ran" and found
# no script reads exactly like a step that was never wired.
grep -q 'CLAUDE_PLUGIN_ROOT=' "$ROOT/.claude/skills/workspace-review/SKILL.md" 2>/dev/null
record "workspace-review's cold run tells the agent to set CLAUDE_PLUGIN_ROOT" $? \
	"the brief has to set it; nothing else does outside a plugin run"

# --- Fixture hygiene: a mutation run must leave the fixtures it mutated restored ---
# A script-side mutation test once rewrote every validate-config fixture in place (a stray
# "mutated": true key plus *.tmp droppings) and the suite stayed green, because no assertion reads
# a fixture for what it should NOT contain. Committed fixture pollution silently changes what the
# tests test.
residue=$(find "$TESTS_DIR/fixtures" \( -name '*.tmp' -o -name '*.clean' -o -name '*.bak' \) 2>/dev/null | head -5)
[ -z "$residue" ]
record "no temp-file residue under tests/fixtures" $? "$residue"

scarred=$(grep -rln '"mutated"' "$TESTS_DIR/fixtures" 2>/dev/null | head -5)
[ -z "$scarred" ]
record "no fixture carries a mutation-test scar" $? "$scarred"

# --- The spec's hard ceiling: 500 lines and ~5k tokens for every SKILL.md, present and future ---
# The budgets above are chosen numbers, one per skill, set just above what that skill costs today.
# This is the number nobody chooses. The agent-skills spec
# (https://blog.memoryplugin.com/what-are-agent-skills/#what-makes-a-skill-good) puts a skill under
# 500 lines and ~5,000 tokens — ~3,750 words at this repo's prose density — with the detail in
# references/ and the deterministic mechanics in scripts. It binds shipped and dev-only skills alike,
# and it binds the budget TABLE too: without that, the ceiling is one edited `skill_budget` line away
# from being raised out of existence, which is precisely how the caps stopped working the first time.

SPEC_MAX_LINES=500
SPEC_MAX_WORDS=3750

# `update` is the one file above the ceiling and is grandfathered at its existing
# budget rather than exempted: the number below is a debt to pay down and must never be raised, and
# the list is closed — a new skill has no history to grandfather, so it gets the spec number.
spec_word_ceiling() {
	case "$1" in
		update) echo 4050 ;;
		*)      echo "$SPEC_MAX_WORDS" ;;
	esac
}

over_budget=""
for skill_md in "$SKILLS"/*/SKILL.md "$ROOT"/.claude/skills/*/SKILL.md; do
	[ -f "$skill_md" ] || continue
	skill_path=${skill_md%/SKILL.md}
	skill=${skill_path##*/}
	ceiling=$(spec_word_ceiling "$skill")

	lines=$(wc -l < "$skill_md" | tr -d ' ')
	[ "$lines" -le "$SPEC_MAX_LINES" ]
	status=$?
	record "$skill's SKILL.md is within the spec's line ceiling" "$status" \
		"lines=$lines ceiling=$SPEC_MAX_LINES"

	words=$(wc -w < "$skill_md" | tr -d ' ')
	[ "$words" -le "$ceiling" ]
	status=$?
	record "$skill's SKILL.md is within the spec's word ceiling" "$status" \
		"words=$words ceiling=$ceiling"

	# The budget table itself. A 0 (no entry) is already a failure in the loops above; what this
	# adds is the other end — an entry set above what the spec allows that skill.
	case "$skill_md" in
		"$ROOT"/.claude/skills/*) budget=$(dev_skill_cap "$skill") ;;
		*)                        budget=$(skill_budget "$skill") ;;
	esac
	[ "$budget" -le "$ceiling" ] || over_budget="$over_budget $skill=$budget>$ceiling"
done
[ -z "$over_budget" ]
record "no per-skill budget entry is set above the spec's word ceiling" $? "$over_budget"

# --- No skill sends the user to `init` for something `update` owns ---
# Pointing at init to fill in a command or add a stack was correct before 0.6 and is now a re-run of
# the whole interview. "Config missing → run init" is the one legitimate init redirect, so the match
# is narrowed to sentences about *changing* a recorded value.

misdirect=""
for skill_dir in "$SKILLS"/*/; do
	hits=$(grep -nE '(re-?run|running|run) .{0,40}init' "$skill_dir/SKILL.md" 2>/dev/null \
		| grep -iE 'fill (these|it|one|them) in|add a stack|change (a|the) (command|field|value)|set one|update (commands|paths)' \
		| grep -viE "doesn't exist|does not exist|never ran|full re-?interview|whole interview")
	[ -n "$hits" ] && misdirect="$misdirect $skill:$hits"
done
[ -z "$misdirect" ]
record "no skill points at init for a change update owns" $? "$misdirect"

# --- Cited step numbers must point at a step that exists ---
# The anti-drift rule has one skill reference another's steps by number instead of paraphrasing them,
# which makes those numbers a contract: inserting a step (0.6 added init's `## Step 0`) silently
# re-points every citation, and nothing else here would notice. Bare `Step N` is too common in prose
# to match, so this keys off the explicit "`<skill>` Step N" form — `[^ ]*` after the closing backtick
# lets a possessive ("`init`'s Step 4") count too, in either apostrophe. CONTRIBUTING's state grid
# cites steps the same way and drifts the same way, so it's checked as a citing file as well.

# Slot definitions cite consuming-skill steps in the same form ("## Injection point": `commit`
# Step 3), and a project author reads that citation — renumbering a consumer must
# fail here, not in a consuming project. The citing files are globbed in the loop, never joined into
# a string, so a checkout path with a space in it stays one path.
for target_dir in "$SKILLS"/*/; do
	target=$(basename "$target_dir")

	for citing in "$ROOT/CONTRIBUTING.md" "$ROOT/README.md" "$SKILLS"/*/SKILL.md \
		"$SLOTS"/*.md; do
		# A file's own steps are cited bare ("Step 4 asks"), which this deliberately doesn't match;
		# only the backticked cross-reference form is a contract between two files.
		case "$citing" in
			*"/$target/SKILL.md") continue ;;
		esac

		# `plan` numbers its own sections `## Phase N:` and is cited that way by the skills
		# downstream of it, so the contract is the citation FORM, not the word "Step": both
		# keywords resolve against the heading the target skill actually writes.
		broken=""
		cited=""

		# The third citation form: `<skill>`'s <Heading> section. finalize-plan leans on `plan`'s
		# Output section for the task-file shapes, and a heading rename there would silently
		# re-point it — the same failure the numbered forms are checked for.
		heads=$(grep -ohE '`'"$target"'`'"'"'s [A-Z][A-Za-z &-]* section' "$citing" 2>/dev/null \
			| sed -E 's/^.*'"'"'s //; s/ section$//' | sort -u)
		if [ -n "$heads" ]; then
			broken_heads=$(printf '%s\n' "$heads" | while IFS= read -r head; do
				[ -n "$head" ] || continue
				grep -qE "^#+ $head\$" "$target_dir/SKILL.md" || printf 'section-%s ' "$head"
			done)
			[ -n "$broken_heads" ] && broken="$broken $broken_heads"
			cited="$cited sections:$(printf '%s' "$heads" | tr '\n' ',')"
		fi

		for kind in Step Phase; do
			refs=$(grep -ohE '`'"$target"'`[^ ]* '"$kind"' [0-9]+(\.[0-9]+)?' "$citing" 2>/dev/null \
				| grep -oE '[0-9]+(\.[0-9]+)?$' | sort -u)
			[ -z "$refs" ] && continue
			for n in $refs; do
				cited="$cited $kind-$n"
				grep -qE "^## $kind $n:" "$target_dir/SKILL.md" || broken="$broken $kind-$n"
			done
		done
		[ -z "$cited" ] && continue
		# Name computed up front, and the status captured into a variable: a command substitution
		# anywhere in record's argument list runs before `$?` expands and would reset it to that
		# command's status, silently making the assertion unfailable (it did, once, right here).
		citing_name=$(basename "$citing")
		[ -z "$broken" ]
		status=$?
		record "$citing_name's \`$target\` step citations resolve" "$status" \
			"missing in $target:$broken cited:$cited"
	done
done

# --- A skill that WRITES a decision record drafts it from the configured template ---
# A template path built without its directory resolves to the repo root, and the skill silently falls
# back to a template-less shape. The filename-under-its-directory half is checked above; this checks
# that a decisions-*writing* skill consults the field at all. Skills that only read the decisions
# index (`plan`, `debug`) are exempt by omission. `lead` files ADRs
# by lead/references/ground-decide-verify.md § ADR capture; the ground-decide-verify entry checks
# that file.

# lead reads the whole file at Step 2, and the file has the five sections its readers cite.
gdv_reach=""
for section in 'Grounding' 'Decision points' 'ADR capture' 'Done' 'Report'; do
	grep -qx "## $section" "$GDV" || gdv_reach="$gdv_reach no-heading:$section"
done
awk '/^## Step 2:/{on=1; next} /^## /{on=0} on' "$SKILLS/lead/SKILL.md" \
	| grep -qF 'Read `references/ground-decide-verify.md` once, whole, before the first item' \
	|| gdv_reach="$gdv_reach lead-Step-2"
[ -z "$gdv_reach" ]
record "lead Step 2 reads ground-decide-verify.md, which has the five sections" $? \
	"missing:$gdv_reach"

# The runtime-evidence gate lives once, in lead/references/runtime-evidence.md: § Done and lead
# Step 5 each name it, and its sections are the ones those readers are pointed at.
RTE="$SKILLS/lead/references/runtime-evidence.md"
rte_headings=$(grep '^## ' "$RTE" | tr '\n' '|')
[ "$rte_headings" = '## When a drive is due|## Finding the kit|## Who drives|## The Observed line|## With no kit|## A BLOCKED task|## The verifier brief|' ]
record "runtime-evidence.md has its seven sections, in order" $? "headings: $rte_headings"

# What goes on after a BLOCKED task is task-ledger.md's blocked-task rule, held there once: the
# section points to it and states no rule of its own.
rte_blocked=$(awk '/^## A BLOCKED task$/{on=1; next} /^## /{on=0} on' "$RTE")
printf '%s\n' "$rte_blocked" | grep -qxF -- '- Carry on as the blocked-task rule of `task-ledger.md` says.'
record "runtime-evidence.md § A BLOCKED task carries on by task-ledger.md's blocked-task rule" $?
! grep -qF 'Continue with the next task that does not depend on it.' "$RTE"
record "runtime-evidence.md states no carry-on rule of its own for a BLOCKED task" $?

rte_reach=""
awk '/^## Done$/{on=1; next} /^## /{on=0} on' "$GDV" | grep -qF 'read `runtime-evidence.md`, beside this file' \
	|| rte_reach="$rte_reach GDV-Done"
awk '/^## Step 5:/{on=1; next} /^## /{on=0} on' "$SKILLS/lead/SKILL.md" \
	| grep -qF '`references/runtime-evidence.md`' || rte_reach="$rte_reach lead-Step-5"
[ -z "$rte_reach" ]
record "ground-decide-verify.md § Done and lead Step 5 name runtime-evidence.md" $? \
	"missing:$rte_reach"

# The verifier brief ends with the sentence lead Step 4 ends every brief with.
RTE_END='If anything required is missing or ambiguous, stop and report it, do not choose.'
[ "$(tail -n 1 "$RTE")" = "> $RTE_END" ] \
	&& awk '/^## Step 4:/{on=1; next} /^## /{on=0} on' "$SKILLS/lead/SKILL.md" | tr '\n' ' ' | grep -qF "ends: \"$RTE_END\""
record "runtime-evidence.md's verifier brief ends with lead Step 4's closing sentence" $?

# The kit lookup takes a lone kit as it is, without matching an app directory.
awk '/^## Finding the kit$/{on=1; next} /^## /{on=0} on' "$RTE" | tr '\n' ' ' | grep -qF 'With one ' \
	&& awk '/^## Finding the kit$/{on=1; next} /^## /{on=0} on' "$RTE" | tr '\n' ' ' | grep -qF 'use it'
record "runtime-evidence.md § Finding the kit takes the single kit as it is" $?

# A drive is due even when both gate commands are null.
awk '/^## When a drive is due$/{on=1; next} /^## /{on=0} on' "$RTE" | tr '\n' ' ' | sed 's/  */ /g' \
	| grep -qF 'When both are `null`, drive anyway.'
record "runtime-evidence.md drives when both gate commands are null" $?

# § Done sends the run to runtime-evidence.md whether or not a gate command is null.
awk '/^## Done$/{on=1; next} /^## /{on=0} on' "$GDV" | tr '\n' ' ' | sed 's/  */ /g' \
	| grep -qF 'whether or not either command is `null`'
record "ground-decide-verify.md § Done drives whether or not a gate command is null" $?


# A debug run drives the reported feature before its first write.
awk '/^## When a drive is due$/{on=1; next} /^## /{on=0} on' "$RTE" | tr '\n' ' ' | sed 's/  */ /g' \
	| grep -qF 'In `debug`, drive the reported feature before the first write'
record "runtime-evidence.md drives a debug run before the first write" $?

# A debug run with several kits uses the kit of the app the report names.
awk '/^## Finding the kit$/{on=1; next} /^## /{on=0} on' "$RTE" | tr '\n' ' ' | sed 's/  */ /g' \
	| grep -qF 'the app the report names'
record "runtime-evidence.md finds the kit for a debug run by the reported app" $?

# debug Step 3 sends a FAIL after the fix back to rework.
awk '/^## Step 3:/{on=1; next} /^## /{on=0} on' "$SKILLS/debug/SKILL.md" | tr '\n' ' ' | sed 's/  */ /g' \
	| grep -qF 'rework the fix and drive again'
record "debug Step 3 reworks a fix whose drive ends FAIL" $?

# debug's Output line has a slot for a FAIL after the fix.
awk '/^## Output/{on=1; next} /^## /{on=0} on' "$SKILLS/debug/SKILL.md" | tr '\n' ' ' | sed 's/  */ /g' \
	| grep -qF 'FAIL — evidence path if the fix did not hold'
record "debug's Output has a FAIL slot after the fix" $?

# runtime-evidence.md's Observed section gives debug's two-drive form.
awk '/^## The Observed line$/{on=1; next} /^## /{on=0} on' "$RTE" | tr '\n' ' ' | sed 's/  */ /g' \
	| grep -qF 'In `debug`, one line carries the drive before the fix'
record "runtime-evidence.md names debug's two-drive Observed form" $?

# debug Step 1 gives a file no domain covers the label other.
awk '/^## Step 1:/{on=1; next} /^## /{on=0} on' "$SKILLS/debug/SKILL.md" | tr '\n' ' ' | sed 's/  */ /g' \
	| grep -qF 'any other file → `other`'
record "debug Step 1 gives a file no domain covers the label other" $?

# debug Step 2 binds the ADR line's values to Step 1b's state.
awk '/^## Step 2:/{on=1; next} /^## /{on=0} on' "$SKILLS/debug/SKILL.md" | tr '\n' ' ' | sed 's/  */ /g' \
	| grep -qF '"not tracked" when docs.decisions is null'
record "debug Step 2 binds the ADR line's values to Step 1b's state" $?

# a forked skill never asks mid-run.
fork_askers=""
for f in "$SKILLS"/*/SKILL.md; do
	awk 'NR==1&&/^---$/{on=1;next} on&&/^---$/{exit} on' "$f" | grep -qx 'context: fork' || continue
	awk 'c>=2{print} /^---$/{c++}' "$f" | grep -qE 'Proceed\?|AskUserQuestion' \
		&& fork_askers="$fork_askers $(basename "$(dirname "$f")")"
done
[ -z "$fork_askers" ]
record "a forked skill never asks mid-run${fork_askers:+ (offenders:$fork_askers)}" $?

# kit-contract.md's Evidence section derives the project key through the git common dir.
awk '/^## Evidence$|^### Evidence$/{on=1; next} /^##/{on=0} on' "$KIT_CONTRACT" | grep -qF -- '--git-common-dir'
record "kit-contract.md derives the project key through the git common dir" $?

# --- verify-kit refreshes an existing kit: Step 5 and references/refresh.md ---
VK="$SKILLS/verify-kit/SKILL.md"
REFRESH="$SKILLS/verify-kit/references/refresh.md"
vk_step() { awk -v h="^## Step $1:" '$0 ~ h {on=1; next} /^## /{on=0} on' "$VK" | tr '\n' ' ' | sed 's/  */ /g'; }

vk_step 1 | grep -qF 'If the kit folder exists for an app, skip that app'"'"'s detection and take it to Step 5.'
record "verify-kit Step 1 sends an app with an existing kit to the refresh step" $?

vk_step 5 | grep -qF 'spawn one read-only `Explore` agent per feature file, all in one message.'
record "verify-kit Step 5 spawns one read-only Explore agent per feature file" $?

vk_step 5 | grep -qF 'Return each entry point, a button, a shortcut, a route or a command, that the source has for this feature and the file lacks.'
record "verify-kit Step 5's brief names the four kinds of entry point" $?

vk_step 5 | grep -qF 'Set Status only after the live pass:'
record "verify-kit Step 5 sets Status only after the live pass" $?

refresh_classes=""
for class in 'doc drift' 'harness gap' 'product gap'; do
	grep -qE "^\| [^|]+ \| [^|]+ \| $class \| " "$REFRESH" || refresh_classes="$refresh_classes '$class'"
done
[ -z "$refresh_classes" ]
record "refresh.md's triage table carries the classes doc drift, harness gap and product gap as cells" $? "missing:$refresh_classes"

tr '\n' ' ' < "$REFRESH" | sed 's/  */ /g' \
	| grep -qF 'the source check yields doc drift only, and the live pass yields harness or product gaps only.'
record "refresh.md: the source check yields doc drift only, the live pass harness or product gaps only" $?

tr '\n' ' ' < "$REFRESH" | sed 's/  */ /g' | grep -qF 'Take the first row that fits.'
record "refresh.md takes the first triage row that fits" $?

tr '\n' ' ' < "$REFRESH" | sed 's/  */ /g' | grep -qF 'The source check edits names and paths only: a handle, a route, a label, an entry point. It never rewrites a Proof or Gotchas sentence.'
record "refresh.md: the source check edits names and paths only, never a Proof or Gotchas sentence" $?

tr '\n' ' ' < "$REFRESH" | sed 's/  */ /g' | grep -qF 'A drive that ends PASS changes no file.'
record "refresh.md: a drive that ends PASS changes no file" $?
grep -qxF '| Source check | An entry point the source has for the feature and the file lacks | doc drift | Report it as unmapped; write nothing for it |' "$REFRESH"
record "refresh.md reports an unmapped entry point and writes nothing for it" $?

grep -qxF '| Any feature FAIL or BLOCKED | Unchanged |' "$REFRESH"
record "refresh.md's Status table keeps the line unchanged on any FAIL or BLOCKED" $?

vk_output=$(awk '/^## Output$/{on=1; next} /^## /{on=0} on' "$VK")
missing_vk_lines=""
for line in 'Doc drift:' 'Harness gaps:' 'Product gaps:' 'Files changed:'; do
	printf '%s\n' "$vk_output" | grep -q "^$line " || missing_vk_lines="$missing_vk_lines '$line'"
done
[ -z "$missing_vk_lines" ]
record "verify-kit's Output carries the Doc drift, Harness gaps, Product gaps and Files changed lines" $? "missing:$missing_vk_lines"

grep -qF -- '- The **live pass** is the set of drives verify-kit Step 5 makes, one per feature.' "$KIT_CONTRACT"
record "kit-contract.md defines the live pass as the drives verify-kit Step 5 makes" $?

# --- a kit and a debug log carry no machine path; kits are found where the lookup puts them ---
# A tracked kit or debug log with a resolved evidence path publishes the writer's home folder.
squeeze() { LC_ALL=C tr '\n' ' ' | LC_ALL=C tr -s '[:space:]' ' '; }
machine_paths=$(grep -rnF -e '/Users/' -e '/tmp/pdex-evidence/-' "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/)
[ -z "$machine_paths" ]
record "no SKILL.md or references/ file holds /Users/ or a resolved evidence folder" $? "$machine_paths"

squeeze < "$RTE" | grep -qF 'With nobody present, report the kit patch; never write it.'
record "runtime-evidence.md's verifier brief reports the kit patch with nobody present" $?
rte_find=$(awk '/^## Finding the kit$/{on=1; next} /^## /{on=0} on' "$RTE" | squeeze)
printf '%s\n' "$rte_find" | grep -qF 'Glob' && printf '%s\n' "$rte_find" | grep -qF 'never Grep'
record "runtime-evidence.md § Finding the kit finds kits with Glob, never Grep" $?
# A linked worktree on the main checkout's personal config has no kit of its own: the gitignored kit
# stays under the main: folder, so the root glob alone reports "no kit".
printf '%s\n' "$rte_find" | grep -qF 'main:' && printf '%s\n' "$rte_find" | grep -qF -- '--path kit --name <app>'
record "runtime-evidence.md § Finding the kit globs under the lookup's main: folder and takes each kit from --path kit" $?

grep -qF -- '--path kit --name' "$VK"
record "verify-kit takes each kit folder from the lookup's --path kit --name" $?
kit_literal=$( { awk 'NR == 1 && /^---$/ {fm = 1; next} fm && /^---$/ {fm = 0; next} !fm' "$VK" \
	| grep -nF '.claude/skills/verifier-' | sed 's|^|verify-kit/SKILL.md:|'; \
	grep -nF '.claude/skills/verifier-' "$KIT_CONTRACT" "$REFRESH"; } )
[ -z "$kit_literal" ]
record "verify-kit below its frontmatter, kit-contract.md and refresh.md name no .claude/skills/verifier- path" $? "$kit_literal"

awk '/^## Step 4: Write Debug Log$/{on=1; next} /^## /{on=0} on' "$SKILLS/debug/SKILL.md" | grep -qF '`<project key>`'
record "debug's log-writing step writes the evidence path's project key as <project key>" $?

squeeze < "$KIT_CONTRACT" | grep -qF 'It never holds a resolved project key or an absolute checkout path.'
record "kit-contract.md: a kit never holds a resolved project key or an absolute checkout path" $?

kc_rules=$(awk '/^## Rules every drive keeps$/{on=1; next} /^## /{on=0} on' "$KIT_CONTRACT" | squeeze)
printf '%s\n' "$kc_rules" | grep -qF 'With nobody present, report the patch; never write it.'
record "kit-contract.md's drive Rules report a patch with nobody present, never write it" $?

squeeze < "$KIT_CONTRACT" | grep -qF 'It copies the first bullet under Evidence, verbatim with its placeholders, into the kit'"'"'s Evidence section.'
record "kit-contract.md copies the first Evidence bullet verbatim with its placeholders into the kit" $?

vk_perm=$(awk '/^## Output$/{on=1; next} /^## /{on=0} on' "$VK" | grep '^Permissions:')
printf '%s\n' "$vk_perm" | grep -qF '`.claude/settings.json` when Step 0'"'"'s `scope:` line reads `project`' \
	&& printf '%s\n' "$vk_perm" | grep -qF '`.claude/settings.local.json` when it reads `personal`' \
	&& printf '%s\n' "$vk_perm" | grep -qF 'this skill never writes that file'
record "verify-kit's Output Permissions: line names one settings file per scope and never writes it" $? "$vk_perm"

# The brief is a blockquote: strip its '> ' prefixes before joining lines.
rte_brief=$(awk '/^## The verifier brief$/{on=1; next} /^## /{on=0} on' "$RTE" | sed 's/^> \{0,1\}//' | squeeze)
printf '%s\n' "$rte_brief" | grep -qF 'Presence: `{someone is present | nobody is present}`.' \
	&& printf '%s\n' "$rte_brief" | grep -qF 'the same kit under the lookup'"'"'s main: folder if any'
record "runtime-evidence.md's verifier brief carries the presence input and the lookup's main: folder as the kit to patch" $?

# CONTRIBUTING.md names no evidence ignore line.
! grep -qF 'evidence ignore line' "$ROOT/CONTRIBUTING.md"
record "CONTRIBUTING names no evidence ignore line" $?

# The shared file carries no task-ledger mechanics: those live in lead/references/task-ledger.md,
# read only for a file under docs.tasks.
gdv_ledger=$(grep -niE 'criteria_due|Frontier:|start now|start-now|finalize-stamp|finalize stamp|tasksSequenceFile|- \[[ x]\]|plan doc' "$GDV")
[ -z "$gdv_ledger" ]
record "ground-decide-verify.md carries no task-ledger mechanics" $? "$gdv_ledger"

for skill in ground-decide-verify handoff; do
	grep -qF 'decisionsAdrTemplateFile' "$(procedure_file "$skill")"
	record "$skill drafts a decision record from the configured ADR template" $?
done

# --- A skill that allocates an ADR number from the index writes the new row back ---
# ground-decide-verify.md § ADR capture reads the index for "the next number"; an ADR recorded only elsewhere lets run #2 (or the
# second ADR in one run) reuse the number. The match is the fix's own phrase; rephrasing the
# instruction means keeping a write-the-row clause and updating this string.
# handoff is exempt: its Step 2 requires new records to be "listed in" the index.

grep -qF "new ADR's row" "$GDV"
record "ground-decide-verify.md writes the new ADR's row back to the decisions index" $?

# --- `runner` is nullable, so every "prefixed with `runner`" carries "if set" ---
# debug shipped the only unqualified copy; the qualifier is what tells the agent a null runner
# prefixes nothing (rather than prefixing the literal word "null").

for runtime_md in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md; do
	runtime_name=${runtime_md#"$SKILLS"/}
	# No occurrence → skip: recording a pass here is vacuous, and worse, a skill that LOSES
	# the instruction would read as fixed. Presence is asserted below for the skills that must
	# carry it.
	grep -q 'prefixed with `runner`' "$runtime_md" 2>/dev/null || continue
	grep -n 'prefixed with `runner`' "$runtime_md" | grep -qv 'if set'
	bare=$?   # 0 = an unqualified copy exists
	[ "$bare" -ne 0 ]
	record "$runtime_name qualifies every \`runner\` prefix with 'if set'" $?
done

for skill in debug ground-decide-verify lead; do
	grep -q 'prefixed with `runner`' "$(procedure_file "$skill")"
	record "$skill states the runner-prefix instruction" $?
done

# --- Every skill whose definition of done runs `commands.check` also consults `commands.test` ---
# debug ran check only, so a project's recorded test command guarded every workflow except the one
# whose subject is a regression. commit is exempt: it runs no check.
# The null clause of § Done names commands.test outside the run instruction, so for that file the
# run instruction in § Done is the match.

for skill in ground-decide-verify debug lead; do
	if [ "$(procedure_file "$skill")" = "$GDV" ]; then
		awk '/^## Done$/{on=1; next} /^## /{on=0} on' "$GDV" | grep -qF 'run `commands.test`'
	else
		grep -qF 'commands.test' "$(procedure_file "$skill")"
	fi
	record "$skill consults commands.test alongside commands.check" $?
done

# --- `lead`'s report demands a REASON on every inlined item, not just the label ---
# Reported from a live run: the lead inlined work that was already fully specified, because Step 4's
# inline row was self-graded against a cost it could always claim. The Step 6 field is that clause's
# enforcement — writing the reason at report time is what makes the rationalization visible at
# decision time (CONTRIBUTING, "Why tiering waits for spec-freeze, and why inline needs a failed attempt"). A later edit
# tidying the template back to a bare `inline` silently removes the accountability and leaves the
# Step 4 wording looking intact, which is exactly what this catches. The placeholder brace is the
# match, so rewording the reason itself is free.

grep -qF 'inline: {' "$SKILLS/lead/SKILL.md"
record "lead's report carries a reason on each inlined item" $?

# --- Stop-without-config is the default, and the exception list is closed ---
# commit, handoff, plan, finalize-plan, review, lead, help and personal-setup are the documented exceptions (CONTRIBUTING
# "Adding a new skill"); each must state the exception in its own prose, and every other skill must point at init.
# Another exception (or a lost redirect) fails here until both this list and CONTRIBUTING name it.
# init is the bootstrap itself and is skipped. Every exception but commit (which skips steps instead)
# carries one sentence verbatim, compared with line wrapping flattened: it is the block RUNTIME-PROSE
# rule 7 allows to be shared, so the prose ratchet's shared-run counts for those files were raised by
# hand for it.

# plan and finalize-plan also share the pointer sentence: both send a null docs.tasks to update, which
# refuses a project with no config.
no_config_pointers='With no config, replace each `/pdex:update` pointer in this skill and its references, with its reason, by one line: `/pdex:init` records {the field it names}.'
no_config_rule='`scope: none` is **not** a stopping condition here: say in one line that the project has no config, and treat every field as `null`.'
for skill_dir in "$SKILLS"/*/; do
	skill=$(basename "$skill_dir")
	case "$skill" in
		init) continue ;;
		commit)
			grep -q 'is \*\*not\*\* a stopping condition' "$skill_dir/SKILL.md"
			record "$skill states its no-config exception explicitly" $?
			;;
		personal-setup)
			# It never reads the config, so "treat every field as null" would be a lie; it states the absence instead.
			grep -q 'no project config' "$skill_dir/SKILL.md"
			record "$skill states that it reads no project config" $?
			! tr '\n' ' ' < "$skill_dir/SKILL.md" | tr -s ' ' | grep -qF "$no_config_rule"
			record "$skill does not carry the no-config sentence it has no fields for" $?
			;;
		handoff|plan|finalize-plan|review|lead|help)
			tr '\n' ' ' < "$skill_dir/SKILL.md" | tr -s ' ' | grep -qF "$no_config_rule"
			record "$skill states the shared no-config exception verbatim" $?
			case "$skill" in plan|finalize-plan)
				tr '\n' ' ' < "$skill_dir/SKILL.md" | tr -s ' ' | grep -qF "$no_config_pointers"
				record "$skill reads its update pointers as init without a config, verbatim" $?
				;;
			esac
			;;
		*)
			grep -q '/pdex:init' "$skill_dir/SKILL.md"
			record "$skill redirects to init when the config is missing" $?
			;;
	esac
done

# --- Every skill description carries a TRIGGER line ---
# The TRIGGER/DO-NOT-TRIGGER lines are the only thing separating this plugin's overlapping skills at
# selection time; a description without one competes on vibes.

for skill_dir in "$SKILLS"/*/; do
	skill=$(basename "$skill_dir")
	# "DO NOT TRIGGER when" contains the substring "TRIGGER when", so the positive line must
	# be found on a line that is not the exclusion.
	grep 'TRIGGER when' "$skill_dir/SKILL.md" | grep -qv 'DO NOT TRIGGER'
	record "$skill's description carries a TRIGGER line of its own" $?
done

# --- Reviewer agents: uniform frontmatter, rules-file note under ## Scope, none unreachable ---
# The forward direction (a pack routing to a missing agent) is asserted earlier; this is the rest
# of the agent contract from CONTRIBUTING "Adding a new stack pack" step 2, plus the reverse
# reachability check (an agent file no pack routes to ships as dead weight).

routed_agents=$(grep -hoE 'reviewer-[a-z0-9-]+' "$SKILLS"/init/stacks/*.md | sort -u)
for agent_file in "$PLUGIN"/agents/reviewer-*.md; do
	agent=$(basename "$agent_file" .md)

	grep -q '^model: sonnet$' "$agent_file"
	record "$agent declares model: sonnet" $?

	grep -q '^tools: \[Read, Grep, Glob, Bash\]$' "$agent_file"
	record "$agent declares the read-only tool set" $?

	scope_line=$(grep -n '^## Scope' "$agent_file" | head -1 | cut -d: -f1)
	rules_line=$(grep -n '\.claude/rules/' "$agent_file" | head -1 | cut -d: -f1)
	[ -n "$scope_line" ] && [ -n "$rules_line" ] && [ "$rules_line" -gt "$scope_line" ]
	record "$agent's rules-file note sits under its ## Scope heading" $? \
		"scope at line ${scope_line:-none}, rules mention at line ${rules_line:-none}"

	printf '%s\n' "$routed_agents" | grep -qx "$agent"
	record "$agent is routed to by at least one stack pack" $?

	# The read-only sentence is pinned once per agent in the finding-format block above.
done

# --- A rendered rule file's path comes from the lookup, never from a file name in prose ---
# In personal scope a rule file is `<stack>.local.md`, so a reader that names `<stack>.md` misses it.
# The flagged shape is `.claude/rules/` followed by a character a file name or a name template starts
# with (a letter, digit, underscore, `*`, `<` or `{`); the bare folder before a backtick, a space or
# a sentence's full stop passes. init and update write the rule files and are outside this rule.
rule_name_re='\.claude/rules/[A-Za-z0-9_*<{]'
rule_named=$(
	for f in "$PLUGIN"/agents/*.md "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md; do
		case "$f" in ("$SKILLS"/init/* | "$SKILLS"/update/*) continue ;; esac
		[ -f "$f" ] && grep -nE "$rule_name_re" "$f" | sed "s#^#${f#"$PLUGIN"/}:#"
	done
)
[ -z "$rule_named" ]
record "no agent, and no skill or reference outside init and update, names a file under .claude/rules/" $? \
	"$rule_named"

grep -qF 'Rule file: {path}' "$SKILLS/review/SKILL.md"
record "review/SKILL.md briefs each reviewer with a Rule file: {path} line" $?
grep -qF -- '--path rule' "$SKILLS/review/SKILL.md"
record "review/SKILL.md looks each stack's rule file up with --path rule" $?
grep -qF -- '--path rule' "$SKILLS/debug/SKILL.md"
record "debug/SKILL.md looks each stack's rule file up with --path rule" $?

# Each reviewer reads the rule file its brief names, else lists the folder: Grep does not list a
# gitignored file, and a personal-scope rule file is gitignored. The paragraph is one text in all nine.
agent_rule_para='Read each file a `Rule file:` line of your brief names. With none named, list `.claude/rules/` with Glob or `ls`, never with Grep. Of the listed files, read each whose name begins with a stack name this file gives, then a dot: `<stack>.` matches every rule file of that stack, in either scope.'
for agent in api auth database design django e2e react svelte zero; do
	agent_file="$PLUGIN/agents/reviewer-$agent.md"
	got=$(prose_para "$agent_file" 'line of your brief names')
	[ "$got" = "$agent_rule_para" ]
	record "reviewer-$agent carries the rule-file paragraph word for word" $? "got: ${got:-none}"
	# A unit is a paragraph or a list item; none but the paragraph above pairs a rule file with Grep.
	grep_units=$(awk -v keep="$agent_rule_para" '
		function flush() { u = unit; gsub(/[[:space:]]+/, " ", u); sub(/^ /, "", u); sub(/ $/, "", u)
			if (u != keep && (index(u, "rule file") || index(u, ".claude/rules")) && u ~ /[Gg]rep/) print u
			unit = "" }
		/^[[:space:]]*$/ { flush(); next }
		/^[[:space:]]*- / { flush() }
		{ unit = unit " " $0 }
		END { flush() }' "$agent_file")
	[ -z "$grep_units" ]
	record "reviewer-$agent tells no reviewer to find a rule file with Grep" $? "$grep_units"
done

# --- A pack and its reviewer agent agree: every file has a reviewer, a documented exception passes ---
# md_section <file> <heading line> — the section under that heading, flattened to one line.
md_section() { awk -v h="$2" '$0 == h { on = 1; next } /^## / { on = 0 } on' "$1" | flat; }
# md_items <file> <phrase> — each paragraph or list item holding the phrase, one per line.
md_items() {
	awk -v p="$2" '
		function flush() { u = unit; gsub(/[[:space:]]+/, " ", u); if (index(u, p)) print u; unit = "" }
		/^[[:space:]]*$/ { flush(); next }
		/^[[:space:]]*- / { flush() }
		{ unit = unit " " $0 }
		END { flush() }' "$1"
}

# review drops a file a rule file puts out of review scope, so such a note on migrations leaves
# them with no reviewer at all.
! grep -qi 'out of review scope' "$STACKS/django.md" &&
	md_section "$STACKS/django.md" '## Migrations' | grep -q 'reviewer-database'
record "django.md puts no file out of review scope, and its Migrations section names reviewer-database" $?
md_section "$PLUGIN/agents/reviewer-database.md" '## Scope' | grep -q 'Django migration' &&
	grep -q 'dropping migrations' "$PLUGIN/agents/reviewer-django.md"
record "reviewer-database's Scope takes Django migrations, and reviewer-django still drops them" $?

samesite_items=$(md_items "$PLUGIN/agents/reviewer-auth.md" 'sameSite')
samesite_bad=$(printf '%s\n' "$samesite_items" | grep -v "'none'.*Secure.*rule file records")
[ "$(printf '%s\n' "$samesite_items" | grep -c .)" -ge 2 ] && [ -z "$samesite_bad" ]
record "each sameSite item of reviewer-auth accepts 'none' with Secure that the auth rule file records" $? \
	"$samesite_bad"

e2e_skip=$(md_section "$STACKS/e2e.md" '## When a feature has no UI yet')
e2e_item=$(md_items "$PLUGIN/agents/reviewer-e2e.md" "UI doesn't exist yet")
skip_reason_only() { printf '%s\n' "$1" | grep -q "skip call's reason" && ! printf '%s\n' "$1" | grep -qiw 'note'; }
skip_reason_only "$e2e_skip"
record "e2e.md puts a skipped scenario's bug reference in the skip call's reason, not a note" $? "$e2e_skip"
skip_reason_only "$e2e_item"
record "reviewer-e2e asks for the bug reference in the skip call's reason, not a note" $? "$e2e_item"

md_section "$PLUGIN/agents/reviewer-design.md" '## Process' | grep -q 'inline style props' &&
	md_section "$PLUGIN/agents/reviewer-design.md" '## Process' | grep -q 'CSS-in-JS'
record "reviewer-design's Process reviews inline style props and CSS-in-JS" $?

# --- Pointing at `update` to fill a `null` field must also say to name it ---
# A `null` is a recorded answer: Step 2 never raises it and Step 4 never re-asks it, so "run
# /pdex:update" on its own lands the user on a question-free run with the field still
# `null` — and the advising skill asks again next run, the same loop one level out. Only Step 5
# ("a field they name") reaches it. `handoff` Step 2 says this; `plan` Step 0 didn't, which is the
# second instance of the class and why it's an assertion rather than a second fix. `init` and
# `update` are exempt: they document the mechanism rather than advising a user from inside it.

# Matched per PARAGRAPH, not per line. A line-scoped version of this check went green again the
# moment the sentence was reflowed across the repo's ~100-column wrap — the defect re-enters with no
# edit to the prose at all. A paragraph is the smallest unit reflow can't split, and it also removes
# the ordering bug a forward-only window had: a naming clause placed *before* the invocation used to
# fail correct prose. Still tight enough that a bare mention of `update` (review's "refreshed by")
# doesn't match: the verb must share the paragraph.
#
# THIS IS A PHRASE FILTER, SO IT IS A FLOOR, NOT A PROOF. The verb list is a whitelist of current
# wording — "will fill this in later" carries the same defect and would not be examined at all. It
# catches the phrasings this repo actually uses and the regressions that re-introduce them; it cannot
# catch a paraphrase nobody has written yet. The `nam` test is anchored to a word boundary on purpose:
# unanchored, `filename` satisfied it, and `filename` is a live word here (invariant #2 is about
# filename fields), so the check passed prose with no naming clause at all.
#
# `init`/`update` are skipped for a blunter reason than "they document the mechanism": `init`'s own
# configVersion prose ("a config that predates 0.6 … `/pdex:update` set it") trips the phrase
# filter. The cost is that a genuine nameless advisory added to either file is invisible here.

nameless=""
for skill_dir in "$SKILLS"/*/; do
	skill=$(basename "$skill_dir")
	case "$skill" in init|update) continue ;; esac

	para_no=0
	while IFS= read -r para; do
		para_no=$((para_no + 1))
		printf '%s' "$para" | grep -qE '/pdex:update' || continue
		printf '%s' "$para" | grep -qE 'can set|sets? it|set one|set it up|records? it|fills? (it|this) in' || continue
		printf '%s' "$para" | grep -qiE '(^|[^[:alpha:]])nam(e|es|ing)' \
			|| nameless="$nameless $skill:para-$para_no"
	done <<EOF
$(awk 'BEGIN { RS = ""; ORS = "\n" } { gsub(/\n/, " "); print }' "$skill_dir/SKILL.md")
EOF
done
[ -z "$nameless" ]
record "a skill sending the user to update for a null field says to name it" $? \
	"no 'name the field' in the same paragraph at:$nameless"

# --- A skill ADDING a sequence-file entry says where it goes ---
# In the multi-section shape the sequence file's order of first mention IS the enumeration order and
# the frontier `count-tasks.sh` reports, so where a new entry lands decides which section a session
# works next. A skill that writes one without saying where can put a just-planned section ahead of
# the one in progress, and nothing in the report shows the frontier moved. Only paragraphs that ADD
# an entry are examined: a tick (lead's task-ledger.md) and `finalize-plan` Step 8 rewrite entries in place, where
# position is already fixed.
#
# Paragraph-scoped for the same reason as the naming check above: a line window goes green the moment
# the sentence is reflowed. THIS IS A PHRASE FILTER, SO IT IS A FLOOR, NOT A PROOF — it catches the
# wording this repo uses, not a paraphrase nobody has written yet.

positionless=""
for skill_dir in "$SKILLS"/*/; do
	skill=$(basename "$skill_dir")

	para_no=0
	while IFS= read -r para; do
		para_no=$((para_no + 1))
		printf '%s' "$para" | grep -qF 'docs.tasksSequenceFile' || continue
		printf '%s' "$para" | grep -qE 'the new section|a new section|new entry' || continue
		printf '%s' "$para" | grep -qiE 'after the sections|order of first mention|first mention is the order|append|ahead of them' \
			|| positionless="$positionless $skill:para-$para_no"
	done <<EOF
$(awk 'BEGIN { RS = ""; ORS = "\n" } { gsub(/\n/, " "); print }' "$skill_dir/SKILL.md")
EOF
done
[ -z "$positionless" ]
record "a skill adding a sequence-file entry says where in the file it goes" $? \
	"no position clause in the same paragraph at:$positionless"

# --- Ledger order is position, never a number ---
# `count-tasks.sh` orders sections by position and never reads a list number, so a runtime file that
# says "lowest-numbered" sends its reader to the wrong section once a list is reordered.
# A phrase ban, so a floor: it holds the wording this repo once shipped, not every paraphrase.

numbered_order=""
for runtime_file in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md "$STACKS"/*.md "$SLOTS"/*.md \
	"$PLUGIN"/agents/*.md; do
	[ -f "$runtime_file" ] || continue
	hits=$(grep -n 'lowest-numbered' "$runtime_file")
	[ -n "$hits" ] && numbered_order="$numbered_order ${runtime_file#"$PLUGIN"/}:${hits%%:*}"
done
[ -z "$numbered_order" ]
record "no runtime file orders the ledger by number ('lowest-numbered')" $? \
	"found at:$numbered_order"

# A task named by its place ("the first box", a file:line) points elsewhere once the ledger moves,
# so plan's report names each startable task by its text.
ready_line=$(awk '/^Ready to start:/ { grab = 1 } grab { printf "%s ", $0 } grab && /\}$/ { exit }' \
	"$SKILLS/plan/SKILL.md")
case "$ready_line" in *'named by its text, never by its position'*) true ;; *) false ;; esac
record "plan's Ready to start line names each task by its text, never by its position" $? \
	"got: $ready_line"

# --- The disposable handoff brief is never staged ---
# `handoff` writes a root HANDOFF-*.md and tells the *reader of the brief* not to commit it, which
# binds the wrong agent: staging happens in `commit`, whose rule is "stage everything belonging to
# this change" with a never-stage list. Both halves have to name the file, or the protection lives
# only in the document it is protecting.

grep -qF 'HANDOFF-' "$SKILLS/commit/SKILL.md" && grep -qF 'HANDOFF-' "$SKILLS/handoff/SKILL.md"
record "commit's never-stage list covers the brief handoff writes" $?

# handoff's counter exits with no task list to read each need a row: 3 (no config) and 5 (a missing
# plan store, which /pdex:update creates).
handoff_step1=$(awk '/^## Step 1:/{on=1; next} /^## /{on=0} on' "$SKILLS/handoff/SKILL.md")
printf '%s\n' "$handoff_step1" | awk -F'|' '/^ *\|/ && $2 ~ /(^|[^0-9])3([^0-9]|$)/ { f = 1 } END { exit !f }' \
	&& printf '%s\n' "$handoff_step1" \
		| awk -F'|' '/^ *\|/ && $2 ~ /(^|[^0-9])5([^0-9]|$)/ && /\/pdex:update/ { f = 1 } END { exit !f }'
record "handoff Step 1 has exit rows for 3 and for 5, and the 5 row names /pdex:update" $?
printf '%s\n' "$handoff_step1" | awk -F'|' '/^ *\|/ && $2 ~ /(^|[^0-9])1([^0-9]|$)/ && $2 ~ /(^|[^0-9])2([^0-9]|$)/ { f = 1 } END { exit !f }'
record "handoff Step 1 has a row for the counter's exits 1 and 2" $?

# A config jq cannot parse still prints a config: line, so Step 0 needs its own rule; it keys on the
# lookup's own stderr text, which resolve-config.sh must still print.
handoff_step0=$(awk '/^## Step 0:/{on=1; next} /^## /{on=0} on' "$SKILLS/handoff/SKILL.md" | flat)
grep -qF 'jq cannot parse' "$SKILLS/init/scripts/resolve-config.sh"
lookup_says=$?
case "$handoff_step0" in
	*'jq cannot parse'*'`null`'*'whole list'*) [ "$lookup_says" -eq 0 ] ;;
	*) false ;;
esac
record "handoff Step 0 names the lookup's parse failure, reads every field as null and keeps the session's findings" $?

# --- No runtime prose enumerates the plugin's skills by name ---
# A sentence that states a property of the skills and then lists them is correct until the next skill
# ships, at which point it is silently wrong and nothing in any project contradicts it. Four sites had
# already drifted this way (init's read-only roster, config-schema's checkbox-marker roster, commit's
# executor roster, and the CLAUDE.md template's reference list) and each cost an edit — or a defect —
# per skill added. Three of them said nothing the surrounding rule didn't already say, so the fix is
# to name the RULE, not the roster. The fourth is user-facing — a project's CLAUDE.md lists the
# commands it can invoke — so it became a `{skills}` token the renderer derives by listing skills/ and commands/,
# which is why this check has no exemptions at all rather than one.
#
# An enumeration that is closed by an invariant (the three state writers) is legitimate — write it
# without a backticked comma-list, the way init's own writers sentence does. Scoped to what a run
# actually loads: SKILL.md bodies, references/, slots/, packs.

skill_alt=""
for skill_dir in "$SKILLS"/*/; do
	skill_alt="$skill_alt|$(basename "$skill_dir")"
done
skill_alt=${skill_alt#|}

# THIS IS A SHAPE FILTER, SO IT IS A FLOOR, NOT A PROOF — the same caveat the null-field check
# carries. It recognizes the inline delimited list, in the two registers this repo writes rosters in:
# bare names and `/pdex:` command forms, separated by a comma, semicolon, slash, "and" or
# "or". A roster rewritten as a bullet list or a markdown table escapes it, and no regex over prose
# will fix that; the ban is here to stop the sentence form from coming back, not to prove none exists.
#
# Whitespace is SQUEEZED, not just newline-joined. A roster that wraps onto an indented continuation
# line joins as "`debug`,   `iterate`", and a pattern demanding one space reports green on the exact
# string it bans — which is what happened: this check shipped passing while config-schema.md carried
# the executor roster it was written for.
roster_hits=""
for prose_file in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md "$SLOTS"/*.md "$STACKS"/*.md \
	"$PLUGIN"/agents/*.md; do
	[ -f "$prose_file" ] || continue
	prose_name=$(basename "$prose_file")
	hit=$(awk 'BEGIN { RS = ""; ORS = "\n" } { gsub(/[[:space:]]+/, " "); print }' "$prose_file" \
		| grep -oE "\`(/pdex:)?($skill_alt)\`[,;/]* *(or |and )?\`(/pdex:)?($skill_alt)\`[,;/]* *(or |and )?\`(/pdex:)?($skill_alt)\`" \
		| head -1)
	[ -n "$hit" ] && roster_hits="$roster_hits $prose_name:$hit"
done
[ -z "$roster_hits" ]
record "no runtime prose enumerates the shipped skills by name" $? \
	"name the rule, not the roster:$roster_hits"

# Non-vacuity: the alternation is built from the skills directory, and an empty one would make the
# grep above match nothing forever while reporting green.
alt_count=$(printf '%s\n' "$skill_alt" | tr '|' '\n' | grep -c '')
[ "$alt_count" -ge 10 ]
record "…and that check was built from a populated skill list" $? "names in the alternation=$alt_count"

# --- The Step 0.5 slot include is one block, copied verbatim into every consuming skill ---
# It is unconditional instruction, so it cannot move to references/ (loading a step spine on demand
# is the reliability regression CONTRIBUTING's anti-split rule names) and it cannot be a script. That
# leaves detection: the copies must be identical apart from the config key each looks up. Only the
# recognized-version line was compared before, so the additive-only sentence, the never-hard-fail
# branch and the injection-point instruction could each drift in one copy alone.

s05_ref=""
s05_drift=""
for slot_consumer in $(sed -n 's/^consumingSkill: *//p' "$SLOTS"/*.md | sort -u); do
	block=$(awk '/^## Step 0.5/ { grab = 1 } grab { print; if (/note it in output\./) exit }' \
		"$SKILLS/$slot_consumer/SKILL.md" | sed "s/extensions\.skills\.$slot_consumer/extensions.skills.<SKILL>/")
	if [ -z "$block" ]; then
		s05_drift="$s05_drift $slot_consumer(no-block)"
	elif [ -z "$s05_ref" ]; then
		s05_ref=$block
	elif [ "$block" != "$s05_ref" ]; then
		s05_drift="$s05_drift $slot_consumer(differs)"
	fi
done
[ -n "$s05_ref" ] && [ -z "$s05_drift" ]
record "every consuming skill's Step 0.5 block is the same block" $? "drift:$s05_drift"

# --- finalize-plan defers to plan's compartment-spec fields rather than renaming them ---
# The two skills write the same task specs, so a second field vocabulary in the finalizer is the
# anti-drift invariant's exact failure: a session grounds itself in whichever one it meets, and
# nothing says which is current. The citation itself is resolved by the step/phase check above.

grep -qF '`plan` Phase 4' "$SKILLS/finalize-plan/SKILL.md"
record "finalize-plan defers to plan's compartment-spec field set instead of a second copy" $?

# --- Its three degradable steps each report a count, or they didn't run ---
# Re-verifying citations, discovering reusables and auditing the spec each have a cheap version that
# produces a document which reads finished: spot-check a few, write "remember to reuse things", skim
# for typos. The counts in the report are what makes the cheap version visible, so the report fields
# are asserted the way `lead`'s inline reason is — a later tidy-up that drops one leaves the step
# prose looking intact.

for field in 'Citations:' 'Reusables pinned:' 'Spec defects:' 'Questions:'; do
	grep -qF "$field" "$SKILLS/finalize-plan/SKILL.md"
	record "finalize-plan's report carries its $field count" $?
done

# --- The sources-of-truth rule is one file, its readers point at it, and the stamp reads its table ---
# Spiked 2026-09-27 against the F-002 incident (18 owner questions, 10 of them settled by a source or
# an engineer's call): the question order and the answer routing are what moved the runs, so the rule
# has two readers and must not grow a second copy. The stamp's refusal is only as good as the heading
# and the status word the reference tells the agent to write, so the pair is pinned here.

SOT="$SKILLS/finalize-plan/references/sources-of-truth.md"
grep -qF 'references/sources-of-truth.md' "$SKILLS/finalize-plan/SKILL.md"
record "finalize-plan points at references/sources-of-truth.md" $?
# lead reaches it through ground-decide-verify.md § Decision points.
grep -qF '`../../finalize-plan/references/sources-of-truth.md`' "$GDV"
record "ground-decide-verify.md points at finalize-plan's sources-of-truth reference" $?
sot_copies=""
for f in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md; do
	[ "$f" = "$SOT" ] && continue
	grep -qF 'one question per `AskUserQuestion` call' "$f" && sot_copies="$sot_copies $f"
	grep -qF 'batch related questions' "$f" && sot_copies="$sot_copies $f"
done
[ -z "$sot_copies" ]
record "the one-question-per-call rule lives only in the sources-of-truth reference" $? "restated in:$sot_copies"
STAMP="$SKILLS/finalize-plan/scripts/finalize-stamp.sh"
grep -qF '## Owner questions' "$SOT" && grep -qF '== "owner questions"' "$STAMP"
record "the reference and finalize-stamp.sh name the same Owner questions heading" $?
# The gate fails closed, so the parity is on the closed values: each one the reference's table
# writes is one the script accepts, and `open` is not.
sot_closed_ok=0
for st in settled engineer answered; do
	grep -qF "| $st |" "$SOT" && grep -qF "st != \"$st\"" "$STAMP" || sot_closed_ok=1
done
grep -qF '| open |' "$SOT" && ! grep -qF 'st != "open"' "$STAMP" || sot_closed_ok=1
[ "$sot_closed_ok" -eq 0 ]
record "the reference's closed statuses are exactly the ones finalize-stamp.sh stamps on" $?

# Three states the review of that change traced (workspace-review 2026-09-27):
# - finalize-plan Step 2.5 reads under docs.features and docs.decisions, so it must say what a null
#   field means, or a run builds a path from null.
# - A plan stamped before the block existed is fresh and carries no Sources of truth, so the task
#   ledger's grounding must still read what the plan links, not only what the block names.
# - ground-decide-verify.md § ADR capture files every interviewed decision as an ADR. Pointing it at
#   the reference's "Where an answer goes" too would give it two records for one answer, and that
#   routing was spiked in finalize-plan only.
step25=$(awk '/^## Step 2\.5:/{on=1; next} /^## /{on=0} on' "$SKILLS/finalize-plan/SKILL.md")
printf '%s\n' "$step25" | grep -q 'docs\.features' && printf '%s\n' "$step25" | grep -q '`null`'
record "finalize-plan Step 2.5 names the null docs.features branch" $?
it_ground=$(grep -B1 -F 'Sources of truth' "$TASK_LEDGER")
printf '%s\n' "$it_ground" | grep -q 'links'
record "task-ledger.md grounds in what the plan links as well as what its Sources of truth names" $?
grep -qF 'Before a question reaches the owner' "$GDV" \
	&& ! grep -qF 'Where an answer goes' "$GDV" "$TASK_LEDGER" "$SKILLS/lead/SKILL.md"
record "lead takes the reference's question order but not its answer routing" $?
# An engineer's call written into the task edits a finalized plan: its stamp goes stale, and Step 1's
# gate stops the next task once `material` judges the edit. So the call goes to the executing skill's
# report.
sot_order=$(awk '/^## Before a question reaches the owner/{on=1; next} /^## /{on=0} on' "$SOT" | tr '\n' ' ')
case "$sot_order" in *'written into the task with its reason. An executing skill reports it instead.'*) true ;; *) false ;; esac
record "the question order sends an executing skill's engineer calls to its report, not the plan" $?
# "Where an answer goes" writes to the plan's Decision log when there is no stories document, so
# "Already answered" has to search it, or a recorded answer is asked again.
case "$sot_order" in *"Already answered"*"Decision log"*"**Ask.**"*) true ;; *) false ;; esac
record "Already answered searches the Decision log that answers are written to" $?
# An unsettled product decision sent to the Assumptions table never reached the stamp gate.
awk '/^## Step 5:/{on=1; next} /^## /{on=0} on' "$SKILLS/finalize-plan/SKILL.md" | tr '\n' ' ' \
	| grep -q "owner's call.*## Owner questions"
record "finalize-plan Step 5 routes an unsettled owner's call to ## Owner questions" $?
# Exit 7 from a validator withholds every verdict, exit 6 is a bad pack or classifier answer, and
# exit 8 is a config `classifier` that names no adapter. The document's author can fix none of them;
# under the generic "fix and re-run" row a pass runs the validator again and again. One reference,
# review/references/validator-exits.md, holds the rows for exits 6, 7, 8 and 9 that every caller
# shares, and each section that runs a validator points to it there. The dev-only workspace-review
# ships nothing a project loads, so it keeps the 6 and 7 rules inline.
VEXITS="$SKILLS/review/references/validator-exits.md"
[ -f "$VEXITS" ] && [ "$(reference_cap review/validator-exits.md)" -gt 0 ]
record "review/references/validator-exits.md exists and has a word cap" $?
ve_row() {
	grep -E "^\|[[:space:]]*$1[[:space:]]*\|" "$VEXITS" 2>/dev/null
}
ve_row 6 | grep -qE '[Nn]ever run [a-z ]{0,20} again in this pass[^|]{0,250}message[^|]{0,80}defect'
record "validator-exits.md's exit 6 row never re-runs and gives the owner the message as a defect" $?
ve_row 7 | grep -qE '[Nn]ever run [a-z ]{0,20} again in this pass[^|]{0,250}--no-cache'
record "validator-exits.md's exit 7 row never re-runs and names --no-cache" $?
ve_row 8 | grep -qE '[Nn]ever run [a-z ]{0,20} again in this pass' \
	&& ve_row 8 | grep -qF "never change the config's \`classifier\` value" \
	&& ! ve_row 8 | grep -qiF 'never edit the config' \
	&& ve_row 8 | grep -qF "tell the owner to fix the config's \`classifier\` value"
record "validator-exits.md's exit 8 row never re-runs, never changes the config's classifier (a skill that writes the config still writes its other fields), and has the owner fix it" $?
# update writes the config at Step 6, reports at Step 3, and judges a pack's hunks by the restatement
# rows; a check that printed no rows has no row to call gained.
update_vex=$(grep -A4 'When it exits 6, 7, 8 or 9, follow `../review/references/validator-exits.md`' "$SKILLS/update/SKILL.md")
printf '%s\n' "$update_vex" | tr '\n' ' ' | grep -qE "in +Step 3's report" \
	&& grep -qE 'every hunk$' "$SKILLS/update/SKILL.md" && grep -qF 'of an `unverified` check.' "$SKILLS/update/SKILL.md"
record "update's restatement run names where an unverified check goes (Step 3's report) and counts its every hunk as gained" $?
for ve_exit in 6 7 8; do
	ve_row "$ve_exit" | grep -qF 'not done' && ve_row "$ve_exit" | grep -qF '`unverified`'
	record "validator-exits.md's exit $ve_exit row reports the check not done, as unverified" $?
done
ve_row 9 | grep -qF '`agent-judge.md`' \
	&& ve_row 9 | grep -qF '`KEY REJECTED:`' && ve_row 9 | grep -qF '`CLASSIFIER UNREACHABLE:`'
record "validator-exits.md's exit 9 row follows agent-judge.md and relays a key-failure line" $?
ve_row 9 | grep -qF "as printed on one line after the skill's report block"
record "validator-exits.md's exit 9 row puts the key-failure line after the skill's report block" $?
contributing_validators=$(awk '$0 == "## The validators" { grab = 1; next } grab && /^## / { exit } grab { print }' "$ROOT/CONTRIBUTING.md")
printf '%s' "$contributing_validators" | grep -qF 'KEY REJECTED:' \
	&& printf '%s' "$contributing_validators" | grep -qF 'CLASSIFIER UNREACHABLE:' \
	&& printf '%s' "$contributing_validators" | grep -qF 'exit 8'
record "CONTRIBUTING's validators section names the key-failure lines and exit 8" $?
ve_labels=$(grep '^export const FAILURE_LABELS' "$PLUGIN/tools/validate/jev.ts" | grep -oE '"[A-Z][A-Z ]*"' | tr -d '"')
ve_missing=$(printf '%s\n' "$ve_labels" | while IFS= read -r ve_label; do
	ve_row 9 | grep -qF "\`$ve_label:\`" || echo "validator-exits.md row 9: $ve_label"
	printf '%s' "$contributing_validators" | grep -qF "\`$ve_label: …\`" || echo "CONTRIBUTING.md: $ve_label"
	grep -qE "^    $ve_label: <" "$PLUGIN/tools/validate/cli.ts" || echo "--help: $ve_label"
done)
[ "$(printf '%s\n' "$ve_labels" | grep -c .)" -ge 3 ] && [ -z "$ve_missing" ]
record "every failure label in jev.ts's FAILURE_LABELS is quoted in validator-exits.md's exit 9 row, CONTRIBUTING's validators section and --help" $?
[ -z "$ve_missing" ] || printf '  missing: %s\n' "$ve_missing"
! grep -qE -- '--answers|run_in_background|subagent' "$VEXITS" 2>/dev/null
record "validator-exits.md restates nothing of agent-judge.md's procedure" $?
for exitrule_caller in \
	"$SKILLS/finalize-plan/SKILL.md|## Step 2:" \
	"$SKILLS/finalize-plan/SKILL.md|## Step 7:" \
	"$SKILLS/review/SKILL.md|## Step 3.5:" \
	"$SKILLS/plan/SKILL.md|## Phase 2.5:" \
	"$SKILLS/plan/references/story-interview.md|## Re-specifying shipped behavior" \
	"$SOT|## Before a question reaches the owner" \
	"$GDV|## Decision points" \
	"$TASK_LEDGER|## The stamp check" \
	"$SKILLS/update/SKILL.md|## Step 2:"; do
	exitrule_file=${exitrule_caller%%|*}
	exitrule_heading=${exitrule_caller#*|}
	exitrule_text=$(awk -v h="$exitrule_heading" 'index($0, h) == 1 {on=1; next} /^## /{on=0} on' "$exitrule_file")
	printf '%s\n' "$exitrule_text" | grep -qF 'validator-exits.md`' \
		&& ! printf '%s\n' "$exitrule_text" | grep -qF 'agent-judge.md'
	record "${exitrule_file#"$ROOT"/} $exitrule_heading points to validator-exits.md, not agent-judge.md" $?
done
ws_text=$(awk '/^## Step 6:/{on=1; next} /^## /{on=0} on' "$ROOT/.claude/skills/workspace-review/SKILL.md" \
	| tr '\n' ' ' | tr -s ' ')
printf '%s\n' "$ws_text" \
	| grep -qE '(exits (6 or )?7|exited (6 or )?7|\| *(Exit )?7 *\|)[^|]{0,200}[Nn]ever run [a-z ]{0,20} again in this pass[^|]{0,250}--no-cache'
record "workspace-review Step 6 never re-runs a validator that exits 7 and names --no-cache" $?
printf '%s\n' "$ws_text" \
	| grep -qE '(exits 6|exited 6|\| *(Exit )?6 *\|)[^|]{0,200}[Nn]ever run [a-z ]{0,20} again in this pass[^|]{0,250}message[^|]{0,80}defect'
record "workspace-review Step 6 never re-runs a validator that exits 6 and gives the owner its message as a defect" $?
# Each file that runs a validator names the reference by a path that resolves from its own folder.
ve_callers=0
ve_unpointed=""
grep -rlF 'tools/validate/cli.ts' "$SKILLS" > "$WORK/ve-callers"
while IFS= read -r ve_file; do
	ve_callers=$((ve_callers + 1))
	ve_ok=1
	for ve_path in $(grep -oE '`[^` ]*validator-exits\.md`' "$ve_file" | tr -d '`' | sort -u); do
		[ -f "$(dirname "$ve_file")/$ve_path" ] && ve_ok=0
	done
	[ "$ve_ok" -eq 0 ] || ve_unpointed="$ve_unpointed ${ve_file#"$SKILLS"/}"
done < "$WORK/ve-callers"
[ "$ve_callers" -ge 8 ] && [ -z "$ve_unpointed" ]
record "every file under skills/ that names tools/validate/cli.ts names validator-exits.md by a resolving path" $? \
	"callers=$ve_callers unpointed:$ve_unpointed"
# The callers' own "any other nonzero" lists name exit 8 beside 6 and 7: a list without it sends a
# bad config to "fix and re-run".
awk '/^## Step 3\.5:/{on=1; next} /^## /{on=0} on' "$SKILLS/review/SKILL.md" | tr '\n' ' ' | tr -s ' ' \
	| grep -qF 'nonzero other than 1, 2, 6, 7, 8 or 9'
record "review Step 3.5's fix-and-re-run sentence excludes exit 8" $?
awk '/^## Phase 2\.5:/{on=1; next} /^## /{on=0} on' "$SKILLS/plan/SKILL.md" | tr '\n' ' ' | tr -s ' ' \
	| grep -qF 'except one that exited 6, 7 or 8'
record "plan Phase 2.5 re-runs no validator that exited 6, 7 or 8" $?

# --- Every skill that judges a section complete reads its criteria too ---
# count-tasks keeps a Success criteria box out of every task count, so a skill reading only
# file_counts: would call a section complete while its done-gate is unmet. Each rule below is pinned
# in lead's task-ledger.md by its own phrase, line wrapping flattened.
for ledger_phrase in \
	'| `criteria_due:` | Verify that section'"'"'s criteria first' \
	'Without `criteria_due:` or `totals_complete: no`, say the ledger is complete' \
	'Ask the owner to perform a step you cannot' \
	'Verify each `criteria_due:` criterion the same way' \
	'Add the task spec'"'"'s `**Verification:**` commands to the gate' \
	'Keep the plan document'"'"'s start-now column or `Frontier:` line in step' \
	'| The section this run worked has no open task | Name each unmet criterion and who can meet it |' \
	'| Only blocked tasks and their dependents remain |'; do
	printf '%s' "$ledger_flat" | grep -qF "$ledger_phrase"
	record "task-ledger.md holds: $ledger_phrase" $?
done
# The end row names the section the run worked: a row for any section would end the run on a
# completed section the run never touched.
! printf '%s' "$ledger_flat" | grep -qF '| A section has no open task |'
record "task-ledger.md's end table has no row for any section with no open task" $?
# The next-task choice reads the plan, so the stamp check comes first: a stale plan's Consumes and
# start-now cells would choose the task before the check could stop the run.
ledger_heads=$(grep '^## ' "$TASK_LEDGER" | tr '\n' '|')
case "$ledger_heads" in *'## The stamp check|'*'## Choosing the task|'*) true ;; *) false ;; esac
record "task-ledger.md checks the stamp before it chooses the task" $? "headings: $ledger_heads"
# handoff enumerates what is left; an unmet criterion is on criteria_open:, never on open:.
grep -qF 'criteria_open:' "$SKILLS/handoff/SKILL.md"
record "handoff lists criteria_open: lines with the open items" $?

# --- A rendered pack: one reference for a damaged plugin and for an edited copy ---
# init Step 8 cited a Step 7 merge that did not exist, so a re-init's local rules survived or not by
# the order an agent happened to list its options; and exit 5 said "fix what it names" of a template
# inside the installed plugin, which no consumer run can fix. Both rules now live in one reference.
RP_REF="$REFS/rendered-packs.md"
[ -f "$RP_REF" ]
record "init/references/rendered-packs.md exists" $?
init_step7=$(awk '/^## Step 7:/{on=1; next} /^## /{on=0} on' "$SKILLS/init/SKILL.md")
update_step2=$(awk '/^## Step 2:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md")
update_step7=$(awk '/^## Step 7:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md")
for part in init_step7 update_step2 update_step7; do
	eval "text=\$$part"
	printf '%s' "$text" | grep -qF 'skills/init/references/rendered-packs.md'
	record "$part reads rendered-packs.md" $?
done
printf '%s\n' "$init_step7" | grep -q '^| 5 or 8 |' && ! printf '%s' "$init_step7" | grep -q '5 included'
record "init Step 7 routes exits 5 and 8 to the damaged-plugin rule, not to fix-and-re-run" $?
printf '%s' "$update_step2" | grep -qE 'exits 5 or 8|^ *\| 5 or 8 \|'
record "update Step 2 handles a render that exits 5 or 8" $?
# The exits the reference calls plugin damage are the ones render-pack.sh assigns to it.
grep -q '^EX_TEMPLATE=5 ' "$SKILLS/init/scripts/render-pack.sh" && grep -q '^EX_SCHEMA=8 ' "$SKILLS/init/scripts/render-pack.sh" \
	&& grep -q '^| 5 |' "$RP_REF" && grep -q '^| 8 |' "$RP_REF"
record "rendered-packs.md's exits 5 and 8 are render-pack.sh's template and schema exits" $?
# The merge rule is stated once: in the reference, and in neither SKILL.md.
rp_copies=""
for s in init update; do
	grep -qF 'Never drop a project-only hunk silently' "$SKILLS/$s/SKILL.md" && rp_copies="$rp_copies $s"
done
grep -qF 'Never drop a project-only hunk silently' "$RP_REF" && [ -z "$rp_copies" ]
record "the merge rule lives only in rendered-packs.md" $? "restated in:$rp_copies"

# --- init and update report the enabledPlugins write the same way ---
# Both run plugin-enablement.md's item 1, which writes .claude/settings.json, so every outcome
# update's Hooks line names is one init can reach. A line saying nothing was written there is
# false on every run that enabled the plugin. Mutation-tested: the old line, an outcome init drops,
# an outcome only update gains, and a parse that reads nothing each go red.
hooks_line() { grep -m1 '^Hooks: ' "$1"; }
# The top-level alternatives of the {…} after "enabledPlugins ", one per line; a nested {key} stays.
enabled_alts() {
	awk '{
		i = index($0, "enabledPlugins {"); if (!i) exit
		s = substr($0, i + 16); d = 1; cur = ""
		for (k = 1; k <= length(s); k++) {
			ch = substr(s, k, 1)
			if (ch == "{") d++
			else if (ch == "}") { d--; if (d == 0) { print cur; exit } }
			if (d == 1 && ch == "|") { print cur; cur = "" } else cur = cur ch
		}
	}'
}
init_hooks=$(hooks_line "$SKILLS/init/SKILL.md")
update_hooks=$(hooks_line "$SKILLS/update/SKILL.md")
missing_alts=""
n_alts=0
while IFS= read -r alt; do
	[ -n "$alt" ] || continue
	n_alts=$((n_alts + 1))
	case "$init_hooks" in *"$alt"*) ;; *) missing_alts="$missing_alts [$alt]" ;; esac
done <<ALTS
$(printf '%s\n' "$update_hooks" | enabled_alts)
ALTS
[ "$n_alts" -ge 5 ] && [ -z "$missing_alts" ]
record "init's Hooks line names every enabledPlugins outcome update's does" $? "update outcomes: $n_alts; missing from init:$missing_alts"
case "$init_hooks" in *"nothing written to settings.json"*) false ;; *) true ;; esac
record "init's Hooks line never says nothing was written to settings.json" $? "$init_hooks"

# --- The `## Workflow` block: one script renders, checks and writes it ---
# The subsection is inside the block, so a subsection the template grew is a stale span.
printf '%s\n' "$wb_help" | grep -qF 'The subsection is rendered, after one blank line, only when the config'"'"'s' \
	&& printf '%s\n' "$wb_help" | grep -qF 'state: stale       the same pair; a line after the begin marker differs.'
record "workflow-block.sh --help renders the subsection inside the block and calls a line differing after the begin marker stale" $?

# Each placeholder the template holds is one the --help substitutes, and the reverse; {*} is the
# retired wording's wildcard, not a placeholder.
wb_help_tokens=$(printf '%s\n' "$wb_help" | grep -oE '\{[^}]+\}' | grep -vxF '{*}' | sort -u)
wb_tpl_tokens=$(grep -oE '\{[^}]+\}' "$WB_REF" | sort -u)
[ -n "$wb_help_tokens" ] && [ "$wb_help_tokens" = "$wb_tpl_tokens" ]
record "workflow-block.md holds exactly the placeholders workflow-block.sh --help lists" $? \
	"help: $(printf '%s' "$wb_help_tokens" | tr '\n' ' '); template: $(printf '%s' "$wb_tpl_tokens" | tr '\n' ' ')"

[ -n "$wb_marker" ] && grep -qxF '## Workflow' "$WB_REF" && grep -qxF "$wb_marker" "$WB_REF" \
	&& grep -qxF '### Picking up the next task' "$WB_REF"
record "workflow-block.md holds ## Workflow, the --help's subsection marker and ### Picking up the next task as whole lines" $? \
	"marker from --help: ${wb_marker:-none}"

# The block is read on every request, so its first paragraph makes the owner's request the
# condition for working the next task; matched with line wrapping flattened.
wb_flat=$(flat < "$WB_REF")
printf '%s' "$wb_flat" | grep -qF 'If a "Picking up the next task" part follows, its rules apply when you ask for the next task.'
record "workflow-block.md works the next task on the owner's request, by the next-task part's rules" $?
! printf '%s' "$wb_flat" | grep -qF 'If a "Picking up the next task" part follows, work the next task by its rules.'
record "workflow-block.md holds no sentence that works the next task unasked" $?

UPDATE="$SKILLS/update/SKILL.md"
update_step() {   # <step number> — that ## Step section of update/SKILL.md, whitespace squeezed
	awk -v h="^## Step $1:" '$0 ~ h { on = 1; next } on && /^## / { exit } on' "$UPDATE" \
		| LC_ALL=C tr '\n' ' ' | LC_ALL=C tr -s '[:space:]' ' '
}
for s in init update; do
	grep -qE 'scripts/workflow-block\.sh" apply --project-root \.' "$SKILLS/$s/SKILL.md"
	record "$s/SKILL.md runs workflow-block.sh apply" $?
	fenced_workflow=$(awk '/^[[:space:]]*(```|~~~)/ { if (!f) { f = 1; first = 1 } else f = 0; next }
		f && first { first = 0; if ($0 == "## Workflow") print NR }' "$SKILLS/$s/SKILL.md")
	[ -z "$fenced_workflow" ]
	record "$s/SKILL.md holds no fenced block that starts with ## Workflow" $? "lines: $fenced_workflow"
done
update_step 2 | grep -qF 'scripts/workflow-block.sh" check --project-root .'
record "update Step 2 runs workflow-block.sh check" $?
# apply prints a retired: line for earlier plugin wording; Step 8 of both skills relays it.
for s in init update; do
	awk '/^## Step 8:/ { on = 1; next } on && /^## / { exit } on' "$SKILLS/$s/SKILL.md" | grep -qF '`retired:`'
	record "$s Step 8 names the retired: line" $?
done

wb_opening=$(find "$SKILLS" -type f ! -path "$WB_REF" | while IFS= read -r f; do
	LC_ALL=C tr '\n' ' ' < "$f" | LC_ALL=C tr -s '[:space:]' ' ' \
		| grep -qF 'This project uses the pdex plugin.' && printf ' %s' "${f#"$SKILLS"/}"
done)
[ -z "$wb_opening" ]
record "no file under skills/ but workflow-block.md holds the template's opening sentence" $? "found in:$wb_opening"

# update looks the scope up before anything else runs.
first_script=$(grep -m1 -oE '[A-Za-z0-9_-]+\.sh"? --project-root \.' "$UPDATE")
first_any=$(grep -m1 -oE '[A-Za-z0-9_-]+\.sh' "$UPDATE")
update_step 0 | grep -qF 'scripts/resolve-config.sh" --project-root .' \
	&& [ "$first_any" = resolve-config.sh ] && [ "$first_script" = 'resolve-config.sh" --project-root .' ]
record "update Step 0 runs resolve-config.sh --project-root . before any other script" $? \
	"first script named: ${first_any:-none}"
update_step 0 | grep -qF '| A `main:` line | Say that the config is the main checkout'"'"'s, name the `main:` folder, and tell the owner to run `/pdex:update` there. Stop, writing nothing. |'
record "update Step 0 stops on a main: line" $?

update_named=$(grep -nF -e 'workflow.config' -e '.claude/rules/<stack>' "$UPDATE")
[ -z "$update_named" ]
record "update/SKILL.md names neither workflow.config nor .claude/rules/<stack>" $? "$update_named"
update_step 0 | grep -qF 'A stack'"'"'s rule file is the path `resolve-config.sh --project-root . --path rule --name <stack>` prints'
record "update Step 0 takes each stack's rule file from the lookup's --path rule, as review and debug do" $?
update_legacy=$(sed 's/legacy_policy//g' "$UPDATE" | grep -niF 'legacy')
[ -z "$update_legacy" ]
record "update/SKILL.md says legacy only inside a legacy_policy token" $? "$update_legacy"

update_step 2 | grep -qF 'scripts/personal-ignore.sh" inspect --project-root .'
record "update Step 2 runs personal-ignore.sh inspect" $?
update_step 9 | grep -qF 'scripts/personal-ignore.sh" apply --project-root .'
record "update Step 9 runs personal-ignore.sh apply" $?
update_step 9 | grep -qF '**Personal scope.** Read and write nothing in `.claude/settings.json`.'
record "update Step 9 reads and writes nothing in .claude/settings.json in personal scope" $?
update_step 2 | grep -qF '`download_reference: absent`'
record "update Step 2 calls download_reference: absent drift" $?

update_summary=$(awk '/^## Step 10:/ { on = 1; next } on && /^## / { exit }
	on && /^```/ { if (f) exit; f = 1; next } on && f' "$UPDATE")
printf '%s\n' "$update_summary" | grep -q '^Scope: ' && printf '%s\n' "$update_summary" | grep -q '^Ignore: '
record "update's summary block holds a Scope: line and an Ignore: line" $?

! grep -qxF '## Dropped sentences' "$CLAUDE_MD_REF"
record "claude-md-sections.md holds no ## Dropped sentences heading" $?
! grep -qF 'eight words' "$SCHEMA_REF"
record "config-schema.md does not say eight words" $?
for s in init update; do
	grep -q '^Rules: .*not rendered — plugin damaged' "$SKILLS/$s/SKILL.md"
	record "$s Step 10 can report a pack the damaged plugin could not render" $?
done
# A damaged-plugin stack is not drift, so Step 3's "nothing drifted" exits must still show it; a cold
# run found Step 2 saying "not drift" and "record it" at once, with Step 3 stopping on an empty list.
awk '/^## Step 3:/{on=1; next} /^## /{on=0} on' "$SKILLS/update/SKILL.md" | tr '\n' ' ' \
	| grep -q 'not rendered — plugin damaged.*every exit'
record "update Step 3 shows a damaged-plugin stack on every exit, drift or not" $?
# A stack dropped from stacks is one update never renders again once the plugin is refreshed.
grep -qF 'Leave the stack in `stacks`' "$RP_REF"
record "rendered-packs.md keeps a damaged-plugin stack in stacks" $?
grep -q '^Rules: .*|unchanged|' "$SKILLS/init/SKILL.md"
record "init Step 10 can report a re-rendered pack that did not change" $?

# --- Slots: the descriptions sit beside the config reference, and no customize skill exists ---
# A project writes its extension file and its config entry from the slot's description, by hand or
# through help, so every
# description must sit where the config reference and the consuming skills point. The four names
# are listed, not globbed: a glob over a missing folder examines nothing and passes.
[ ! -e "$SKILLS/customize" ]
record "skills/ holds no customize folder: extensions are written by hand or by help" $?
for slot_name in commit.message-convention debug.extra-domain-hints finalize-plan.reuse-inventory \
	review.additional-criteria; do
	[ -f "$SLOTS/$slot_name.md" ]
	record "init/references/slots/ holds $slot_name.md" $?
done
for skill_dir in "$SKILLS"/*/; do
	skill=$(basename "$skill_dir")
	grep -q '^## Step 0.5: Load Project Slot Extensions$' "$skill_dir/SKILL.md" 2>/dev/null || continue
	grep -qx "consumingSkill: $skill" "$SLOTS"/*.md 2>/dev/null
	record "$skill's Step 0.5 has a slot description in init/references/slots/" $?
done

# Every slots/ folder a skill, a reference, a pack or an agent names is that
# folder. A path from skills/ reads from the plugin root, any other from the naming file's folder.
slot_paths=0
slot_strays=""
for named_in in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md "$STACKS"/*.md "$PLUGIN"/agents/*.md; do
	[ -f "$named_in" ] || continue
	for slot_ref in $(grep -oE '[A-Za-z0-9_./-]*slots/' "$named_in" | sort -u); do
		slot_paths=$((slot_paths + 1))
		case "$slot_ref" in
			skills/*) slot_dir="$PLUGIN/$slot_ref" ;;
			*) slot_dir="$(dirname "$named_in")/$slot_ref" ;;
		esac
		[ "$(cd "$slot_dir" 2>/dev/null && pwd -P)" = "$(cd "$SLOTS" 2>/dev/null && pwd -P)" ] \
			|| slot_strays="$slot_strays ${named_in#"$PLUGIN"/}:$slot_ref"
	done
done
[ "$slot_paths" -ge 1 ] && [ -z "$slot_strays" ]
record "every slots/ path a shipped file names is init/references/slots/" $? \
	"paths=$slot_paths (update's stale-slot check names one) strays:$slot_strays"

# A project learns how to write an extension from the slot description and the config reference;
# a shipped file that sends it to a command for that sends it nowhere. The pattern is split so this
# file does not match itself. workflow-retired.txt is exempt: it records the sentences of earlier
# ## Workflow templates, which named the command, so that update recognises them in a project.
custom_cmd='pdex:custom''ize'
custom_hits=$(grep -rnF --exclude-dir=node_modules "$custom_cmd" "$PLUGIN" "$ROOT/README.md" \
	"$ROOT/CONTRIBUTING.md" | grep -vF "$SKILLS/init/scripts/workflow-retired.txt:")
[ -z "$custom_hits" ]
record "no file under plugins/, the root README or CONTRIBUTING names the command $custom_cmd" $? \
	"$custom_hits"
custom_hits=$(grep -rnF '`customize`' "$SKILLS" "$PLUGIN/agents" "$PLUGIN/commands" "$ROOT/README.md")
[ -z "$custom_hits" ]
record "no skill, pack, agent, command or README names a customize skill" $? "$custom_hits"

# --- No iterate or project-status skill: the task rules live in lead and the ## Workflow block ---
# A session works a plan's tasks by lead's references/task-ledger.md or by the ## Workflow block,
# and counts where a project stands with lead/scripts/count-tasks.sh. A shipped pointer to either
# skill's command or folder sends the reader nowhere. The patterns are split so this file does not
# match itself. workflow-retired.txt is exempt: it records the sentences of earlier ## Workflow
# templates, which named both commands, so that update recognises them in a project.
for gone in iterate project-status; do
	[ ! -e "$SKILLS/$gone" ]
	record "skills/ holds no $gone folder" $?
done
gone_hits=$(grep -rnE --exclude-dir=node_modules \
	'pdex:(itera''te|project-sta''tus)|skills/(itera''te|project-sta''tus)/' \
	"$PLUGIN" "$ROOT/README.md" "$ROOT/CONTRIBUTING.md" \
	| grep -vF "$SKILLS/init/scripts/workflow-retired.txt:")
[ -z "$gone_hits" ]
record "no file under plugins/, the README or CONTRIBUTING names the iterate or project-status command or folder" $? \
	"$gone_hits"
gone_hits=$(grep -rnF --exclude-dir=node_modules 'status-''report.sh' "$PLUGIN" "$ROOT/README.md" \
	"$ROOT/CONTRIBUTING.md" "$ROOT/evals/cases")
[ -z "$gone_hits" ]
record "no file under plugins/, the README, CONTRIBUTING or an eval case runs the status-report script" $? "$gone_hits"

# help writes an extension by the extensions section of config-schema.md and restates none of it, so
# the section must keep the three rules a writer in any scope needs: the stop without a config, the
# main checkout from a linked worktree, and the path lookup by scope. Matched with line wrapping
# flattened, so rewrapping is free and rewording is a deliberate edit here.
ext_section=$(awk '/^An optional top-level `extensions` key/ { grab = 1 } grab && /packDeclines/ { exit } grab { print }' \
	"$SCHEMA_REF" | tr '\n' ' ' | tr -s ' ')
printf '%s' "$ext_section" | grep -qF 'On `scope: none`, name `/pdex:init` to the owner and stop.'
record "config-schema.md's extensions section stops on scope: none" $?
printf '%s' "$ext_section" | grep -qF 'On a `main:` line, write the file and the entry in the main checkout it names.'
record "config-schema.md's extensions section writes in the main checkout a main: line names" $?
printf '%s' "$ext_section" | grep -qF 'resolve-config.sh" --project-root . --path extension --name <name>'
record "config-schema.md's extensions section looks the path up with --path extension" $?
tr '\n' ' ' < "$SKILLS/help/SKILL.md" | tr -s ' ' \
	| grep -qF 'Read the extensions section of `../init/references/config-schema.md` and follow it'
record "help reads config-schema.md's extensions section by path" $?

# --- Slots: definition shape, and the consuming skill actually wired for them ---

for slot_file in "$SLOTS"/*.md; do
	slot_name=$(basename "$slot_file" .md)

	for key in slot consumingSkill formatVersion summary; do
		grep -q "^$key:" "$slot_file"
		record "slot $slot_name declares $key" $?
	done

	for section in "Contract" "Injection point" "Template" "Example"; do
		grep -q "^## $section$" "$slot_file"
		record "slot $slot_name has a '## $section' section" $?
	done

	consuming=$(sed -n 's/^consumingSkill: *//p' "$slot_file" | head -1)
	slot_id=$(sed -n 's/^slot: *//p' "$slot_file" | head -1)
	# A key present with an empty value slips past the frontmatter-key grep, and an empty
	# $slot_id would make grep -qF below match anything — assert the values themselves.
	[ -n "$slot_id" ]
	record "slot $slot_name declares a non-empty slot id" $?

	# A project writes its extension file from the Template, and a consuming skill's Step 0.5
	# accepts the file only when its header names the slot id and formatVersion; a Template
	# without that exact line teaches the author a file the skill then rejects.
	slot_version=$(sed -n 's/^formatVersion: *//p' "$slot_file" | head -1)
	awk '/^## Template$/ { grab = 1; next } grab && /^## Example$/ { exit } grab { print }' \
		"$slot_file" | grep -xF "<!-- pdex-slot: $slot_id | formatVersion: $slot_version -->" \
		>/dev/null
	record "slot $slot_name's Template carries its header line" $? \
		"slot=$slot_id formatVersion=$slot_version"

	[ -f "$SKILLS/$consuming/SKILL.md" ]
	record "slot $slot_name names an existing consuming skill" $? "consumingSkill=$consuming"

	if [ -f "$SKILLS/$consuming/SKILL.md" ]; then
		grep -q '^## Step 0.5: Load Project Slot Extensions$' "$SKILLS/$consuming/SKILL.md"
		record "$consuming has the Step 0.5 slot-loading include" $?
		[ -n "$slot_id" ] && grep -qF "$slot_id" "$SKILLS/$consuming/SKILL.md"
		record "$consuming carries the injection sentence for $slot_id" $?
	fi
done

# A slot's Template is a promise to the project author: they write from it, so a heading in it that the consuming step never mentions is content the user is invited
# to write and the skill then silently drops. (finalize-plan's reuse slot shipped exactly that: a
# `## Conventions` block the injection step didn't carry.) Second-level headings only — the Template
# fence's own `#` title names the file, not a section of content. Matched BACKTICKED in the consuming
# skill: a bare word match let "naming conventions" in an unrelated sentence satisfy `## Conventions`.

for slot_file in "$SLOTS"/*.md; do
	slot_name=$(basename "$slot_file" .md)
	consuming=$(sed -n 's/^consumingSkill: *//p' "$slot_file" | head -1)
	[ -f "$SKILLS/$consuming/SKILL.md" ] || continue

	tmpl_heads=$(awk '/^## Template$/ { grab = 1; next }
	                  grab && /^## Example$/ { exit }
	                  grab && /^## [A-Z]/ { print }' "$slot_file" | sed 's/^## //')
	[ -n "$tmpl_heads" ] || continue

	unconsumed=$(printf '%s\n' "$tmpl_heads" | while IFS= read -r head; do
		[ -n "$head" ] || continue
		grep -qF '`'"$head"'`' "$SKILLS/$consuming/SKILL.md" || printf "'%s' " "$head"
	done)
	[ -z "$unconsumed" ]
	record "$consuming consumes every section $slot_name's Template promises" $? \
		"never mentioned by the consuming skill: $unconsumed"
done

# The check above only sees headings with a NAME to look for (`^## [A-Z]`), so a placeholder heading
# — `## {…}` — walks straight past it. It is the same defect in the one form that can never be
# consumed by name: the author is invited to group entries under an address, and the consuming skill
# routes on nothing. It bites hardest where a slot fans out, since every agent gets the whole file
# whatever the groups say. (review.additionalCriteria shipped exactly that — a
# `## {optional per-domain group}` line while review Step 3 appends the file to EVERY reviewer —
# and a consumer reported the cost of believing it.) A Template must not offer the form at all.

for slot_file in "$SLOTS"/*.md; do
	slot_name=$(basename "$slot_file" .md)
	placeholder=$(awk '/^## Template$/ { grab = 1; next }
	                   grab && /^## Example$/ { exit }
	                   grab && /^## \{/ { print }' "$slot_file")
	[ -z "$placeholder" ]
	record "slot $slot_name's Template offers no placeholder group heading" $? \
		"'## {…}' reads as an address and nothing routes on it: $placeholder"
done

# The "(current: N)" note is duplicated across consuming skills by the verbatim-copy rule,
# so every copy must be identical — and must recognize every formatVersion the slots ship.
# Distinct-count == 1 alone passes when the note is deleted from all skills at once (empty grep →
# one blank line) or from just one (the survivors still agree), so the count of carriers must also
# equal the count of consuming skills.
notes=$(grep -rh 'this plugin recognizes (current: ' "$SKILLS"/*/SKILL.md 2>/dev/null | sort -u)
note_files=$(grep -rl 'this plugin recognizes (current: ' "$SKILLS"/*/SKILL.md 2>/dev/null | wc -l | tr -d ' ')
consumers=$(sed -n 's/^consumingSkill: *//p' "$SLOTS"/*.md | sort -u | wc -l | tr -d ' ')
[ -n "$notes" ] && [ "$(printf '%s\n' "$notes" | wc -l | tr -d ' ')" = "1" ] && [ "$note_files" = "$consumers" ]
record "every consuming skill carries the same recognized-version note" $? \
	"distinct notes: $notes; carriers=$note_files consumers=$consumers"

unrecognized=""
for slot_file in "$SLOTS"/*.md; do
	version=$(sed -n 's/^formatVersion: *//p' "$slot_file" | head -1)
	# An empty $version would match any $notes as a substring — treat it as unrecognized.
	[ -n "$version" ] || { unrecognized="$unrecognized $(basename "$slot_file" .md)=<no-version>"; continue; }
	case "$notes" in
		*"$version"*) ;;
		*) unrecognized="$unrecognized $(basename "$slot_file" .md)=v$version" ;;
	esac
done
[ -z "$unrecognized" ]
record "every slot's formatVersion is in the recognized-version note" $? "$unrecognized"

# --- A skill's "Step N's `x`" names something its own Step N holds ---
# A citation of the skill's own step by a code span it holds reads as correct whatever that step
# says; one shipped in iterate naming a `--task` call its Step 4 never had.
# A citation led by another skill's name ("debug Step 1's `x`") is that skill's, and skipped.
skill_names=" $(for d in "$SKILLS"/*/; do printf '%s ' "$(basename "$d")"; done)"
unresolved=""
for skill_file in "$SKILLS"/*/SKILL.md; do
	hits=$(grep -noE "Step [0-9.]+'s \`[^\`]+\`" "$skill_file")
	[ -n "$hits" ] || continue
	while IFS= read -r hit; do
		line=${hit%%:*}
		cite=${hit#*:}
		n=$(printf '%s' "$cite" | sed -E "s/^Step ([0-9.]+)'s .*/\1/")
		code=$(printf '%s' "$cite" | sed -E "s/^Step [0-9.]+'s \`([^\`]+)\`$/\1/")
		owner=$(sed -n "${line}p" "$skill_file" | grep -oE "[A-Za-z\`-]+ Step $n's" | head -1 | sed -E "s/ Step .*//; s/\`//g")
		case "$skill_names" in *" $owner "*) continue ;; esac
		body=$(awk -v n="$n" '$0 ~ "^##+ Step " n "[:. ]" { on = 1; next } on && /^## / { on = 0 } on' "$skill_file")
		printf '%s' "$body" | grep -qF -- "$code" ||
			unresolved="$unresolved $(basename "$(dirname "$skill_file")"):$line(Step $n's $code)"
	done <<EOF_HITS
$hits
EOF_HITS
done
[ -z "$unresolved" ]
record "a skill's \"Step N's \`x\`\" names a code span its own Step N holds" $? "$unresolved"

# --- A skill that runs the check says in its report whether it ran ---
# "prefixed with `runner` if set" marks every step that runs commands.check, in the SKILL.md or in
# the ground-decide-verify.md § Done it reads. finalize-plan only writes the commands into a plan
# document; lead reports through the led skill's block.
no_verif=""
for f in "$SKILLS"/*/SKILL.md; do
	s=$(basename "$(dirname "$f")")
	case "$s" in finalize-plan | lead) continue ;; esac
	grep -qF 'prefixed with `runner` if set' "$f" || grep -qF 'ground-decide-verify.md` § Done' "$f" || continue
	grep -q '^    Verification: {' "$f" || no_verif="$no_verif $s"
done
[ -z "$no_verif" ]
record "every skill that runs commands.check has a Verification: line in its report block" $? \
	"no Verification: line:$no_verif"

# The Observed line is one line in two report blocks: § Report and lead Step 6's per-item line.
OBSERVED='Observed: {PASS|FAIL|BLOCKED|SKIP — evidence path or none — one clause per observed step}'
obs_missing=""
awk '/^## Report$/{on=1; next} /^## /{on=0} on' "$GDV" | grep -qxF "    $OBSERVED" \
	|| obs_missing="$obs_missing GDV-Report"
lead_step6=$(awk '/^## Step 6:/{on=1; next} /^## /{on=0} on' "$SKILLS/lead/SKILL.md")
printf '%s\n' "$lead_step6" | grep '^    - {item} — ' | grep -qF " — $OBSERVED" \
	|| obs_missing="$obs_missing lead-Step-6-item"
printf '%s\n' "$lead_step6" | grep -qF '    Awaiting you: {escalations, parked questions and BLOCKED tasks,' \
	|| obs_missing="$obs_missing lead-Step-6-awaiting"
[ -z "$obs_missing" ]
record "§ Report and lead Step 6 carry the Observed line; lead's Awaiting you carries BLOCKED tasks" $? \
	"missing:$obs_missing"

# --- lead's report counts its own rounds ---
# The report block is the indented run of Step 6 lines that holds Items:; a second Rounds: line
# anywhere in the skill fails too.
LEAD_ROUNDS='    Rounds: {n} check or review / {n} fix / {n} gate runs'
lead_rounds_count=$(grep -c '^    Rounds:' "$SKILLS/lead/SKILL.md")
lead_report_block=$(printf '%s\n' "$lead_step6" | awk '
	/^    / { block = block $0 "\n"; next }
	{ if (block ~ /(^|\n)    Items: /) { printf "%s", block; block = ""; exit } block = "" }
	END { if (block ~ /(^|\n)    Items: /) printf "%s", block }')
[ "$lead_rounds_count" = 1 ] && printf '%s\n' "$lead_report_block" | grep -qxF "$LEAD_ROUNDS"
record "lead holds one Rounds: line, pinned whole, inside Step 6's report block" $? \
	"Rounds: lines in lead: $lead_rounds_count; in the report block: $(printf '%s\n' "$lead_report_block" | grep -c '^    Rounds:')"

# The sentence that sorts each spawn into the line's three counts, line wrapping flattened.
LEAD_ROUNDS_COUNT='Count the `Rounds:` line from this run. Count each message that spawned a checker or reviewer, each that spawned a fixer of a finding or a failed gate, and each command-runner'"'"'s run of Step 5'"'"'s gate. Count no other spawn.'
printf '%s\n' "$lead_step6" | flat | grep -qF "$LEAD_ROUNDS_COUNT"
record "lead Step 6 says which spawns the Rounds: line counts, pinned whole" $?

# --- debug fixes a shared function, not the call site the report names ---
# Earned by evals case debug-shared-callers (evals/results/2026-10-15-debug-shared-callers*.md): a trim that
# drops it reads as harmless and is not.
debug_step3=$(awk '/^## Step 3:/{on=1; next} /^## /{on=0} on' "$SKILLS/debug/SKILL.md" | tr '\n' ' ')
case "$debug_step3" in *'grep every caller of it, then fix the root cause once, in the shared code'*) true ;; *) false ;; esac
record "debug Step 3 greps every caller and fixes the root cause in the shared code" $?

# --- debug observes the failure before the fix and the pass after it ---
# Step 1 drives by the gate reference; the summary, the log template and Output carry what it saw.
DEBUG_MD="$SKILLS/debug/SKILL.md"
dbg_missing=""
awk '/^## Step 1:/{on=1; next} /^## /{on=0} on' "$DEBUG_MD" | grep -qF '`../lead/references/runtime-evidence.md`' \
	|| dbg_missing="$dbg_missing Step-1-reference"
awk '/^## Step 2:/{on=1; next} /^## /{on=0} on' "$DEBUG_MD" \
	| grep -qxF '    - Reproduced: {evidence path | not reproduced: reason}' || dbg_missing="$dbg_missing Step-2-Reproduced"
[ "$(awk '/^## Step 4:/{on=1; next} /^## /{on=0} on' "$DEBUG_MD" | grep '^    ## ' | tr '\n' '|')" \
	= '    ## Issue|    ## Root Cause|    ## Reproduced|    ## Fix Applied|    ## Lessons|' ] \
	|| dbg_missing="$dbg_missing Step-4-Reproduced"
awk '/^## Output$/{on=1; next} /^## /{on=0} on' "$DEBUG_MD" \
	| grep -qxF '    Observed: FAIL — {evidence path before the fix, or "not reproduced"} → {PASS — evidence path after it | FAIL — evidence path if the fix did not hold | BLOCKED — why}' \
	|| dbg_missing="$dbg_missing Output-Observed"
[ -z "$dbg_missing" ]
record "debug Step 1 names runtime-evidence.md; Step 2 carries Reproduced, the log ## Reproduced, Output Observed" $? \
	"missing:$dbg_missing"

# --- The plan store: one script spells its folder, no file names a link in the project ---
ps_name_hits=$(grep -rlF --exclude-dir=node_modules '.claude-pdex' "$PLUGIN" 2>/dev/null \
	| grep -vF "$TESTS_DIR/" | sed "s|^$PLUGIN/||" | sort | tr '\n' ' ')
[ "$ps_name_hits" = "skills/init/scripts/_repo-key.sh " ]
record "the plan store's folder name appears in skills/init/scripts/_repo-key.sh and in no other file" $? \
	"found in: $ps_name_hits"

ps_link_hits=$(grep -rlF --exclude-dir=node_modules '.claude/plans' "$PLUGIN" 2>/dev/null \
	| grep -vF "$TESTS_DIR/" | sed "s|^$PLUGIN/||" | sort | tr '\n' ' ')
[ -z "$ps_link_hits" ]
record "no file under plugins/pdex names .claude/plans" $? "found in: $ps_link_hits"

ps_missing=""
grep -qF 'references/plan-store.md' "$INIT" || ps_missing="$ps_missing init/SKILL.md(references/plan-store.md)"
grep -qF 'references/plan-store.md' "$SKILLS/update/SKILL.md" || ps_missing="$ps_missing update/SKILL.md(references/plan-store.md)"
grep -qF 'plan-store.sh' "$REFS/plan-store.md" || ps_missing="$ps_missing init/references/plan-store.md(plan-store.sh)"
grep -qF 'allow-store' "$REFS/plan-store.md" || ps_missing="$ps_missing init/references/plan-store.md(allow-store)"
[ -z "$ps_missing" ]
record "init and update name references/plan-store.md, which names plan-store.sh and allow-store" $? \
	"missing:$ps_missing"

# --- Concurrency: a bare short token in a substring match can be spelled by a mktemp name ---
# A 6-character XXXXXX suffix holds a given 2-character token about once in 600 runs, so a case
# glob on such a token, over output that names a scratch path, flips at random. Delimit the token.
short_tok=$(grep -nE '\*"[A-Za-z0-9]{1,6}"\*\)' "$TESTS_DIR"/*.test.sh)
[ -z "$short_tok" ]
record "no test's case glob matches a bare token of six or fewer letters and digits" $? \
	"a random mktemp suffix can spell it; delimit the token or match only past the path: $short_tok"

# --- A validator with no classifier hands over: one reference holds what a skill does then ---
# A run with no key exits 9 and hands its questions to an agent, so no skill stops for the key.
# The procedure lives in review/references/agent-judge.md alone. A caller reaches it through
# validator-exits.md's exit 9 row; review's Step 3 and lead name it beside the agent rules.
aj_file="$SKILLS/review/references/agent-judge.md"
aj_sep=$(printf '\001')
key_stop=""
for f in "$SKILLS"/*/SKILL.md; do
	tr '\n' ' ' < "$f" | tr -s ' ' | sed "s/\([.!?]\) /\1$aj_sep/g" | tr "$aj_sep" '\n' \
		| grep -E 'PERPLEXITY_API_KEY|TYPESAFE_API_KEY' | grep -qi 'stop' && key_stop="$key_stop ${f#"$SKILLS"/}"
done
[ -z "$key_stop" ]
record "no SKILL.md stops in a sentence that names a classifier key" $? "stops:$key_stop"

aj_missing=""
for pair in review/SKILL.md:references/agent-judge.md \
	lead/SKILL.md:../review/references/agent-judge.md \
	review/references/validator-exits.md:agent-judge.md; do
	grep -qF "\`${pair#*:}\`" "$SKILLS/${pair%%:*}" 2>/dev/null || aj_missing="$aj_missing ${pair%%:*}"
done
[ -z "$aj_missing" ]
record "review, lead and validator-exits.md point to agent-judge.md by its relative path" $? \
	"missing:$aj_missing"

[ -f "$aj_file" ] && [ "$(reference_cap review/agent-judge.md)" -gt 0 ]
record "review/references/agent-judge.md exists and has a word cap" $?

aj_terms=""
aj_text=$(tr '\n' ' ' < "$aj_file" 2>/dev/null | tr -s ' ')
for term in 'exits\{0,1\} 9' 'exits\{0,1\} 7' 'exits\{0,1\} 10' '--answers' '`unverified`'; do
	printf '%s\n' "$aj_text" | grep -q -e "$term" || aj_terms="$aj_terms $term"
done
[ -z "$aj_terms" ]
record "agent-judge.md names exit 9, --answers, exits 7 and 10, and unverified" $? "absent:$aj_terms"

# Answers belong to one hand-over: the retry hands over afresh before a fresh subagent answers.
printf '%s\n' "$aj_text" | grep -qF '| exit 7 or exit 10, the first time for this text | Run the same command again without `--answers`: it hands over afresh.'
record "agent-judge.md's retry runs the command without --answers first, so it hands over afresh" $?

# A subagent call that leaves run_in_background unset can start in the background, and a headless
# session then ends before the answered run. The reference names the parameter and its value.
printf '%s\n' "$aj_text" | grep -qF 'set `run_in_background` to `false`'
record "agent-judge.md sets run_in_background to false on the subagent call" $?

# The validator's check items are about other texts; a session that takes them for a defect
# reports every check unverified.
printf '%s\n' "$aj_text" | grep -qF 'never a reason to report `unverified`'
record "agent-judge.md says an item about another text is a check item, no reason to report unverified" $?

# plan's report block is the session's last text: it follows the finalize-plan run in the file,
# and its Finalize line has a form for each outcome of that run.
plan_file="$SKILLS/plan/SKILL.md"
plan_fin=$(grep -n 'run `/pdex:finalize-plan` on what you just wrote' "$plan_file" | head -1 | cut -d: -f1)
plan_blk=$(grep -n '^Feature scoped: ' "$plan_file" | head -1 | cut -d: -f1)
[ -n "$plan_fin" ] && [ -n "$plan_blk" ] && [ "$plan_fin" -lt "$plan_blk" ]
record "plan/SKILL.md runs finalize-plan before its Feature scoped block" $? "finalize:$plan_fin block:$plan_blk"
grep -qF 'as your last text' "$plan_file"
record "plan/SKILL.md prints its report block as the last text" $?
plan_finline=$(sed -n '/^Finalize: /,/^Spec: /p' "$plan_file")
for form in '{stamped |' '| not stamped — {' '| pending — {'; do
	printf '%s\n' "$plan_finline" | grep -qF "$form"
	record "plan/SKILL.md's Finalize line has the form: $form" $?
done

aj_restated=$( { find "$SKILLS" -name SKILL.md -type f; find "$SKILLS" -path '*/references/*' -type f; } \
	| grep -vxF "$aj_file" | xargs grep -lF -e '--answers' 2>/dev/null | sed "s|^$SKILLS/||")
[ -z "$aj_restated" ]
record "no skill or reference but agent-judge.md holds --answers" $? "restated in: $aj_restated"

# --- The config lookup: a skill finds its config through resolve-config.sh, never by file name ---
# A project's config can sit in project or personal scope, or in a linked worktree's main checkout;
# a skill that reads it by one file name finds only one of those.
rc_line='sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root .'
rc_plans='Wherever this skill says `docs.tasks`, use its `plans:` line: a folder, or `none` for `null`.'
rc_read="Read the file its \`config:\` line names. $rc_plans"
rc_missing=""
for s in commit debug finalize-plan handoff lead plan review update verify-kit; do
	grep -qxF "$rc_line" "$SKILLS/$s/SKILL.md" || rc_missing="$rc_missing $s(lookup line)"
	tr '\n' ' ' < "$SKILLS/$s/SKILL.md" | tr -s ' ' | grep -qF "$rc_plans" \
		|| rc_missing="$rc_missing $s(plans sentence)"
	tr '\n' ' ' < "$SKILLS/$s/SKILL.md" | tr -s ' ' | grep -qF "$rc_read" \
		|| rc_missing="$rc_missing $s(read line)"
done
[ -z "$rc_missing" ]
record "nine skills run resolve-config.sh --project-root . and map its plans: line to docs.tasks" $? \
	"missing:$rc_missing"
# help and comment-audit read no docs field, so they carry the lookup and the read line without the
# plans: sentence.
for s in help comment-audit; do
	grep -qxF "$rc_line" "$SKILLS/$s/SKILL.md" \
		&& tr '\n' ' ' < "$SKILLS/$s/SKILL.md" | tr -s ' ' | grep -qF 'Read the file its `config:` line names.'
	record "$s runs resolve-config.sh --project-root . and reads the config it names" $?
done

# In a linked worktree a hook copies the main checkout's kit over the worktree's, so verify-kit
# stops on a `main:` line before any question and any write.
awk '/^## Step 0/ { grab = 1; next } /^## / { grab = 0 } grab { print }' \
	"$SKILLS/verify-kit/SKILL.md" | tr '\n' ' ' | tr -s ' ' \
	| grep -qF 'If it prints a `main:` line, name that folder, tell the owner to run `/pdex:verify-kit` there, and stop before any question and any write.'
record "verify-kit Step 0 stops on a main: line and sends the owner to the main checkout" $?

# --- comment-audit: its three scripts, the tier of its judging agents, its stop on an invalid mode ---
CA="$SKILLS/comment-audit/SKILL.md"
grep -qF '"${CLAUDE_PLUGIN_ROOT}/skills/comment-audit/scripts/list-comments.sh"' "$CA" \
	&& grep -qF '"${CLAUDE_PLUGIN_ROOT}/skills/comment-audit/scripts/comments-section.sh"' "$CA" \
	&& grep -qF '"${CLAUDE_PLUGIN_ROOT}/skills/comment-audit/scripts/count-findings.sh"' "$CA"
record "comment-audit runs list-comments.sh, comments-section.sh and count-findings.sh" $?
# Its agents judge each comment's truth, so the skill names the judgment tier and no cheaper one.
ca_cheap=$(grep -niE 'sonnet|haiku|command-runner|low effort|cheaper|mechanical' "$CA")
grep -qF 'on the judgment tier' "$CA" && [ -z "$ca_cheap" ]
record "comment-audit gives its judging agents the judgment tier and names no cheaper tier" $? "$ca_cheap"
# A comment rewritten to the wrong mode is not restored by fixing the field, so invalid stops the run.
awk '/^## Step 0/ { grab = 1; next } /^## / { grab = 0 } grab' "$CA" | tr '\n' ' ' | tr -s ' ' \
	| grep -qF 'If its `comments:` line is `invalid`, name the fault it printed on stderr and stop.'
record "comment-audit Step 0 stops on an invalid comments: line" $?
# Each batch's agent gets the audit brief, whose rules test a comment's truth before its form.
CA_BRIEF="$SKILLS/comment-audit/references/audit-brief.md"
grep -qF '`references/audit-brief.md`' "$CA" && [ -f "$CA_BRIEF" ]
record "comment-audit names references/audit-brief.md, and the file exists" $?
ca_terms=""
for term in '`false`' '`restates`' '`history`' '`fact`' '`unverified`' \
	'- `<path>:<line>` <kind>, delete|rewrite|keep, <cause>' \
	'Indented two spaces under a `rewrite` row, fence the new comment as it goes in the file.' \
	'``- `<path>:<line>` <the claim>`` for each cause `unverified`.'; do
	tr '\n' ' ' <"$CA_BRIEF" 2>/dev/null | tr -s ' ' | grep -qF -- "$term" || ca_terms="$ca_terms $term"
done
[ -z "$ca_terms" ]
record "audit-brief.md names the five causes, the row count-findings.sh reads, the fenced rewrite and the claim line" $? \
	"absent:$ca_terms"
# The findings file is the audit's one output, so its agents change no file.
head -n 5 "$CA_BRIEF" | tr '\n' ' ' | tr -s ' ' | grep -qF 'You judge one batch of comments and change no file.'
record "audit-brief.md has its agent judge and change no file" $?
# A comment that restates what the language does is no claim about an outside system, so rule 3 names it.
awk '/^3\. / { grab = 1 } /^4\. / { grab = 0 } grab' "$CA_BRIEF" | tr '\n' ' ' | tr -s ' ' \
	| grep -qF 'what the language and its standard library do'
record "audit-brief.md rule 3 names what the language and its standard library do" $?
# The audit edits no comment, so it runs no validator; review runs it on the change that applies the findings.
! grep -qE 'tools/validate/|agent-judge' "$CA"
record "comment-audit runs no validator" $?
# ca_step <n> — the lines of Step <n>, a heading inside a fenced block kept as text.
ca_step() {
	awk -v h="## Step $1:" '/^```/ { f = !f } !f && /^## / { grab = (index($0, h) == 1); next } grab' "$CA"
}
ca_step2=$(ca_step 2)
ca_step4=$(ca_step 4 | tr '\n' ' ' | tr -s ' ')
ca_step5=$(ca_step 5 | tr '\n' ' ' | tr -s ' ')
printf '%s\n' "$ca_step2" | grep -qF 'list-comments.sh" --project-root . --all'
record "comment-audit's list step runs list-comments.sh with --all" $?
printf '%s\n' "$ca_step4" | grep -qF 'Ask the owner which folder takes the findings file; without an answer, use the project root.' \
	&& printf '%s\n' "$ca_step4" | grep -qF '`COMMENT-AUDIT-<YYYY-MM-DD>.md`' \
	&& printf '%s\n' "$ca_step4" | grep -qF 'never overwrite a file'
record "comment-audit Step 4 asks the findings file's folder, takes the project root without an answer, and never overwrites a file" $?
ca_tpl=$(ca_step 4 | awk '/^```markdown/ { f = 1; next } /^```/ { f = 0 } f')
for ca_line in '# Comment audit' '- Mode: {the current mode}' '- Date: {YYYY-MM-DD}' '## Comments' '## Unverified claims'; do
	printf '%s\n' "$ca_tpl" | grep -qxF -- "$ca_line" || ca_tpl_missing="${ca_tpl_missing:-} $ca_line"
done
printf '%s\n' "$ca_tpl" | grep -q '^- Rule section: ' && [ -z "${ca_tpl_missing:-}" ]
record "comment-audit's findings template holds the mode, the date, the rule section and the two headings count-findings.sh reads" $? \
	"absent:${ca_tpl_missing:-}"
printf '%s\n' "$ca_step4" | grep -qF -- '--project-root . --findings "<findings file>"' \
	&& printf '%s\n' "$ca_step4" | grep -qF '| exit 1 | Fix each `fault:` line in the findings file'
record "comment-audit Step 4 runs count-findings.sh on the findings file and fixes each fault: line" $?
# The report only relays: the script counts, and the owner decides what happens to the findings.
printf '%s\n' "$ca_step5" | grep -qF "{the lines Step 4's script printed}" \
	&& printf '%s\n' "$ca_step5" | grep -qF "{the findings file's path}" \
	&& printf '%s\n' "$ca_step5" | grep -qF 'Then ask the owner what to do with the findings, and stop.' \
	&& ! printf '%s\n' "$ca_step5" | grep -qE 'list-comments|fix-comments|Left:|Validator:|/pdex:(debug|lead|review|plan)'
record "comment-audit's report relays the script's lines and the file's path, asks the owner and stops, and names no fixing skill" $?
ca_words=$(wc -w < "$CA" | tr -d ' ')
[ "$(skill_budget comment-audit)" -le 587 ] && [ "$ca_words" -le "$(skill_budget comment-audit)" ]
record "comment-audit's SKILL.md stays within a budget of at most 587 words" $? \
	"words=$ca_words budget=$(skill_budget comment-audit)"

# A section the owner keeps, or the script refuses after --force, is reported as the mode's whole section.
ca_step1=$(awk '/^## Step 1/ { grab = 1; next } /^## / { grab = 0 } grab' "$CA")
printf '%s\n' "$ca_step1" | grep -F '| `section: edited` |' \
	| grep -qF "no, report Step 3's whole section to add by hand; \`refused: edited\` after it, relay both lines it prints and do the same. |"
record "comment-audit Step 1 reports Step 3's whole section on a no and on refused: edited after --force" $?

# --- The plugin's ESLint rule: help installs it through its script, two texts point the owner to help ---
# es_holds <text> <term>...: a line of the text names every term.
es_holds() {
	es_lines=$1
	shift
	for es_t in "$@"; do
		es_lines=$(printf '%s\n' "$es_lines" | grep -F -- "$es_t")
	done
	[ -n "$es_lines" ]
}
es_sentences() { # stdin's sentences, one a line
	tr '\n' ' ' | tr -s ' ' | sed "s/\([.!?]\) /\1$aj_sep/g" | tr "$aj_sep" '\n'
}
es_holds "$(grep '^|' "$SKILLS/help/SKILL.md")" \
	'`sh "${CLAUDE_PLUGIN_ROOT}/tools/eslint/install-rule.sh" --project-root .`' \
	'`lines:`' '`config:`' '`config: none`' '`mode:`' '`agentic`' 'after a plugin update'
record "help has a table row that runs install-rule.sh, adds its lines to the config: file or shows them, names the mode and the rerun" $?
es_holds "$(grep '^|' "$SKILLS/help/SKILL.md")" '`--dest <path>` for a copy in another folder' \
	'loads the rule, set' '`publicEntries` to the printed list' \
	'ES module (it uses `import` or `export default`), add the lines' \
	'CommonJS config (`.cjs`, or `module.exports`), show the lines and add nothing' 'say the rule file is an ES module' \
	'On a non-zero exit, relay its stderr line and change no lint config. If `mode:` is not `agentic`, show the lines, add nothing and say the rule is for the agentic mode.'
record "help's ESLint row first relays a failed run's stderr line and changes no lint config, adds its lines only to an ES-module config of an agentic project, sets publicEntries where the rule is loaded, adds nothing to a CommonJS one, and frees only the dest's folder" $?
es_holds "$(es_sentences < "$SKILLS/init/references/comments-interview.md")" \
	'`agentic`' '`eslint.config.*`' '`/pdex:help`' 'ESLint rule'
record "comments-interview.md points an agentic project with an eslint.config.* file to help for the ESLint rule" $?
es_holds "$(awk '/^## Step 5/ { grab = 1; next } /^## / { grab = 0 } grab' "$CA" | es_sentences)" \
	'agentic' '`eslint.config.*`' '`agentic-comments.mjs`' '`/pdex:help`' 'ESLint rule'
record "comment-audit's report points an agentic project with an eslint.config.* file and no agentic-comments.mjs to help" $?
es_update=$(awk '/^## Step 2/ { grab = 1; next } /^## / { grab = 0 } grab' "$SKILLS/update/SKILL.md" | es_sentences)
es_holds "$es_update" '`sh "${CLAUDE_PLUGIN_ROOT}/tools/eslint/install-rule.sh" --check --project-root .`'
record "update's drift step runs install-rule.sh --check" $?
es_holds "$es_update" '`rule: stale`' 'Step 3 line' 'never drift' 'both versions' '`/pdex:help`' \
	&& es_holds "$es_update" 'nothing' '`rule: current`' '`rule: absent`'
record "update reports a stale ESLint rule copy as a Step 3 line naming help, and nothing for current or absent" $?

# The files of those kinds that may still spell the config's file name.
# The list only shrinks — an entry whose file no longer holds the text fails.
CONFIG_NAME_ALLOWED=""
cn_hits=$( { find "$SKILLS" -name SKILL.md -type f; find "$SKILLS" -path '*/references/*' -type f
	find "$PLUGIN/agents" "$PLUGIN/commands" -type f; } 2>/dev/null \
	| xargs grep -lF 'workflow.config' 2>/dev/null | sed "s|^$PLUGIN/||" | sort -u)
cn_bad=""
for f in $cn_hits; do
	printf '%s\n' "$CONFIG_NAME_ALLOWED" | grep -qxF "$f" || cn_bad="$cn_bad $f"
done
[ -z "$cn_bad" ]
record "no SKILL.md, reference, agent or command outside the allow-list names workflow.config" $? \
	"found in:$cn_bad"

cn_stale=""
for f in $CONFIG_NAME_ALLOWED; do
	grep -qF 'workflow.config' "$PLUGIN/$f" 2>/dev/null || cn_stale="$cn_stale $f"
done
[ -z "$cn_stale" ]
record "every allow-listed file still names workflow.config (the list only shrinks)" $? \
	"remove from CONFIG_NAME_ALLOWED:$cn_stale"

# A command joined across its backslash-continued lines.
ct_config=$(for f in "$SKILLS"/*/SKILL.md "$SKILLS"/*/references/*.md; do
	awk '{ cmd = cmd $0 } /\\$/ { next }
	     cmd ~ /count-tasks\.sh/ && cmd ~ /--config/ { print FILENAME; exit }
	     { cmd = "" }' "$f"
	done | sed "s|^$PLUGIN/||" | tr '\n' ' ')
[ -z "$ct_config" ]
record "no SKILL.md or reference passes --config to count-tasks.sh" $? "found in: $ct_config"

# --- A hook finds the config through lib-hook-config.sh, the one file that runs the lookup (invariant 1) ---
HOOK_SCRIPTS="$PLUGIN/hooks/scripts"
HOOK_LIB=lib-hook-config.sh
# sources_hook_lib <file> — a line that sources the library with the dot command.
sources_hook_lib() { grep -qE '^[[:space:]]*\. .*/lib-hook-config\.sh"?[[:space:]]*$' "$1"; }
hl_hooks=0
hl_named=""
hl_unsourced=""
hl_own=""
hl_lookup=""
hl_glob=""
for hl_file in "$HOOK_SCRIPTS"/* "$HOOK_SCRIPTS"/*/*; do
	[ -f "$hl_file" ] || continue
	case $hl_file in "$HOOK_SCRIPTS"/tests/*) continue ;; esac
	hl_name=${hl_file#"$HOOK_SCRIPTS"/}
	hl_base=${hl_file##*/}
	[ "$hl_name" != "$HOOK_LIB" ] && grep -qF 'resolve-config.sh' "$hl_file" && hl_lookup="$hl_lookup $hl_name"
	grep -qF 'workflow.config' "$hl_file" && hl_named="$hl_named $hl_name"
	case $hl_base in
	lib-*) ;;
	*.sh)
		hl_hooks=$((hl_hooks + 1))
		sources_hook_lib "$hl_file" || hl_unsourced="$hl_unsourced $hl_name"
		grep -qF 'command -v' "$hl_file" && hl_own="$hl_own $hl_name"
		awk '/^[[:space:]]*set -f/ { f = 1 } /[$]HOOK_RUNNER/ && !f { bad = 1 } END { exit bad }' "$hl_file" ||
			hl_glob="$hl_glob $hl_name"
		;;
	esac
done
[ -z "$hl_named" ]
record "no file under hooks/scripts/ outside tests/ names workflow.config" $? "found in:$hl_named"
[ "$hl_hooks" -gt 0 ] && [ -z "$hl_unsourced" ]
record "every hook script sources $HOOK_LIB" $? "hook scripts found: $hl_hooks; missing in:$hl_unsourced"
[ -z "$hl_own" ]
record "no hook script runs command -v of its own" $? "found in:$hl_own"
# An unset -f would expand a glob character of runner against the working directory.
[ -z "$hl_glob" ]
record "every hook script sets -f before it expands HOOK_RUNNER" $? "found in:$hl_glob"
grep -qF 'resolve-config.sh' "$HOOK_SCRIPTS/$HOOK_LIB" 2>/dev/null && [ -z "$hl_lookup" ]
record "$HOOK_LIB is the one file under hooks/scripts/ that names resolve-config.sh" $? \
	"also named in:$hl_lookup"

# Every hook script has a switch, hooks.<file name without .sh>, named in the schema reference and
# in that hook's own row of the front page's Hooks table.
hs_schema=""
hs_readme=""
hs_spelled=""
for hs_file in "$HOOK_SCRIPTS"/*.sh; do
	hs_name=${hs_file##*/}
	case $hs_name in lib-*) continue ;; esac
	hs_name=${hs_name%.sh}
	grep -qF "\`hooks.$hs_name\`" "$SCHEMA_REF" || hs_schema="$hs_schema $hs_name"
	for hs_skill in init update; do
		grep -qF -e "hooks.$hs_name" -e "\"$hs_name\"" "$SKILLS/$hs_skill/SKILL.md" &&
			hs_spelled="$hs_spelled $hs_skill:$hs_name"
	done
	section_rows "$ROOT/README.md" "## Hooks" | awk -F'|' -v h="\`$hs_name\`" 'index($2, h)' \
		| grep -qF "\`hooks.$hs_name\`" || hs_readme="$hs_readme $hs_name"
done
[ -z "$hs_schema" ]
record "config-schema.md names the switch of every hook script" $? "no hooks.<name> for:$hs_schema"
[ -z "$hs_readme" ]
record "the front page's Hooks row of every hook script names its switch" $? \
	"no hooks.<name> in the row of:$hs_readme"
# init and update write the switches through hook-switches.sh, which derives the names from the hook
# scripts, so a skill that spelled one would hold a second list that goes stale on the next hook.
hs_unnamed=""
for hs_skill in init update; do
	grep -qF 'hook-switches.sh' "$SKILLS/$hs_skill/SKILL.md" || hs_unnamed="$hs_unnamed $hs_skill"
done
[ -z "$hs_unnamed" ]
record "init and update each name hook-switches.sh" $? "not named in:$hs_unnamed"
[ -z "$hs_spelled" ]
record "neither init nor update spells a hook switch" $? "spelled (skill:switch):$hs_spelled"
# Lines joined, so a wrapped copy of the sentence counts.
tr -s '\n ' '  ' < "$ROOT/README.md" | grep -qF 'Hooks act only in a project with a pdex config, in either mode.'
record "the front page states that no hook acts without a config" $? \
	"missing: Hooks act only in a project with a pdex config, in either mode."

# The values of `classifier` are the adapter files: the schema paragraph's first sentence offers
# them in backticks, and a validator loads tools/validate/adapters/<value>.ts. An offered value
# without a file stops every validator run; an adapter the paragraph omits is never asked about.
cl_sentence=$(awk '/^`classifier` / { on = 1 } on && /^$/ { exit } on' "$SCHEMA_REF" \
	| tr '\n' ' ' | sed 's/\. .*//')
cl_offered=$(printf '%s\n' "$cl_sentence" | grep -oE '`[^`]+`' | tr -d '`' | grep -vx 'classifier' | sort -u)
cl_files=$(for f in "$PLUGIN/tools/validate/adapters"/*.ts; do
	[ -f "$f" ] || continue
	n=${f##*/}
	printf '%s\n' "${n%.ts}"
done | sort -u)
[ -n "$cl_offered" ]
record "config-schema.md has a classifier paragraph whose first sentence offers its values" $? \
	"no paragraph opening with \`classifier\`, or no backticked value in its first sentence"
cl_nofile=""
for v in $cl_offered; do
	[ -f "$PLUGIN/tools/validate/adapters/$v.ts" ] || cl_nofile="$cl_nofile $v"
done
[ -z "$cl_nofile" ]
record "every classifier value config-schema.md offers has an adapter file" $? "no adapters/<value>.ts for:$cl_nofile"
cl_unoffered=""
for v in $cl_files; do
	printf '%s\n' "$cl_offered" | grep -qxF "$v" || cl_unoffered="$cl_unoffered $v"
done
[ -n "$cl_files" ] && [ -z "$cl_unoffered" ]
record "config-schema.md offers every adapter file as a classifier value" $? "not offered:$cl_unoffered"
# init Step 10 reports the classifier the config records, with what each value sends.
awk '/^## Step 10:/ { on = 1; next } /^## / { on = 0 } on' "$INIT" \
	| grep -qF 'Classifier: {decider|typesafe|none} — {"validators send what they check to {Perplexity|TypeSafe} while {PERPLEXITY_API_KEY|TYPESAFE_API_KEY} is set" | "validators send nothing; each check is handed to an agent"}'
record "init Step 10 holds the Classifier: report line" $? "no Classifier: line in init's Step 10"

# The render creates .claude/rules/; init holds no instruction to create it by hand.
! grep -E 'Create.*\.claude/rules/|mkdir' "$INIT" >/dev/null
record "init/SKILL.md holds no instruction to create .claude/rules/" $? "init creates or mkdirs .claude/rules/ by hand"

# --- init writes in the scope it asks first, to the paths the lookup prints ---
# A file init writes in personal scope is gitignored and carries .local in its name, so init asks
# the scope before its first write and takes every path from resolve-config.sh --scope.
init_step() {   # <step number> — that ## Step section of init/SKILL.md, whitespace squeezed
	awk -v h="^## Step $1:" '$0 ~ h { on = 1; next } on && /^## / { exit } on' "$INIT" \
		| LC_ALL=C tr '\n' ' ' | LC_ALL=C tr -s '[:space:]' ' '
}
init_step0=$(init_step 0)
printf '%s\n' "$init_step0" | grep -qF 'Personal: only you; the files are gitignored, and `.gitignore` gains the lines.' \
	&& printf '%s\n' "$init_step0" | grep -qF 'Project: the team, tracked files.'
record "init Step 0 holds both scope options" $?
printf '%s\n' "$init_step0" | grep -qF 'never write a second config' \
	&& printf '%s\n' "$init_step0" | grep -qF '`main:`'
record "init Step 0 says to never write a second config and names the main: line" $?
# In a linked worktree whose config is the main checkout's, init stops before any question or write.
printf '%s\n' "$init_step0" | grep -qF 'If it prints a `main:` line, say that the config is in the main checkout and name that folder.' \
	&& printf '%s\n' "$init_step0" | grep -qF 'Tell the owner to run `/pdex:init` there, and stop before any question and any write.'
record "init Step 0 stops on a main: line and sends the owner to the main checkout" $?
! grep -qF 'in the main checkout when the lookup prints' "$INIT"
record "init/SKILL.md no longer reads, merges and writes the main checkout's config" $?
grep -m1 '^## Step ' "$INIT" | grep -q '^## Step 0:'
record "init's first step is Step 0, which asks the scope" $?

init_named=$(grep -rnF -e 'workflow.config' -e '.claude/rules/<stack>' "$INIT" "$REFS")
[ -z "$init_named" ]
record "init/SKILL.md and init/references/ name neither workflow.config nor .claude/rules/<stack>" $? \
	"$init_named"

# The skill gives the write-target lookup as one command whose kind is a placeholder, then names
# the three kinds it writes.
init_rc_cmd=$(awk '{ cmd = cmd $0 } /\\$/ { next }
	cmd ~ /resolve-config\.sh/ && cmd ~ /--path / { print cmd } { cmd = "" }' "$INIT")
printf '%s\n' "$init_rc_cmd" | grep -F -- '--path <kind>' | grep -qF -- '--scope '
record "init/SKILL.md runs resolve-config.sh --path <kind> with --scope" $? "got: ${init_rc_cmd:-none}"
LC_ALL=C tr '\n' ' ' < "$INIT" | LC_ALL=C tr -s '[:space:]' ' ' \
	| grep -qF 'Kind `config` gives the config, `rule` with `--name <stack>` a stack'"'"'s rule file, and `text` the text file.'
record "init/SKILL.md names the kinds config, rule and text for that lookup" $?

# The ignore lines are written last: the apply call sits in a later step than the text-file write.
ignore_step=$(awk '/^## Step / { s = $3 } /personal-ignore\.sh" apply/ { sub(/:$/, "", s); print s; exit }' "$INIT")
text_step=$(awk '/^## Step / { s = $3 } /scripts\/workflow-block\.sh" apply/ { sub(/:$/, "", s); print s; exit }' "$INIT")
[ -n "$ignore_step" ] && [ -n "$text_step" ] && [ "$ignore_step" -gt "$text_step" ]
record "init runs personal-ignore.sh apply in a step after the one that writes the text file" $? \
	"apply in Step ${ignore_step:-none}, text file in Step ${text_step:-none}"

grep -qF -- '--share' "$INIT" "$ENABLEMENT_REF"
record "init/SKILL.md or plugin-enablement.md passes --share to settings-surgery.sh enable" $?
# A new project has no settings file: inspect exits 5 there, and the generic "fix a non-zero exit"
# rule must not send the agent to repair it.
grep -qF '| 5 | The file does not exist yet, as on a new project. Read its report as no entry and go on' "$ENABLEMENT_REF" \
	&& grep -qF 'this file names no other action for that exit, fix the cause' "$ENABLEMENT_REF"
record "plugin-enablement.md reads inspect's exit 5 as a settings file not yet created, outside the fix-and-re-run rule" $?
init_step 9 | grep -qF 'In personal scope, read and write nothing in `.claude/settings.json`.'
record "init Step 9 runs no settings step in personal scope" $?
# A shape drops file names, so names asked before the shape can be thrown away.
step5=$(init_step 5)
shape_at=$(printf '%s' "$step5" | grep -bo "ask the project's shape first" | head -1 | cut -d: -f1)
name_at=$(printf '%s' "$step5" | grep -boE 'docs\.tasks(Sequence|Index)File' | head -1 | cut -d: -f1)
[ -n "$shape_at" ] && [ -n "$name_at" ] && [ "$shape_at" -lt "$name_at" ]
record "init Step 5 asks the task-file shape before any task-file name" $? \
	"shape question at byte ${shape_at:-none}, first file-name field at ${name_at:-none}"
# Project scope removes the personal ignore block: the remove call follows the words that open
# Step 9's project-scope part.
init_step 9 | sed -n 's/.*In project scope, never copy, merge//p' \
	| grep -qF 'scripts/personal-ignore.sh" remove --project-root .'
record "init Step 9 runs personal-ignore.sh remove in its project-scope part" $?
# The Ignore: line is written in both scopes: project scope with written: no has its own form, and
# no sentence tells the run to leave the line out.
awk '/^## Step 10:/ { on = 1; next } on && /^## / { exit } on && /^Ignore: /' "$INIT" \
	| grep -qF '|no personal ignore block}'
record "init Step 10's Ignore: line holds the form 'no personal ignore block'" $?
! grep -qF 'On `written: no`, say nothing' "$INIT"
record "init/SKILL.md holds no 'On written: no, say nothing'" $?
# A headless run's reply is its final message only, so the allow-rules outcome and its permission
# notice must reach Step 10's summary.
awk '/^## Step 10:/ { on = 1; next } on && /^## / { exit } on && /^Plan store: /' "$INIT" \
	| grep -qF 'plan-store.md'
record "init Step 10's Plan store: line names plan-store.md" $?
awk '/^## Allow rules/ { on = 1; next } on && /^## / { exit } on && /^Plan store: /' "$REFS/plan-store.md" \
	| grep -qE '\*\*[^*]*permission[^*]*\*\*'
record "plan-store.md § Allow rules holds the Plan store: form, with a bold span naming permission" $?
grep -qE '^Plan store: \*\*apply failed\*\*.*\*\*[^*]*permission[^*]*\*\*' "$REFS/plan-store.md"
record "plan-store.md holds a line beginning Plan store: **apply failed** with the bold permission notice" $?

# The comments-style section is offered, and a decline is recorded where both skills read it.
comments_sec=$(awk '/^## The comments-style section/ { on = 1; next } on && /^## / { exit } on' "$CLAUDE_MD_REF" \
	| LC_ALL=C tr '\n' ' ' | LC_ALL=C tr -s '[:space:]' ' ')
printf '%s\n' "$comments_sec" | grep -qF 'Never append this section unasked. Offer it once' \
	&& printf '%s\n' "$comments_sec" | grep -qF '{ "anchor": "## Comments",' \
	&& printf '%s\n' "$comments_sec" | grep -qF 'to `packDeclines.workflow`'
record "claude-md-sections.md offers ## Comments and records a decline under packDeclines.workflow" $?
# A sentence under init/ that appends ## Comments also names the offer or the owner's answer.
unasked=$(for f in "$INIT" "$REFS"/*.md; do
	awk 'function flush(   n, i, s) { u = unit; gsub(/[[:space:]]+/, " ", u); n = split(u, sent, /\. /)
			for (i = 1; i <= n; i++) { s = sent[i]
				if ((index(s, "## Comments") || index(s, "comments-style") || index(s, "this section")) \
					&& s ~ /[Aa]ppend/ && s !~ /[Oo]ffer|accept|ask/) print FILENAME ": " s }
			unit = "" }
		/^[[:space:]]*$/ { flush(); next }
		/^[[:space:]]*- / { flush() }
		{ unit = unit " " $0 }
		END { flush() }' "$f"
done)
[ -z "$unasked" ]
record "no file under init/ appends ## Comments without the offer" $? "$unasked"

# --- What a stranger installing from GitHub reads: the license, the README, the changelog ---

# The plugin ships alone from the cache, so it carries its own copy of the repository's license.
[ -s "$ROOT/LICENSE" ] && [ -s "$PLUGIN/LICENSE" ] && cmp -s "$ROOT/LICENSE" "$PLUGIN/LICENSE"
record "LICENSE and plugins/pdex/LICENSE exist and are byte-identical" $?

readme_home=$(grep -nF -e '~/www' -e '/Users/' "$ROOT/README.md")
[ -z "$readme_home" ]
record "no line of the README names a path under a home folder" $? "$readme_home"

for readme in "$ROOT/README.md"; do
	req_section=$(awk '/^## /{ on = ($0 == "## Requirements"); next } on' "$readme")
	printf '%s\n' "$req_section" | grep -qw 'jq' && printf '%s\n' "$req_section" | grep -qw 'node'
	record "a ## Requirements section of $readme names jq and node" $?
done
# The front page is the one human-facing README; reference material lives in CONTRIBUTING.md and in
# the spec file beside each hook.
[ ! -e "$PLUGIN/README.md" ]
record "the plugin folder holds no README.md of its own" $?

# On dev the first heading is "## Unreleased", empty or not; next-version.sh refuses an empty one.
# A release commit's first heading is the version plugin.json declares.
changelog_first=$(awk '/^## /{ print; exit }' "$ROOT/CHANGELOG.md" 2>/dev/null)
[ -n "$plugin_version" ] &&
	{ [ "$changelog_first" = "## Unreleased" ] || [ "$changelog_first" = "## $plugin_version" ]; }
record "CHANGELOG.md's first heading is ## Unreleased or the plugin.json version" $? \
	"first heading=${changelog_first:-<none>} plugin.json=$plugin_version"

# Once the release tag exists, the released heading is closed: a later change adds ## Unreleased above
# it. The release commit's own pull request runs before the tag, so it passes.
# changelog_tagged <repo> — prints the version of <repo>'s first CHANGELOG.md heading when that
# heading is a version whose tag v<version> exists in <repo>, else nothing.
changelog_tagged() {
	ct_first=$(awk '/^## /{ sub(/^## /, ""); print; exit }' "$1/CHANGELOG.md" 2>/dev/null)
	printf '%s\n' "$ct_first" | grep -Eqx '[0-9]+\.[0-9]+\.[0-9]+' || return 0
	[ -z "$(git -C "$1" tag -l "v$ct_first" 2>/dev/null)" ] || printf '%s\n' "$ct_first"
}
tagged=$(changelog_tagged "$ROOT")
[ -z "$tagged" ]
record "CHANGELOG.md's first heading is no version whose tag exists" $? \
	"## $tagged is released as v$tagged: add an empty ## Unreleased above it"
CT="$WORK/changelog-tag"
mkdir -p "$CT" && git -C "$CT" init -q && printf '# Changelog\n\n## 1.2.3\n\n- a note\n' >"$CT/CHANGELOG.md" &&
	git -C "$CT" add CHANGELOG.md &&
	GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null git -C "$CT" -c user.name=t -c user.email=t@localhost commit -qm c
ct_untagged=$(changelog_tagged "$CT")
git -C "$CT" tag v1.2.3
ct_tagged=$(changelog_tagged "$CT")
printf '# Changelog\n\n## Unreleased\n\n## 1.2.3\n\n- a note\n' >"$CT/CHANGELOG.md"
ct_reopened=$(changelog_tagged "$CT")
[ -z "$ct_untagged" ] && [ "$ct_tagged" = "1.2.3" ] && [ -z "$ct_reopened" ]
record "the released-heading check fails only on a version heading whose tag exists (scratch repository)" $? \
	"untagged='$ct_untagged' tagged='$ct_tagged' reopened='$ct_reopened'"

# The README's sentence on what needs init names every skill whose Step 0 stops on `scope: none`.
needs_init=$(awk '/^Then, in each project, run `\/pdex:init`/{ on = 1 } on { print } on && /need it\./{ exit }' "$ROOT/README.md")
unnamed=""
for skill_md in "$SKILLS"/*/SKILL.md; do
	grep -qF '`scope: none`' "$skill_md" || continue
	grep -qF '`scope: none` is **not**' "$skill_md" && continue
	skill=${skill_md%/SKILL.md}
	skill=${skill##*/}
	printf '%s\n' "$needs_init" | grep -qF "\`$skill\`" || unnamed="$unnamed $skill"
done
[ -n "$needs_init" ] && [ -z "$unnamed" ]
record "the README's what-needs-init sentence names every skill that stops without a config" $? "unnamed:$unnamed"

# The off switch the README gives is the enabledPlugins entry under the marketplace's own name.
mp_name=$(jq -r '.name // empty' "$ROOT/.claude-plugin/marketplace.json" 2>/dev/null)
[ -n "$mp_name" ] && grep -qF "\`\"enabledPlugins\": { \"pdex@$mp_name\": false }\` in that project's \`.claude/settings.local.json\`" "$ROOT/README.md"
record "the README's per-project off switch is the enabledPlugins entry of the plugin's key" $?

# The slash command refreshes the marketplace listing; the Installed tab or claude plugin update
# updates the installed plugin. No document tells a reader the refresh brings a new version.
mp_refresh=$(grep -rnF '/plugin marketplace update' "$ROOT/README.md" "$ROOT/CONTRIBUTING.md" "$PLUGIN" --include='*.md' 2>/dev/null | grep -v '/CHANGELOG\.md:')
[ -z "$mp_refresh" ]
record "no document names /plugin marketplace update as the way to a new version" $? "$mp_refresh"

# The pair of a hook script includes the spec file beside it.
grep -qE '^\| `hooks/scripts/` \|.*`hooks/scripts/<name>\.md`' "$ROOT/.claude/skills/workspace-review/SKILL.md" 2>/dev/null ||
	[ ! -f "$ROOT/.claude/skills/workspace-review/SKILL.md" ]
record "workspace-review's hooks/scripts/ pair row reads the script's spec file" $?

report_and_exit
