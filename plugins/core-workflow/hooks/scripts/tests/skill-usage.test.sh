#!/bin/sh
# tools/skill-usage.sh — the repo-local audit of which skills actually get invoked.
#
# The tool lives at the repo root, outside the shipped plugin, for the reason the
# workspace-review skill does. Its test lives here anyway, because run-all.sh is the one
# command CONTRIBUTING tells you to run — a check nothing runs is not a ratchet. It no-ops
# in a consumer, where the tool is absent.
#
# What is worth asserting is not the arithmetic but the three ways this report can be
# confidently wrong: counting a command-name block an assistant merely QUOTED, crediting a
# built-in CLI command as a skill, and reporting a skill as never-invoked when a transcript
# holding it failed to parse. All three read as a clean report.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$TESTS_DIR/../../../../.." && pwd)
TOOL="$ROOT/tools/skill-usage.sh"
FIXTURES="$TESTS_DIR/fixtures/skill-usage"

if [ ! -f "$TOOL" ]; then
	report_and_exit
	exit $?
fi

sh -n "$TOOL" 2>/dev/null
check "0" "$?" "the tool parses under sh -n (every caller invokes it as sh, never by the exec bit)"

sh "$TOOL" --help >/dev/null 2>&1
check "0" "$?" "--help exits 0 — it is the contract a caller reads before using the tool"

sh "$TOOL" --bogus >/dev/null 2>&1
check "1" "$?" "an unknown argument is a usage error, not a silently empty report"

sh "$TOOL" --projects "$FIXTURES/nonexistent" >/dev/null 2>&1
check "1" "$?" "an unreadable transcript directory fails loudly"

sh "$TOOL" --projects "$FIXTURES" --skills "$FIXTURES/skills" >/dev/null 2>&1
check "0" "$?" "a run over the fixture transcripts succeeds"

REPORT=$(sh "$TOOL" --projects "$FIXTURES/projects" --skills "$FIXTURES/skills" 2>/dev/null)

# Non-vacuity first: every check_absent below passes on an empty report.
check_contains "core-workflow:review" "$REPORT" "the report names a skill the fixture invoked"
check_contains "Window: 2026-01-02 .. 2026-01-08" "$REPORT" \
	"the window spans the fixture's first and last activity"

review_row=$(printf '%s\n' "$REPORT" | awk '$1 == "core-workflow:review" { print $2, $3, $4, $5, $6 }')
check "2 2 0 2026-01-02 2026-01-05" "$review_row" \
	"a Skill tool call counts in the model channel, with first and last dates"

update_row=$(printf '%s\n' "$REPORT" | awk '$1 == "core-workflow:update" { print $2, $3, $4 }')
check "2 0 2" "$update_row" \
	"a typed command-name counts in the typed channel, from both string and array content"

# The failure this test exists for. An assistant message and a tool result can both quote a
# command-name block — this audit's own transcript does — and a file-wide grep counts the
# quote as an invocation. Scoping the scan to user turns is what keeps `debug` in the
# never-invoked list, where the fixture put it.
check_absent "core-workflow:debug" "$REPORT" \
	"a command-name an assistant quoted is not counted as an invocation"
never_line=$(printf '%s\n' "$REPORT" | sed -n 's/^Never invoked://p')
check " debug" "$never_line" "…so the quoted-only skill reports as never invoked"

check_absent "clear" "$REPORT" "a built-in CLI command is not reported as a skill"

# Only the namespaced form attributes cleanly: a bare `/init` is Claude Code's own skill,
# not this plugin's. A bare name is reported rather than credited to either side.
bare_line=$(printf '%s\n' "$REPORT" | sed -n 's/^Bare-only, attribution ambiguous://p')
check " ponder" "$bare_line" "a bare-only name is reported as ambiguous, never as used or unused"

# Only human-initiated use counts: a subagent transcript and an eval session are skipped,
# while a project directory with `-runs-` alone is real activity.
check_absent "ghost-sub" "$REPORT" "a transcript under subagents/ is not counted"
check_absent "ghost-eval" "$REPORT" "a project directory with both -evals- and -runs- is not counted"
check_absent "ghost-eval" "$(sh "$TOOL" --projects "$FIXTURES/projects/" --skills "$FIXTURES/skills" 2>/dev/null)" "a trailing slash on --projects still skips eval sessions"
check_contains "core-workflow:kept-runs" "$REPORT" "a project directory with -runs- but not -evals- still counts"
help_text=$(sh "$TOOL" --help 2>&1)
check_contains "subagent" "$help_text" "--help states that subagent transcripts are skipped"

# A malformed or truncated line is normal in a live transcript directory (the newest session
# is being appended to while this runs). Aborting the jq stream there would drop every later
# event and report a real skill as never invoked.
check_contains "core-workflow:update" "$REPORT" \
	"a non-object and a truncated line don't abort the scan of the rest of the file"

SINCE=$(sh "$TOOL" --projects "$FIXTURES/projects" --skills "$FIXTURES/skills" \
	--since 2026-01-04 2>/dev/null)
since_row=$(printf '%s\n' "$SINCE" | awk '$1 == "core-workflow:review" { print $2, $5 }')
check "1 2026-01-05" "$since_row" "--since drops activity before its day"

EMPTY_DIR="${TMPDIR:-/tmp}/skill-usage-empty.$$"
mkdir -p "$EMPTY_DIR"
EMPTY=$(sh "$TOOL" --projects "$EMPTY_DIR" --skills "$FIXTURES/skills" 2>/dev/null)
empty_rc=$?
rmdir "$EMPTY_DIR" 2>/dev/null
check "0" "$empty_rc" "a transcript directory with no sessions is not an error"
check_contains "No skill activity found" "$EMPTY" "…and says so rather than printing an empty table"

require_min_assertions 21
report_and_exit
