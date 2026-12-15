#!/bin/sh
# render-pack.sh — render one stack-pack template into a project's rule file.
#
# The deterministic half of `init` Step 7 and `update` Steps 2 and 7: substitute every
# {{TOKEN}} from the project's recorded `stackConfig` answers, strip the pack's own
# `<!-- placeholders: … -->` authoring comment, and write the result. It renders; it never
# judges. Every failure is loud, specific and non-zero — the calling skill reads the message,
# fixes the named cause (usually by asking the user for a value) and re-runs.
#
# ── THE KEY → TOKEN MAPPING TABLE IS READ, NOT CARRIED ───────────────────────────────────
# The mapping is not derivable from key names (`framework` → {{E2E_FRAMEWORK}} gains a prefix;
# `authSetupEntrypoint` → {{AUTH_SETUP_ENTRYPOINT}} does not), so it has to be written down —
# but only once. This script parses it out of
#     ../references/config-schema.md   (resolved from this script's own directory)
# at run time, so adding a row there is the whole change. Nothing here needs editing, and the
# two copies that used to be compared by the suite no longer exist. A missing or unparseable
# table is a hard failure (exit $EX_SCHEMA), never a silent render with an empty mapping.
#
# ── Security (CONTRIBUTING invariant #6) ─────────────────────────────────────────────────
# `stackConfig` values are user-controlled strings — repo-relative paths, globs, and whole
# shell commands like `migrateCmd`. They never pass through `sed`, `eval`, or an `sh -c`
# string. They reach awk through the process environment, set by `env NAME=value awk …`
# (argv, never a parsed string), and substitution is literal `index`/`substr` scanning —
# no regex, no escape processing. A value containing `&`, `\`, `/`, quotes or `{{` lands
# byte-exact.
#
# POSIX sh + jq + awk only. No bashisms, no GNU-only flags — runs on macOS BSD userland
# and on Linux. Invocable as `sh render-pack.sh …` as well as directly, so it does not
# depend on the executable bit surviving a marketplace install.

PROG=$(basename "$0")

# ── Exit codes ───────────────────────────────────────────────────────────────────────────
EX_OK=0            # rendered, everything bound
EX_USAGE=1         # bad invocation, or an input/output path that can't be read/written
EX_CONFIG=2        # config missing or not parseable as JSON
EX_NOSTACK=3       # no stackConfig entry for this stack
EX_NOVALUE=4       # a {{TOKEN}} in the template has no mapped/recorded value
EX_TEMPLATE=5      # template corruption: no `## Reviewer`, or no guard comment above it
EX_LEFTOVER=6      # a {{TOKEN}}-shaped sequence survived into the output
EX_UNBOUND=7       # rendered fine, but a rendered `paths:` entry binds no tracked file
EX_SCHEMA=8        # the mapping table in ../references/config-schema.md is missing or unparseable

usage() {
	cat <<EOF
Usage:
  $PROG <stack> --config <workflow.config.json> --template <pack.md> --out <path>
        [--check-paths] [--format] [--project-root <dir>]
  $PROG --help

Renders one stack pack: substitutes its {{TOKEN}}s from <config>'s stackConfig.<stack>,
strips the pack's own <!-- placeholders: ... --> authoring comment, writes <path>.

A CRLF template is valid input: the carriage returns are dropped on the way in, so a template
from an autocrlf clone renders exactly what its LF twin renders. THE OUTPUT IS ALWAYS LF.

A value lands byte-exact, with exactly one exception: an occurrence inside a single-quoted
scalar in the FRONTMATTER (e.g. the template's "  - '{{E2E_DIR}}/**'") has its apostrophes
doubled, which is YAML's escape for that context — otherwise a value like apps/o'brien
closes the quote early and writes frontmatter that does not parse, with exit $EX_OK.
"Inside a single-quoted scalar" means literally between an opening quote and that scalar's
closing quote, where an OPENING quote is one preceded on its line by either
  (a) nothing but indentation, a "-" list marker and/or a "key:"    — the block forms, or
  (b) a "key: [" flow sequence, with the quote directly after the "[" or after an item ","
      (e.g. paths: ['{{E2E_DIR}}/**', '{{E2E_DIR}}/fixtures/**']).
An apostrophe in frontmatter PROSE (description: the team's {{TOKEN}}) opens nothing, and
neither does a bracket in prose (description: [note] the team's {{TOKEN}}), so an occurrence
after either is left byte-exact like any other. Occurrences in the body are never rewritten.
--check-paths reverses the escape before it tests an entry, so what git sees is the glob the
config actually recorded.

Arguments:
  <stack>, --stack <name>   Stack name — the stackConfig key and the mapping-table row set.
  --config <path>           The project's .claude/workflow.config.json.
  --template <path>         The pack template (skills/init/stacks/<stack>.md).
  --out <path>              Where to write the rendered rule. Parent dirs are created. A
                            symbolic link there, dangling or not, is refused with exit $EX_USAGE.
                            Point it at a scratch path for update Step 2's diff render —
                            same render, different destination, no special mode.
  --check-paths             After rendering, check each frontmatter 'paths:' entry with
                            git ls-files -- ':(glob)<entry>' in --project-root. Both YAML list
                            forms are read: the block list and the flow sequence
                            (paths: ['a/**', 'b/*.ts']), whose items split on commas outside a
                            quoted scalar, so a brace glob stays one entry. Each unbound entry is
                            annotated with the {{TOKEN}} that fed it, or marked literal; the final
                            're-ask:' line names the tokens whose every entry is unbound, which is
                            the set worth putting back to the user (or 'none').
  --format                  Run the project's commands.formatFile (with runner) on the render
                            when commands.formatExtensions lists .md. It runs on a copy in a
                            temp directory under <project-root>/.claude/rules/, with
                            <project-root> as the working directory, so the formatter's config
                            and ignore rules resolve as they do for the installed file. The
                            formatted text is what lands at --out, scratch or not, so a scratch
                            render compares equal to an install of the same render. A formatter
                            that exits non-zero leaves the render unformatted, and that is
                            reported, not a failure.
  --project-root <dir>      Required with --check-paths or --format. No cwd is ever assumed.
  --help                    This text.

Exit codes:
  $EX_OK  rendered; every token bound, every checked path bound
  $EX_USAGE  usage error, or an input file that can't be read / an output that can't be written
  $EX_CONFIG  --config missing or not valid JSON (the jq error is quoted)
  $EX_NOSTACK  no stackConfig entry for <stack> (the stacks that do have one are listed)
  $EX_NOVALUE  a {{TOKEN}} in the template has no recorded value (each is listed with the
     stackConfig key that feeds it — ask for those, record them, re-run)
  $EX_TEMPLATE  template corruption: missing '## Reviewer' or its guard comment. Nothing is written
  $EX_LEFTOVER  a {{TOKEN}}-shaped sequence survived into the output (self-check)
  $EX_UNBOUND  WARNING, not a failure: the output is written and correct, but one or more
     rendered 'paths:' entries bind no tracked file. A brand-new repo legitimately
     matches nothing — the calling skill owns that conversation.
  $EX_SCHEMA  the key -> token mapping table could not be read from
     ../references/config-schema.md (missing file, or no rows in the expected shape).

Success writes a summary to stdout: one line per concern (tokens, authoring comment, paths).
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }


# Both lookups walk $STACK_ROWS (this stack's rows, built once below) and ANSWER IN VARIABLES
# rather than on stdout: each is called once per token or per recorded key, and a `$(…)` capture
# forks a subshell every time. The loop reads a here-document, not a pipeline, which is what lets
# an assignment inside it survive — piping into `while` would put it in a subshell and lose it.

# row_for_token <TOKEN> — sets RP_KEY and RP_KIND; returns 1 if the token is unmapped.
row_for_token() {
	RP_KEY=""
	RP_KIND=""
	while read -r m_key m_token m_kind; do
		if [ "$m_token" = "$1" ]; then
			RP_KEY=$m_key
			RP_KIND=$m_kind
			return 0
		fi
	done <<EOF
$STACK_ROWS
EOF
	return 1
}

# key_facts <key> — sets RP_STATE (set|null), RP_TYPE and RP_LEN from $KEY_FACTS; returns 1 when
# the key is not recorded at all. Same variable-answer reason as the two lookups above, but the
# saving here is jq processes rather than subshells: presence, type and array length were three
# separate `jq … "$config"` runs PER TOKEN, all answerable from one pass over stackConfig.
key_facts() {
	RP_STATE=""
	RP_TYPE=""
	RP_LEN=0
	while read -r f_state f_type f_len f_key; do
		if [ "$f_key" = "$1" ]; then
			RP_STATE=$f_state
			RP_TYPE=$f_type
			RP_LEN=$f_len
			return 0
		fi
	done <<EOF
$KEY_FACTS
EOF
	return 1
}

# token_for_key <key> — sets RP_TOKEN; returns 1 if the key maps to no token.
token_for_key() {
	RP_TOKEN=""
	while read -r m_key m_token m_kind; do
		if [ "$m_key" = "$1" ]; then
			RP_TOKEN=$m_token
			return 0
		fi
	done <<EOF
$STACK_ROWS
EOF
	return 1
}

# ── Arguments ────────────────────────────────────────────────────────────────────────────
stack=""
config=""
template=""
out=""
check_paths=0
format=0
project_root=""

need_value() {
	[ "$1" -ge 2 ] || { err "$2 needs a value"; usage >&2; exit $EX_USAGE; }
}

while [ $# -gt 0 ]; do
	case "$1" in
		--help|-h) usage; exit $EX_OK ;;
		--stack) need_value $# "--stack"; stack="$2"; shift 2 ;;
		--config) need_value $# "--config"; config="$2"; shift 2 ;;
		--template) need_value $# "--template"; template="$2"; shift 2 ;;
		--out) need_value $# "--out"; out="$2"; shift 2 ;;
		--project-root) need_value $# "--project-root"; project_root="$2"; shift 2 ;;
		--check-paths) check_paths=1; shift ;;
		--format) format=1; shift ;;
		--) shift ;;
		-*) err "unknown option: $1"; usage >&2; exit $EX_USAGE ;;
		*)
			if [ -z "$stack" ]; then
				stack="$1"; shift
			else
				err "unexpected argument: $1"; usage >&2; exit $EX_USAGE
			fi
			;;
	esac
done

missing_args=""
[ -n "$stack" ] || missing_args="$missing_args <stack>"
[ -n "$config" ] || missing_args="$missing_args --config"
[ -n "$template" ] || missing_args="$missing_args --template"
[ -n "$out" ] || missing_args="$missing_args --out"
if [ -n "$missing_args" ]; then
	err "missing required argument(s):$missing_args"
	usage >&2
	exit $EX_USAGE
fi
if [ "$check_paths" -eq 1 ] && [ -z "$project_root" ]; then
	err "--check-paths requires --project-root <dir> (this script assumes no cwd)"
	exit $EX_USAGE
fi
if [ "$format" -eq 1 ] && [ -z "$project_root" ]; then
	err "--format requires --project-root <dir> (this script assumes no cwd)"
	exit $EX_USAGE
fi
if [ -n "$project_root" ] && [ ! -d "$project_root" ]; then
	err "--project-root is not a directory: $project_root"
	exit $EX_USAGE
fi
if [ -L "$out" ]; then
	err "cannot write the output file: $out is a symbolic link"
	exit $EX_USAGE
fi

command -v jq >/dev/null 2>&1 || { err "jq is required and was not found on PATH"; exit $EX_USAGE; }

# ── The mapping table ────────────────────────────────────────────────────────────────────
# Columns: <stack> <configKey> <TOKEN, without braces> <kind: scalar|yamllist>
# Parsed once, here, from the reference doc's markdown table — the single source of truth for
# this mapping. Loaded at top level rather than inside the accessor because both call sites use
# it in a pipeline, where an `exit` would end only the subshell and let the render continue with
# no mapping at all.
SCHEMA_DOC="$(dirname "$0")/../references/config-schema.md"

if [ ! -f "$SCHEMA_DOC" ]; then
	err "mapping table not found: $SCHEMA_DOC"
	err "  this script reads it from the reference doc next to it — is the install complete?"
	exit $EX_SCHEMA
fi

MAPPING_ROWS=$(tr -d '\r' < "$SCHEMA_DOC" | sed -n \
	's/^|[[:blank:]]*`\([a-z0-9-][a-z0-9-]*\)`[[:blank:]]*|[[:blank:]]*`\([A-Za-z0-9][A-Za-z0-9]*\)`[[:blank:]]*|[[:blank:]]*`[{][{]\([A-Z0-9_][A-Z0-9_]*\)[}][}]`[[:blank:]]*|[[:blank:]]*`\([a-z][a-z]*\)`[[:blank:]]*|.*$/\1 \2 \3 \4/p')

if [ -z "$MAPPING_ROWS" ]; then
	err "no mapping rows parsed from $SCHEMA_DOC"
	err "  the table is there but unreadable, or its shape changed — tabs and CRs are tolerated"
	err "  expected rows shaped: | \`<stack>\` | \`<configKey>\` | \`{{TOKEN}}\` | \`scalar|yamllist\` |"
	exit $EX_SCHEMA
fi

mapping_table() { printf '%s\n' "$MAPPING_ROWS"; }

# This stack's rows only, as `<key> <TOKEN> <kind>` — the whole input to both lookups above, so
# neither has to re-filter the full table on every call. Empty when the table has no row for
# <stack>, which surfaces below as every token being unmapped.
STACK_ROWS=$(mapping_table | awk -v s="$stack" '$1 == s { print $2, $3, $4 }')


[ -f "$template" ] || { err "cannot read template: $template"; exit $EX_USAGE; }

# ── Config ───────────────────────────────────────────────────────────────────────────────
if [ ! -f "$config" ]; then
	err "cannot read config: $config"
	err "  (init writes .claude/workflow.config.json; run /pdex:init first)"
	exit $EX_CONFIG
fi
jq_error=$(jq empty "$config" 2>&1)
if [ $? -ne 0 ]; then
	err "config is not valid JSON: $config"
	err "  jq: $jq_error"
	exit $EX_CONFIG
fi

has_stack=$(jq -r --arg s "$stack" 'if ((.stackConfig? // {}) | type) == "object" and ((.stackConfig? // {}) | has($s)) then "1" else "0" end' "$config")
if [ "$has_stack" != "1" ]; then
	known=$(jq -r '(.stackConfig? // {}) | if type == "object" then (keys | join(", ")) else "" end' "$config" 2>/dev/null)
	err "no stackConfig entry for stack '$stack' in $config"
	if [ -n "$known" ]; then
		err "  stacks that do have one: $known"
	else
		err "  this config has no stackConfig entries at all"
	fi
	err "  add stackConfig.$stack (see skills/init/references/config-schema.md) and re-run"
	exit $EX_NOSTACK
fi

# ── Scratch space + the awk programs ────────────────────────────────────────────────────
TMP=$(mktemp -d "${TMPDIR:-/tmp}/render-pack.XXXXXX") || { err "cannot create a temp dir"; exit $EX_USAGE; }
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

# Strip the pack's OWN authoring comment — the one that opens the file — and nothing else.
# Anchored at NR==1 so the guard comment above `## Reviewer` (and any other comment in the
# body) survives untouched. A sed range can't do this: its end address is only tested on
# lines after the start, so a single-line comment would swallow the rest of the file.
#
# It is also the ONE place a carriage return is dropped. A template from an autocrlf clone ends
# every line `\r\n`, so the `^## Reviewer$` integrity check below fails on the `\r` and the pack is
# reported CORRUPT — on such a checkout `init` could render nothing at all. Every later stage reads
# `$TMP/stripped` rather than the template, so normalizing here covers the integrity check, the
# token scan, the substitution and the `paths:` reader in one place. The consequence, deliberate and
# stated in --help: THE RENDERED OUTPUT IS ALWAYS LF, so a CRLF template and its LF twin render
# byte-identical files.
cat >"$TMP/strip.awk" <<'AWK'
{ sub(/\r$/, "", $0) }
NR == 1 && /^<!-- placeholders:/ { inc = 1 }
inc { if (/-->/) inc = 0; next }
{ print }
AWK

# Literal, single-pass, order-independent substitution. At each position it takes the
# EARLIEST matching token and never rescans what it emitted, so a value that itself contains
# a {{TOKEN}} sequence is left alone. index/substr only — no regex, no escape processing.
#
# ONE EXCEPTION, AND IT IS THE ONLY PLACE A VALUE IS NOT BYTE-EXACT: a token occurrence that
# sits inside a single-quoted scalar in the FRONTMATTER (`  - '{{E2E_DIR}}/**'`) has its
# apostrophes doubled, which is YAML's own escape for a single-quoted scalar. Without it a
# value like `apps/o'brien` closes the quote early and the pack renders frontmatter that does
# not parse — silently, with exit 0, since nothing downstream reads YAML. Body occurrences are
# untouched, so a rule's prose still carries the value byte for byte.
#
# "Inside a single-quoted scalar" is decided by the ENCLOSING PAIR, not by parity. Counting any
# apostrophe earlier on the line made `description: the team's {{E2E_DIR}}` — prose, in a plain
# unquoted scalar, where `''` is two apostrophes and not an escape — double the value's quote and
# write the wrong bytes with exit 0, the same silent-corruption shape the escape exists to prevent.
# So the occurrence has to sit after an unclosed `'` that OPENS a value (nothing but indentation, a
# `-` list marker and/or a `key:` before it) and before that scalar's closing `'`.
cat >"$TMP/subst.awk" <<'AWK'
BEGIN {
	n = ENVIRON["RP_N"] + 0
	for (i = 1; i <= n; i++) {
		tok[i] = "{{" ENVIRON["RP_TOK_" i] "}}"
		val[i] = ENVIRON["RP_VAL_" i]
	}
	fm = 0
}
# The position of the single-quote that is still open at the end of s, or 0. A `''` inside an
# open scalar is YAML's escaped apostrophe and does not close it.
function open_quote(s,   k, L, opos, inq) {
	L = length(s); opos = 0; inq = 0
	for (k = 1; k <= L; k++) {
		if (substr(s, k, 1) != "'") continue
		if (!inq) { inq = 1; opos = k }
		else if (substr(s, k + 1, 1) == "'") k++
		else { inq = 0; opos = 0 }
	}
	return opos
}
# Does a quote CLOSE a scalar somewhere in s? Same escaped-pair rule.
function closes(s,   k, L) {
	L = length(s)
	for (k = 1; k <= L; k++) {
		if (substr(s, k, 1) != "'") continue
		if (substr(s, k + 1, 1) == "'") k++
		else return 1
	}
	return 0
}
# What may stand between the start of a line and the quote that OPENS a value: indentation, a
# list marker, a mapping key, or both — or, for a FLOW sequence, the `[` that opens it and the `,`
# that separates its items. `paths: ['{{TOK}}/**']` is the same quoted scalar the block form
# writes, and missing it rendered frontmatter that does not parse at exit 0, which is exactly the
# silent corruption the escape exists to prevent. Anything else — prose — means the apostrophe is a
# word's, and a scalar it never opened cannot be escaped into: the flow test needs BOTH an opening
# `[` at the head of the line (after an optional list marker and key) AND the quote sitting
# directly after that `[` or after an item `,`, so `description: [note] Bob's {{TOK}}` still
# escapes nothing.
function opens_value(p) {
	return (p ~ /^[ \t]*$/) \
		|| (p ~ /^[ \t]*-[ \t]*$/) \
		|| (p ~ /^[ \t]*[^ \t]+:[ \t]*$/) \
		|| (p ~ /^[ \t]*-[ \t]*[^ \t]+:[ \t]*$/) \
		|| ((p ~ /^[ \t]*(-[ \t]*)?([^ \t]+:)?[ \t]*\[/) && (p ~ /[[,][ \t]*$/))
}
function in_single_quoted(before, after,   opos) {
	opos = open_quote(before)
	if (opos == 0) return 0
	if (!opens_value(substr(before, 1, opos - 1))) return 0
	return closes(after)
}
{
	line = $0
	# Frontmatter state — consulted for the quoting rule only, never for substitution itself.
	if (NR == 1 && line == "---") fm = 1
	else if (fm && line ~ /^---[ \t]*$/) fm = 0
	consumed = ""
	out = ""
	while (1) {
		best = 0; bestpos = 0
		for (i = 1; i <= n; i++) {
			p = index(line, tok[i])
			if (p > 0 && (bestpos == 0 || p < bestpos)) { bestpos = p; best = i }
		}
		if (best == 0) break
		prefix = substr(line, 1, bestpos - 1)
		rest = substr(line, bestpos + length(tok[best]))
		v = val[best]
		# Both sides are TEMPLATE text: a quote that arrived inside a substituted value is data,
		# and letting it decide the next occurrence's context would make one value rewrite another.
		if (fm && in_single_quoted(consumed prefix, rest)) gsub(/'/, "''", v)
		out = out prefix v
		consumed = consumed prefix tok[best]
		line = rest
	}
	print out line
}
AWK

# Pull the frontmatter `paths:` entries out of a RENDERED file, unquoted, one per line — from
# EITHER YAML list form, since a pack may be written in either and --check-paths has to see both.
# Unquoting a single-quoted entry means collapsing `''` back to `'` as well — YAML's escape,
# which subst.awk (and yamllist.jq) write. Reading `src/o''dd/**` back out verbatim tests a
# glob nobody ever wrote and reports a correctly-rendered pack as unbound. One unquote()
# serves both forms, so the two readings cannot drift apart.
cat >"$TMP/paths.awk" <<'AWK'
function unquote(s,   f, l) {
	sub(/^[ \t]+/, "", s)
	sub(/[ \t]+$/, "", s)
	if (length(s) >= 2) {
		f = substr(s, 1, 1); l = substr(s, length(s), 1)
		if (f == l && (f == "'" || f == "\"")) {
			s = substr(s, 2, length(s) - 2)
			if (f == "'") gsub(/''/, "'", s)
		}
	}
	return s
}
function put(s) { s = unquote(s); if (s != "") print s }
NR == 1 { if ($0 != "---") exit 0; fm = 1; next }
fm && /^---[ \t]*$/ { exit 0 }
# FLOW FORM: `paths: ['{{TOK}}/**', 'src/x/*.ts']`, the same list one line shorter. It was
# INVISIBLE here — the block rule below needs `paths:` alone on its line, so a flow sequence
# yielded no entries at all, --check-paths reported `0 bound / 0 unbound`, and a pack whose globs
# bind nothing passed at exit 0. That is the same silent-success shape the check exists to catch,
# reached by writing valid YAML the other way.
#
# Items are split on commas OUTSIDE a quoted scalar, so a brace glob (`'{a,b}/**'`) stays ONE
# entry rather than becoming two that bind nothing; a `]` inside a quoted scalar is data for the
# same reason. That is bounded, single-line tracking over the renderer's OWN output, not
# shell-command parsing.
#
# YAML's escaped apostrophe (`''`) needs no case of its own here, and adding one is dead code: an
# escape is a PAIR, so it leaves the quote parity — and therefore the inside/outside state at every
# position a comma or `]` could occupy — exactly as correct pairing would. The escape is collapsed
# once, in unquote(), on the text that was accumulated verbatim.
fm && /^paths:[ \t]*\[/ {
	s = $0
	sub(/^paths:[ \t]*\[/, "", s)
	item = ""; q = ""
	L = length(s)
	for (i = 1; i <= L; i++) {
		c = substr(s, i, 1)
		if (q != "") {
			if (c == q) q = ""
			item = item c
			continue
		}
		if (c == "'" || c == "\"") { q = c; item = item c; continue }
		if (c == ",") { put(item); item = ""; continue }
		if (c == "]") { put(item); item = ""; break }
		item = item c
	}
	# An unterminated flow sequence is malformed YAML, but whatever it named is still worth
	# checking: reporting nothing there is how the invisible-entry bug looked.
	if (item != "") put(item)
	next
}
fm && /^paths:[ \t]*$/ { inp = 1; next }
fm && inp && /^[ \t]*-[ \t]/ {
	s = $0
	sub(/^[ \t]*-[ \t]*/, "", s)
	put(s)
	next
}
fm && inp && /^[^ \t-]/ { inp = 0 }
AWK

# Render a JSON array of globs as a YAML list block: two-space indent, one single-quoted
# item per line. A literal apostrophe inside an item is doubled, per YAML's single-quoted
# scalar rule — without that a quote-bearing glob renders frontmatter that doesn't parse.
# It lives in its own file so the apostrophes stay literal (a quoted heredoc), rather than
# fighting shell quoting inline.
cat >"$TMP/yamllist.jq" <<'JQ'
def q: gsub("'"; "''");
.stackConfig[$s][$k][] | "  - '" + (tostring | q) + "'"
JQ

# ── Strip the authoring comment ─────────────────────────────────────────────────────────
if head -1 "$template" | grep -q '^<!-- placeholders:'; then
	comment_stripped=yes
else
	comment_stripped=no
fi
awk -f "$TMP/strip.awk" "$template" >"$TMP/stripped" || {
	err "failed to read template: $template"
	exit $EX_USAGE
}

# ── Template integrity: the `## Reviewer` contract (CONTRIBUTING invariant #5) ──────────
# /pdex:review parses these two lines verbatim out of the project's rendered copy
# to decide which reviewer agents to launch. A template that has lost them is corrupt and
# must never be rendered — a rule file without them silently loses its reviewers.
heading_line=$(grep -n '^## Reviewer$' "$TMP/stripped" | head -1 | cut -d: -f1)
if [ -z "$heading_line" ]; then
	err "template is corrupt: no exact '## Reviewer' heading in $template"
	err "  /pdex:review parses that heading verbatim; refusing to render. Nothing was written."
	exit $EX_TEMPLATE
fi
if [ "$heading_line" -lt 2 ]; then
	guard=""
else
	guard=$(awk -v n="$((heading_line - 1))" 'NR == n { print; exit }' "$TMP/stripped")
fi
case "$guard" in
	*pdex:review*) : ;;
	*)
		err "template is corrupt: no guard comment directly above '## Reviewer' in $template"
		err "  line $((heading_line - 1)) is: ${guard:-<blank or start of file>}"
		err "  refusing to render. Nothing was written."
		exit $EX_TEMPLATE
		;;
esac

# `set|null <type> <array length> <key>` for every key recorded under this stack. A stackConfig that
# is not an object yields nothing, so every token reads as unrecorded — the same answer the
# per-token `has($k)` gave when jq errored on it.
#
# The KEY GOES LAST because `read` puts the unsplit remainder in its final variable, and these keys
# are user-written JSON: a key spelled `e2eDir extra` would otherwise shift every field left and
# answer for the key `e2eDir`, reporting a recorded value as absent — or a wrong type for it.
KEY_FACTS=$(jq -r --arg s "$stack" '
	(.stackConfig[$s] // {}) as $sc
	| if ($sc | type) != "object" then empty
	  else
	    $sc
	    | keys_unsorted[] as $k
	    | ($sc[$k] | type) as $t
	    | "\(if $sc[$k] == null then "null" else "set" end) \($t) \(if $t == "array" then ($sc[$k] | length) else 0 end) \($k)"
	  end
' "$config" 2>/dev/null)

# ── Resolve every token the template uses ───────────────────────────────────────────────
tokens=$(grep -oE '\{\{[A-Z0-9_]+\}\}' "$TMP/stripped" | tr -d '{}' | sort -u)

# The same set space-separated and space-delimited, for `case` membership tests below — the
# template's token set is the answer to two later questions that each used to re-read a file.
tokens_flat=""
for token in $tokens; do
	tokens_flat="$tokens_flat $token"
done

set --
n=0
unresolved=""
for token in $tokens; do
	if ! row_for_token "$token"; then
		unresolved="$unresolved  {{$token}} — no config key maps to this token for stack '$stack'
      (references/config-schema.md needs a row for it — or its row is there but did not
      parse: check the four backticked cells and the `Renders as` column,
       or the template uses a token this pack does not own)
"
		continue
	fi
	key=$RP_KEY
	kind=$RP_KIND

	if ! key_facts "$key" || [ "$RP_STATE" != "set" ]; then
		unresolved="$unresolved  {{$token}} — fed by config key stackConfig.$stack.$key (absent or null)
"
		continue
	fi

	shape=$RP_TYPE

	if [ "$kind" = "yamllist" ]; then
		if [ "$shape" != "array" ]; then
			unresolved="$unresolved  {{$token}} — config key stackConfig.$stack.$key must be a JSON array of glob strings, got $shape
"
			continue
		fi
		count=$RP_LEN
		if [ "$count" = "0" ]; then
			unresolved="$unresolved  {{$token}} — config key stackConfig.$stack.$key is an empty array; a paths: block needs at least one entry
"
			continue
		fi
		# The token sits alone on its own line inside the frontmatter, so the block
		# carries no trailing newline of its own (command substitution strips it).
		value=$(jq -r --arg s "$stack" --arg k "$key" -f "$TMP/yamllist.jq" "$config")
	else
		case "$shape" in
			array|object)
				unresolved="$unresolved  {{$token}} — config key stackConfig.$stack.$key must be a scalar, got $shape
"
				continue
				;;
		esac
		value=$(jq -r --arg s "$stack" --arg k "$key" '.stackConfig[$s][$k] | tostring' "$config")
	fi

	n=$((n + 1))
	set -- "$@" "RP_TOK_$n=$token" "RP_VAL_$n=$value"
done

if [ -n "$unresolved" ]; then
	unresolved_count=$(printf '%s' "$unresolved" | grep -c '^  {{')
	err "cannot render '$stack': $unresolved_count token(s) have no recorded value."
	printf '%s' "$unresolved" >&2
	err "Ask for those values, record them under stackConfig.$stack, and re-run. Nothing was written."
	exit $EX_NOVALUE
fi

# A recorded key the template no longer uses is a WARNING, never an error: a pack may have
# dropped a placeholder between versions, and the stale answer is harmless.
warnings=""
# Read line by line, not `for key in $(…)`: that splits on whitespace, so a key spelled
# `e2eDir extra` warned about a `stackConfig.<stack>.extra` nobody ever wrote while saying nothing
# about the key that is actually there. (A key containing a NEWLINE is still unrepresentable here;
# it would arrive as two names that each warn.)
while IFS= read -r key; do
	[ -n "$key" ] || continue
	token_for_key "$key"
	wtoken=$RP_TOKEN
	if [ -z "$wtoken" ]; then
		warnings="${warnings}warning: recorded but unused: stackConfig.$stack.$key maps to no token in references/config-schema.md's mapping table
"
	else
		case "$tokens_flat " in
			*" $wtoken "*) ;;
			*) warnings="${warnings}warning: recorded but unused: stackConfig.$stack.$key -> {{$wtoken}}, which this template does not contain
" ;;
		esac
	fi
done <<EOF
$(jq -r --arg s "$stack" '.stackConfig[$s] | if type == "object" then keys[] else empty end' "$config" 2>/dev/null)
EOF

# ── Substitute ──────────────────────────────────────────────────────────────────────────
set -- "$@" "RP_N=$n"
env "$@" awk -f "$TMP/subst.awk" "$TMP/stripped" >"$TMP/rendered"
if [ $? -ne 0 ]; then
	err "substitution failed while rendering $template"
	exit $EX_USAGE
fi

# ── --format ────────────────────────────────────────────────────────────────────────────
# A file this script writes never reaches the format hook (Edit and Write only), so an
# unformatted pack fails the project's format check (CONTRIBUTING invariant 8). The copy is
# formatted inside .claude/rules/ rather than at --out, because a scratch --out outside the project
# would pick up no formatter config: update Step 2 would then diff a formatted install against an
# unformatted render and offer every reformatted line as a template gain. The command is built as
# positional parameters, as lint-format-file.sh builds it (CONTRIBUTING invariant 6).
cp "$TMP/rendered" "$TMP/final"
formatted="not requested (--format off)"
if [ "$format" -eq 1 ]; then
	runner=$(jq -r '.runner // empty' "$config")
	format_cmd=$(jq -r '.commands.formatFile // empty' "$config")
	md=0
	for e in $(jq -r '.commands.formatExtensions // [] | join(" ")' "$config"); do
		[ "$e" = ".md" ] && md=1
	done
	if [ -z "$format_cmd" ]; then
		formatted="skipped (no commands.formatFile)"
	elif [ "$md" -eq 0 ]; then
		formatted="skipped (commands.formatExtensions does not list .md)"
	else
		root_abs=$(cd "$project_root" && pwd -P)
		# A folder made here only to hold the copy is removed on exit unless --out landed in it.
		made_claude=0 made_rules=0
		[ -d "$root_abs/.claude" ] || made_claude=1
		[ -d "$root_abs/.claude/rules" ] || made_rules=1
		mkdir -p "$root_abs/.claude/rules" 2>/dev/null
		FMT=$(mktemp -d "$root_abs/.claude/rules/.render-pack.XXXXXX") || {
			err "cannot create a temp dir under $root_abs/.claude/rules"
			exit $EX_USAGE
		}
		trap 'rm -rf "$TMP" "$FMT"
			[ "$made_rules" -eq 0 ] || rmdir "$root_abs/.claude/rules" 2>/dev/null
			[ "$made_claude" -eq 0 ] || rmdir "$root_abs/.claude" 2>/dev/null' EXIT HUP INT TERM
		cp "$TMP/rendered" "$FMT/$stack.md"
		set -f
		set -- $runner
		for word in $format_cmd; do
			if [ "$word" = "{file}" ]; then
				set -- "$@" "$FMT/$stack.md"
			else
				set -- "$@" "$word"
			fi
		done
		set +f
		(cd "$root_abs" && "$@") >"$TMP/format-out" 2>&1
		rc=$?
		if [ "$rc" -eq 0 ]; then
			cp "$FMT/$stack.md" "$TMP/final"
			formatted="yes ($format_cmd)"
		else
			formatted="failed (exit $rc), so the render is written unformatted: $(tr '\n' ' ' <"$TMP/format-out" | cut -c1-200)"
		fi
	fi
fi

out_dir=$(dirname "$out")
mkdir -p "$out_dir" 2>/dev/null
if [ ! -d "$out_dir" ]; then
	err "cannot create the output directory: $out_dir"
	exit $EX_USAGE
fi
cp "$TMP/final" "$out"
if [ $? -ne 0 ]; then
	err "cannot write the output file: $out"
	exit $EX_USAGE
fi

# ── Belt-and-braces self-check ──────────────────────────────────────────────────────────
# Token-shaped means {{UPPERCASE_WITH_DIGITS}} — the shape a pack placeholder actually has.
# A value carrying a lowercase {{mustache}} of its own is left alone and is not a leftover.
leftover=$(grep -oE '\{\{[A-Z0-9_]+\}\}' "$out" | sort -u | tr '\n' ' ')
if [ -n "$leftover" ]; then
	err "a {{TOKEN}}-shaped sequence survived into $out: $leftover"
	err "  the file was written; it is not usable as a rule until this is fixed."
	exit $EX_LEFTOVER
fi

# ── Summary ─────────────────────────────────────────────────────────────────────────────
# Every {{TOKEN}} occurrence in one pass. The per-token `grep -oF | wc -l` counted the same file
# once per token for a total that is just the count of the pattern $tokens was derived from.
occurrences=$(awk '{
	s = $0
	while (match(s, /\{\{[A-Z0-9_]+\}\}/)) { c++; s = substr(s, RSTART + RLENGTH) }
} END { print c + 0 }' "$TMP/stripped")
token_list=${tokens_flat# }
[ -n "$token_list" ] || token_list="none"

echo "stack: $stack"
echo "template: $template"
echo "output: $out"
echo "tokens substituted: $n distinct, $occurrences occurrence(s): $token_list"
echo "authoring comment stripped: $comment_stripped"
echo "formatted: $formatted"
[ -n "$warnings" ] && printf '%s' "$warnings"

# ── --check-paths ───────────────────────────────────────────────────────────────────────
if [ "$check_paths" -ne 1 ]; then
	echo "paths checked: not requested (--check-paths off)"
	exit $EX_OK
fi

if ! command -v git >/dev/null 2>&1; then
	echo "paths checked: skipped (git not found on PATH)"
	exit $EX_OK
fi
# Skip the whole check when nothing is tracked at all: a brand-new repo, or not a repo.
# There is nothing to validate against, and every entry would report as unbound.
if [ -z "$(git -C "$project_root" ls-files 2>/dev/null | head -1)" ]; then
	echo "paths checked: skipped (git ls-files lists nothing in $project_root — not a git repo, or nothing tracked yet)"
	exit $EX_OK
fi

# The TEMPLATE's entries, read by the same awk in the same order, so entry i of one file is entry i
# of the other with its {{TOKEN}}s still visible. That pairing is what separates an unbound entry a
# caller can act on from one it cannot: a literal glob has no token to re-ask, and a token that
# bound a sibling entry in this same render is already proven right. Substitution rewrites text
# within a line and never adds or removes a list entry, so the counts agree; the one shape that
# could break that (a value carrying a newline) is caught below rather than silently mispairing.
# $TMP/stripped, never $template: paths.awk requires the frontmatter to open on line 1, which it
# does only after the authoring comment above it is gone. $TMP/rendered, never $out: a formatter
# may requote or reflow the frontmatter, and the pairing is by entry order.
awk -f "$TMP/paths.awk" "$TMP/stripped" >"$TMP/tpl-paths"
awk -f "$TMP/paths.awk" "$TMP/rendered" >"$TMP/paths"
bound=0
unbound=0
: >"$TMP/status"
while IFS= read -r entry; do
	[ -n "$entry" ] || continue
	# The entry is passed as one argv element, never spliced into a command string.
	# `:(glob)` is git's pathspec magic for real glob semantics, where `**` spans
	# directories — plain fnmatch `*` does not.
	if [ -n "$(git -C "$project_root" ls-files -- ":(glob)$entry" 2>/dev/null | head -1)" ]; then
		bound=$((bound + 1))
		echo B >>"$TMP/status"
	else
		unbound=$((unbound + 1))
		echo U >>"$TMP/status"
	fi
done <"$TMP/paths"

echo "paths checked: $bound bound / $unbound unbound"
if [ "$unbound" -gt 0 ]; then
	awk -v TPL="$TMP/tpl-paths" -v RND="$TMP/paths" -v ST="$TMP/status" -v ROOT="$project_root" \
		-v BOUND="$bound" '
	function tokens(str, arr,   n) {
		n = 0
		while (match(str, /\{\{[A-Z0-9_]+\}\}/)) {
			arr[++n] = substr(str, RSTART + 2, RLENGTH - 4)
			str = substr(str, RSTART + RLENGTH)
		}
		return n
	}
	function note(i,   k, j, tk, names, every) {
		k = tokens(TPLE[i], tk)
		if (k == 0) return " [literal entry — no token feeds it, so there is nothing to re-ask]"
		names = ""; every = 1
		for (j = 1; j <= k; j++) {
			names = names (names == "" ? "" : " and ") "{{" tk[j] "}}"
			if (!(tk[j] in bound)) every = 0
		}
		if (every) return " [from " names ", which binds another entry in this pack]"
		return " [from " names "]"
	}
	BEGIN {
		while ((getline line < TPL) > 0) TPLE[++nt] = line
		while ((getline line < RND) > 0) RNDE[++nr] = line
		while ((getline line < ST) > 0) STAT[++ns] = line
		mismatch = (nt != nr || nr != ns)
		if (!mismatch)
			for (i = 1; i <= nr; i++) {
				k = tokens(TPLE[i], tk)
				for (j = 1; j <= k; j++) {
					if (!(tk[j] in seen)) { seen[tk[j]] = 1; order[++no] = tk[j] }
					if (STAT[i] == "B") bound[tk[j]] = 1; else unb[tk[j]] = 1
				}
			}
		else
			for (i = 1; i <= nt; i++) {
				k = tokens(TPLE[i], tk)
				for (j = 1; j <= k; j++)
					if (!(tk[j] in seen)) { seen[tk[j]] = 1; order[++no] = tk[j]; unb[tk[j]] = 1 }
			}
		print "warning: these rendered paths: entries bind no tracked file in " ROOT ":"
		for (i = 1; i <= nr; i++)
			if (STAT[i] == "U")
				print "warning:   - " RNDE[i] (mismatch ? "" : note(i))
		if (BOUND == 0)
			print "warning: no entry binds a file, so the rule never loads."
		else
			print "warning: the rule still loads for its " BOUND " bound entr" (BOUND == 1 ? "y" : "ies") \
				"; the entries above match nothing."
		print "warning: a path not created yet legitimately matches nothing; otherwise the entry, or the"
		print "warning: token feeding it, is wrong."
		if (mismatch)
			print "warning: template and render disagree on entry count (" nt + 0 " vs " nr + 0 \
				") — every frontmatter token is listed below rather than none."
		reask = ""
		for (i = 1; i <= no; i++)
			if ((order[i] in unb) && !(order[i] in bound))
				reask = reask (reask == "" ? "" : " ") order[i]
		print "re-ask: " (reask == "" ? "none" : reask)
	}' </dev/null
	exit $EX_UNBOUND
fi

echo "re-ask: none"
exit $EX_OK
