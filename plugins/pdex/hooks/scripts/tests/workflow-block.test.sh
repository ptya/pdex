#!/bin/sh
# Regression tests for ../../../skills/init/scripts/workflow-block.sh — the ## Workflow section of a
# project's text file as a managed block.
# Run directly: sh hooks/scripts/tests/workflow-block.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

INIT="$(cd ../../../skills/init && pwd)"
SCRIPT="$INIT/scripts/workflow-block.sh"
RESOLVE="$INIT/scripts/resolve-config.sh"
FIXTURE="$(pwd)/fixtures/workflow-block/expected.md"
T=$(mktemp -d "${TMPDIR:-/tmp}/workflow-block-test.XXXXXX") || exit 1
trap 'rm -r -f "$T"' EXIT

# ── A fake plugin: its own version, skills and commands; the real template ──
PLUG="$T/plugin"
mkdir -p "$PLUG/.claude-plugin" "$PLUG/commands" "$PLUG/skills/init/references"
for d in beta alpha Zed init personal-setup; do mkdir -p "$PLUG/skills/$d"; done
: >"$PLUG/skills/loose.md"
: >"$PLUG/commands/zz.md"
: >"$PLUG/commands/aa.md"
: >"$PLUG/commands/notes.txt"
printf '{ "name": "pdex", "version": "1.2.3" }\n' >"$PLUG/.claude-plugin/plugin.json"
cp "$INIT/references/workflow-block.md" "$PLUG/skills/init/references/workflow-block.md"
SKILLS='`Zed`, `alpha`, `beta`, `aa`, `zz`'

BEGIN='<!-- pdex workflow begin v1.2.3: managed, overwritten by init and update; put your own text below the end marker -->'
OLDBEGIN='<!-- pdex workflow begin v0.9.0: managed, overwritten by init and update; put your own text below the end marker -->'
END='<!-- pdex workflow end -->'
PCFG=$(sh "$RESOLVE" --project-root "$T" --path config --scope personal)
PTEXT=$(sh "$RESOLVE" --project-root "$T" --path text --scope personal)
CFG=$(sh "$RESOLVE" --project-root "$T" --path config --scope project)

# proj <name> <config json> [personal] — a fresh project folder with its config; sets P.
proj() {
	P="$T/$1"
	mkdir -p "$P/.claude"
	if [ "${3:-}" = personal ]; then printf '%s\n' "$2" >"$P/$PCFG"; else printf '%s\n' "$2" >"$P/$CFG"; fi
}
# run <subcommand> [args...] — sets OUT, ERR and RC.
run() {
	sub=$1; shift
	OUT=$(sh "$SCRIPT" "$sub" --project-root "$P" --plugin-root "$PLUG" "$@" 2>"$T/err")
	RC=$?
	ERR=$(cat "$T/err")
}
same() { cmp -s "$1" "$2" && echo same || echo different; }
# expected <n> — the n-th block of the fixture, end marker included.
expected() { awk -v n="$1" -v end="$END" '{ if (k == n - 1) print } $0 == end { k++ }' "$FIXTURE"; }
lines() { printf '%s\n' "$1" | awk 'END { print NR }'; }
# one_line <text> — yes when the text is exactly one non-empty line.
one_line() { [ -n "$1" ] && [ "$(lines "$1")" -eq 1 ] && echo yes || echo no; }
NL='
'

# ── render: the block for two fixed projects, word for word ──
# The fixture holds the block without the subsection, then the one with it; a template change
# fails here until the fixture is updated with it.
proj plain '{ "stacks": ["svelte5", "zero"] }'
run render
check 0 "$RC" "render: exit 0"
expected 1 >"$T/want"
printf '%s\n' "$OUT" >"$T/got"
check same "$(same "$T/got" "$T/want")" "render: no docs.tasks, the block equals the fixture's first block"
check "" "$(ls -A "$P" | tr '\n' ' ' | sed 's/\.claude //')" "render: writes no file in the project"

proj tasks '{ "stacks": ["svelte5", "zero"], "docs": { "tasks": "docs/tasks/", "tasksIndexFile": "index.md", "tasksSequenceFile": null } }'
run render
expected 2 >"$T/want"
printf '%s\n' "$OUT" >"$T/got"
check same "$(same "$T/got" "$T/want")" "render: with docs.tasks, the block equals the fixture's second block"
check 0 "$(printf '%s\n' "$OUT" | grep -c '{')" "render: no placeholder is left"

# ── a tracker: the lookup's tracker: line takes the next-task part's place ──
# docs.tracker null renders the fixture's blocks byte for byte, so a project without a tracker
# keeps its block.
proj trk_null '{ "stacks": ["svelte5", "zero"], "docs": { "tracker": null } }'
run render
expected 1 >"$T/want"
printf '%s\n' "$OUT" >"$T/got"
check same "$(same "$T/got" "$T/want")" "tracker null, no docs.tasks: the block equals the fixture's first block"
proj trk_null2 '{ "stacks": ["svelte5", "zero"], "docs": { "tasks": "docs/tasks/", "tasksIndexFile": "index.md", "tasksSequenceFile": null, "tracker": null } }'
run render
expected 2 >"$T/want"
printf '%s\n' "$OUT" >"$T/got"
check same "$(same "$T/got" "$T/want")" "tracker null, with docs.tasks: the block equals the fixture's second block"
check_contains 'Never commit unless asked.' "$OUT" "tracker null, with docs.tasks: the bullets are rendered"
check_absent 'ready to be moved' "$OUT" "tracker null, with docs.tasks: no line says a ticket is ready to be moved"
TRK='"tracker": { "keyPattern": "[A-Z]+-[0-9]+", "read": "Read it.", "create": null }'
TRK_TEXT="Tasks live in the project's tracker, and a ticket key that matches \`docs.tracker.keyPattern\` in
\`$CFG\` names a task. Read a ticket as \`docs.tracker.read\` there says.
Never write to the tracker unless the owner asks."
# The next-task part's five bullets, as the fixture's second block renders them.
expected 2 | sed -n '/^- If a task.s plan document/,/^- Never commit unless asked\.$/p' >"$T/bullets"
check 5 "$(grep -c '^- ' "$T/bullets")" "tracker: the fixture's second block holds the five bullets"
# The tracker part's sixth bullet, rendered after the five only with the plans line.
READY="- When every box of a ticket's plan file is checked and verified, say that the ticket is
  ready to be moved, and name its key."
check_absent 'ready to be moved' "$(sed '/^<!-- tracker:/,$d' "$INIT/references/workflow-block.md")" \
	"template: no line before the tracker part says a ticket is ready to be moved"
proj trk "{ \"stacks\": [\"svelte5\", \"zero\"], \"docs\": { \"tasks\": \"docs/tasks/\", \"tasksIndexFile\": \"index.md\", $TRK } }"
run render
check 0 "$RC" "tracker, with docs.tasks: exit 0"
{ expected 1 | sed '$d'; printf '\n%s\n\n%s\n\n' "$TRK_TEXT" "A ticket's plan file \`docs/tasks/{KEY}.md\` is its working checklist."
	cat "$T/bullets"; printf '%s\n%s\n' "$READY" "$END"; } >"$T/want"
printf '%s\n' "$OUT" >"$T/got"
check same "$(same "$T/got" "$T/want")" "tracker, with docs.tasks: the section, the tracker part, the plan file sentence, the five bullets, the ready bullet"
check_contains "Never commit unless asked.$NL$READY$NL$END" "$OUT" "tracker, with docs.tasks: the ready bullet follows the five and ends the block"
check_absent 'next task' "$(printf '%s\n' "$OUT" | sed '1,/redo the whole interview/d')" "tracker: no line after the section names the next task"
proj trk_only "{ \"stacks\": [\"svelte5\", \"zero\"], \"docs\": { $TRK } }"
run render
check 0 "$RC" "tracker, without docs.tasks: exit 0"
{ expected 1 | sed '$d'; printf '\n%s\n%s\n' "$TRK_TEXT" "$END"; } >"$T/want"
printf '%s\n' "$OUT" >"$T/got"
check same "$(same "$T/got" "$T/want")" "tracker, without docs.tasks: the section, a blank line, the tracker part, no plan file sentence, no bullet"
check_absent 'ready to be moved' "$OUT" "tracker, without docs.tasks: no ready bullet"
proj trk_empty "{ \"docs\": { \"tasks\": \"\", $TRK } }"
run render
check 0 "$RC" "tracker, docs.tasks empty: exit 0"
check_absent 'plan file' "$OUT" "tracker, docs.tasks empty: no plan file sentence"
proj trk_unc "{ \"docs\": { \"tasks\": \"uncommitted\", $TRK } }"
run render
check_contains "A ticket's plan file \`{KEY}.md\` in this repository's plan store is its working checklist." "$OUT" \
	"tracker, uncommitted: the plan file is named in the plan store, no path"
check_absent 'uncommitted' "$OUT" "tracker, uncommitted: no rendered text holds uncommitted"
check_contains "$READY" "$OUT" "tracker, uncommitted: the ready bullet"
check "" "$(grep '^- ' "$T/bullets" | while IFS= read -r l; do
	[ "$(grep -c -x -F -- "$l" "$INIT/references/workflow-block.md")" = 1 ] || printf '%s\n' "$l"; done)" \
	"template: each bullet's first line is held once"
# An invalid tracker is the lookup's verdict: exit 4, docs.tracker and the lookup's reason named.
proj trk_bad '{ "docs": { "tracker": { "keyPattern": "[A-Z]+-[0-9]+" } } }'
run render
check 4 "$RC" "tracker without read: exit 4, the block cannot be rendered"
check "" "$OUT" "tracker without read: prints nothing"
check yes "$(one_line "$ERR")" "tracker without read: one stderr line"
check_contains 'docs.tracker' "$ERR" "tracker without read: the message names docs.tracker"
check_contains 'read is missing' "$ERR" "tracker without read: the message passes on the lookup's reason"
proj trk_bad2 '{ "docs": { "tasks": "", "tracker": { "keyPattern": "[A-Z]+-[0-9]+" } } }'
run render
check 4 "$RC" "invalid tracker, docs.tasks empty: exit 4"
check_contains 'read is missing' "$ERR" "invalid tracker, docs.tasks empty: the tracker's reason"
check_absent 'docs.tasks' "$ERR" "invalid tracker, docs.tasks empty: the message does not blame docs.tasks"
# No tracker and a config jq cannot parse: jq's own parse error, as before the tracker.
proj badjson '{ "stacks": [ }'
run render
check 4 "$RC" "a config jq cannot parse: exit 4"
check_contains "cannot render from the config: $(jq . "$P/$CFG" 2>&1 >/dev/null | sed -n 1p)" "$ERR" \
	"a config jq cannot parse: stderr carries jq's parse error"
for m in '<!-- subsection:' '<!-- bullets:' '<!-- tracker:' '<!-- plans:' '<!-- ready:'; do
	cp "$PLUG/skills/init/references/workflow-block.md" "$T/tpl.keep"
	grep -v "^$m" "$T/tpl.keep" >"$PLUG/skills/init/references/workflow-block.md"
	proj trk_tpl '{ "docs": {} }'
	run render
	check 4 "$RC" "a template without the $m line: exit 4"
	cp "$T/tpl.keep" "$PLUG/skills/init/references/workflow-block.md"
done
# The markers out of order: the bullets marker after the tracker marker.
awk '/^<!-- bullets:/ { b = $0; next } { print } /^<!-- tracker:/ { print b }' "$T/tpl.keep" >"$PLUG/skills/init/references/workflow-block.md"
run render
check 4 "$RC" "a template with the bullets line after the tracker line: exit 4"
cp "$T/tpl.keep" "$PLUG/skills/init/references/workflow-block.md"

# ── the subsection's shapes ──
proj seq '{ "docs": { "tasks": "d/t/", "tasksIndexFile": "index.md", "tasksSequenceFile": "seq.md" } }'
run render
check_contains 'the first incomplete section,
in the order `d/t/seq.md` lists them (never' "$OUT" "shape: a sequence file gives section and its order"
check_contains '`d/t/index.md` tracks progress' "$OUT" "shape: the ledger is docs.tasks + tasksIndexFile"
check_absent 'phase' "$OUT" "shape: a sequence file never says phase"
proj idx '{ "docs": { "tasks": "d/t/", "tasksIndexFile": "index.md" } }'
run render
check_contains 'first incomplete phase,
in the order they appear in that file (never' "$OUT" "shape: only an index file gives phase"
proj none '{ "docs": { "tasks": "d/t/", "tasksIndexFile": "", "tasksSequenceFile": null } }'
run render
check_contains 'first incomplete section,
in filename order (never' "$OUT" "shape: neither file gives section, in filename order"
check_contains '`d/t/` tracks progress' "$OUT" "shape: no index file: the ledger is docs.tasks"
# uncommitted: the plans live in a store outside the repository; no path is rendered.
proj unc '{ "docs": { "tasks": "uncommitted", "tasksIndexFile": "index.md" } }'
run render; UNC=$OUT
check_contains "
\`index.md\` in this repository's plan store tracks progress" "$OUT" "uncommitted, index file: the ledger is the file in the plan store"
check_contains 'first incomplete phase,
in the order they appear in that file (never' "$OUT" "uncommitted, index file: phase, in the order of that file"
proj unc2 '{ "docs": { "tasks": "uncommitted", "tasksIndexFile": "index.md", "tasksSequenceFile": "S.md" } }'
run render; UNC=$UNC$NL$OUT
check_contains 'first incomplete section,
in the order `S.md` in the plan store lists them (never' "$OUT" "uncommitted, sequence file: section, in the order the plan store's file lists them"
proj unc3 '{ "docs": { "tasks": "uncommitted", "tasksIndexFile": null, "tasksSequenceFile": null } }'
run render; UNC=$UNC$NL$OUT
check_contains "
This repository's plan store tracks progress" "$OUT" "uncommitted, neither file: the plan store is the ledger"
check_contains 'first incomplete section,
in filename order (never' "$OUT" "uncommitted, neither file: section, in filename order"
check 0 "$(printf '%s\n' "$UNC" | grep -c 'uncommitted[^ ]')" "uncommitted: no rendered text holds uncommitted followed by a file name"
check_absent '`uncommitted' "$UNC" "uncommitted: no backticked path"
for v in null '""'; do
	proj off '{ "docs": { "tasks": '"$v"' } }'
	run render
	check 0 "$RC" "subsection off ($v): exit 0"
	check_absent '### Picking up' "$OUT" "subsection off: docs.tasks $v renders no subsection"
	check_contains '## Workflow' "$OUT" "subsection off: the section is rendered"
done
proj off '{}'
run render
check_absent '### Picking up' "$OUT" "subsection off: docs absent"

# ── {list} and {skills} ──
proj empty '{ "stacks": [] }'
run render
check_contains 'Active stacks: none.' "$OUT" "{list}: empty stacks is none"
proj nostacks '{}'
run render
check_contains 'Active stacks: none.' "$OUT" "{list}: absent stacks is none"
check_contains "the skills are: $SKILLS. Run" "$OUT" "{skills}: folders minus init and personal-setup, then commands, each C-sorted"

# ── values are data ──
proj odd '{ "stacks": ["a$b", "c`d", "e\"f", "g&h", "{config}"], "docs": { "tasks": "d/$x`y\"z&w/", "tasksSequenceFile": "s&$.md" } }'
run render
check 0 "$RC" "odd values: exit 0"
check_contains 'Active stacks: a$b, c`d, e"f, g&h, {config}.' "$OUT" "odd values: stack names unchanged, a placeholder in a value not refilled"
check_contains '`d/$x`y"z&w/` tracks' "$OUT" "odd values: the ledger path unchanged"
check_contains 'in the order `d/$x`y"z&w/s&$.md` lists them' "$OUT" "odd values: the order path unchanged"

proj nl '{ "stacks": ["a\nb"] }'
printf 'keep\n' >"$P/CLAUDE.md"
cp "$P/CLAUDE.md" "$T/before"
run apply
check 4 "$RC" "line break in a stack: exit 4"
check same "$(same "$P/CLAUDE.md" "$T/before")" "line break in a stack: nothing written"
check "" "$OUT" "line break in a stack: nothing on stdout"
proj nl2 '{ "docs": { "tasks": "a\tb/" } }'
run apply
check 4 "$RC" "control character in docs.tasks: exit 4"
check no "$([ -e "$P/CLAUDE.md" ] && echo yes || echo no)" "control character: no file created"
proj typ '{ "docs": { "tasks": 3 } }'
run render
check 4 "$RC" "a docs.tasks that is not a string: exit 4"
proj typ2 '{ "stacks": "zero" }'
run render
check 4 "$RC" "a stacks that is not an array: exit 4"

P="$T/noconfig"; mkdir -p "$P"
run apply
check 3 "$RC" "scope none: exit 3"
check no "$([ -e "$P/CLAUDE.md" ] && echo yes || echo no)" "scope none: nothing written"
run check
check 3 "$RC" "scope none: check exits 3"

# ── project scope: absent ──
proj abs '{ "stacks": ["zero"] }'
run render; printf '%s\n' "$OUT" >"$T/block"
run check
check "file: CLAUDE.md
state: absent" "$OUT" "absent (no file): check"
check "workflow-block.sh: the text file does not exist: CLAUDE.md" "$ERR" "absent (no file): check, one stderr line says the file does not exist"
run apply
check 0 "$RC" "absent: apply exit 0"
check "file: CLAUDE.md
result: created" "$OUT" "absent (no file): result: created"
check same "$(same "$P/CLAUDE.md" "$T/block")" "created: the file is the block"
touch -t 200001010000 "$P/CLAUDE.md"; touch -t 200001010001 "$T/ref"
cp "$P/CLAUDE.md" "$T/before"
run apply
check "file: CLAUDE.md
result: unchanged" "$OUT" "apply twice: result: unchanged"
check same "$(same "$P/CLAUDE.md" "$T/before")" "apply twice: identical bytes"
check "" "$(find "$P/CLAUDE.md" -newer "$T/ref")" "unchanged: modification time kept"
run check
check "file: CLAUDE.md
state: current" "$OUT" "current: check"

printf '# Project\n\nNotes.\n' >"$P/CLAUDE.md"
run check
check "state: absent" "$(printf '%s\n' "$OUT" | sed -n 2p)" "absent (no heading): check"
run apply
check "result: appended" "$(printf '%s\n' "$OUT" | sed -n 2p)" "absent (no heading): result: appended"
{ printf '# Project\n\nNotes.\n\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "appended: one blank line, then the block"
printf '# Project\n\n' >"$P/CLAUDE.md"
run apply
{ printf '# Project\n\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "appended: no second blank line"
printf '# Project' >"$P/CLAUDE.md"
run apply
{ printf '# Project\n\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "appended: a file without a final line break gets one and a blank line"

# ── stale: the span replaced, everything else kept ──
{
	printf 'before\r\n\n'
	printf '%s\n## Workflow\n\nold text\n%s\n' "$OLDBEGIN" "$END"
	printf 'my own text after the marker\n\n## Later\n\nlater text'
} >"$P/CLAUDE.md"
chmod 640 "$P/CLAUDE.md"
run check
check "file: CLAUDE.md
state: stale
stamp: v0.9.0" "$OUT" "stale: check prints the stamp"
run apply
check "file: CLAUDE.md
result: updated from v0.9.0" "$OUT" "stale: result: updated from v0.9.0"
{
	printf 'before\r\n\n'
	cat "$T/block"
	printf 'my own text after the marker\n\n## Later\n\nlater text'
} >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "stale: text before, after the end marker and later sections kept byte for byte"
check "-rw-r-----" "$(ls -l "$P/CLAUDE.md" | cut -c1-10)" "stale: the file's mode is kept"
run apply
check "result: unchanged" "$(printf '%s\n' "$OUT" | sed -n 2p)" "stale, applied twice: unchanged"

# ── the begin marker's version and wording: only the other lines decide current or stale ──
tail -n +2 "$T/block" >"$T/body"
for shape in older-version other-wording; do
	case "$shape" in
		older-version) mark=$OLDBEGIN ;;
		other-wording) mark='<!-- pdex workflow begin v0.9.0: kept by the plugin -->' ;;
	esac
	{ printf 'top\n\n%s\n' "$mark"; cat "$T/body"; printf 'after\n'; } >"$P/CLAUDE.md"
	touch -t 200001010000 "$P/CLAUDE.md"; touch -t 200001010001 "$T/ref"
	cp "$P/CLAUDE.md" "$T/before"
	run check
	check "file: CLAUDE.md
state: current" "$OUT" "marker only differs ($shape): current"
	run apply
	check "file: CLAUDE.md
result: unchanged" "$OUT" "marker only differs ($shape): result: unchanged"
	check same "$(same "$P/CLAUDE.md" "$T/before")" "marker only differs ($shape): bytes kept, the marker included"
	check "" "$(find "$P/CLAUDE.md" -newer "$T/ref")" "marker only differs ($shape): modification time kept"
done
{ printf 'top\n\n%s\n' "$OLDBEGIN"; sed 's/Active stacks:/Active stack:/' "$T/body"; printf 'after\n'; } >"$P/CLAUDE.md"
check different "$(same "$P/CLAUDE.md" "$T/before")" "one word changed: the fixture differs from the current one"
run check
check "file: CLAUDE.md
state: stale
stamp: v0.9.0" "$OUT" "older version, one word changed: stale"
run apply
check "file: CLAUDE.md
result: updated from v0.9.0" "$OUT" "older version, one word changed: updated"
{ printf 'top\n\n'; cat "$T/block"; printf 'after\n'; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "older version, one word changed: the block written whole"
check "$BEGIN" "$(sed -n 3p "$P/CLAUDE.md")" "older version, one word changed: the begin marker names the installed version"

# ── the config changed after a render: the block is stale until apply renders the new config ──
for change in stacks tasks; do
	proj "cfg_$change" '{ "stacks": ["svelte5"], "docs": { "tasks": "docs/tasks/", "tasksIndexFile": "index.md" } }'
	run apply
	run check
	check "file: CLAUDE.md
state: current" "$OUT" "config changed ($change): current before the change"
	case "$change" in
		stacks) printf '%s\n' '{ "stacks": ["zero"], "docs": { "tasks": "docs/tasks/", "tasksIndexFile": "index.md" } }' ;;
		tasks) printf '%s\n' '{ "stacks": ["svelte5"], "docs": { "tasks": "plans/", "tasksIndexFile": "index.md" } }' ;;
	esac >"$P/$CFG"
	run render; printf '%s\n' "$OUT" >"$T/block"
	run check
	check "file: CLAUDE.md
state: stale
stamp: v1.2.3" "$OUT" "config changed ($change): check reports the block stale"
	run apply
	check "file: CLAUDE.md
result: updated from v1.2.3" "$OUT" "config changed ($change): apply updates it"
	check same "$(same "$P/CLAUDE.md" "$T/block")" "config changed ($change): the file is the new config's block"
done

# CRLF: a file whose every line break outside the span is CR LF holds the block with CR LF.
crlf() { LC_ALL=C awk '{ printf "%s\r\n", $0 }' "$1"; }
{ printf 'top\r\n\r\n'; crlf "$T/block"; printf 'tail\r\n'; } >"$P/CLAUDE.md"
cp "$P/CLAUDE.md" "$T/before"
run check
check "state: current" "$(printf '%s\n' "$OUT" | sed -n 2p)" "CRLF: a CR LF block in a CR LF file is current"
run apply
check "result: unchanged" "$(printf '%s\n' "$OUT" | sed -n 2p)" "CRLF: a CR LF block in a CR LF file is left"
check same "$(same "$P/CLAUDE.md" "$T/before")" "CRLF: a CR LF block in a CR LF file, bytes kept"
{ printf 'top\r\n\r\n'; cat "$T/block"; printf 'tail\r\n'; } >"$P/CLAUDE.md"
run check
check "state: stale" "$(printf '%s\n' "$OUT" | sed -n 2p)" "CRLF: an LF block in a CR LF file is stale"
run apply
check "result: updated from v1.2.3" "$(printf '%s\n' "$OUT" | sed -n 2p)" "CRLF: an LF block in a CR LF file is updated"
check same "$(same "$P/CLAUDE.md" "$T/before")" "CRLF: an LF block in a CR LF file is written with CR LF"
printf 'a\r\nb\r\nc\r\n' >"$P/CLAUDE.md"
run apply
check "result: appended" "$(printf '%s\n' "$OUT" | sed -n 2p)" "CRLF: appended"
{ printf 'a\r\nb\r\nc\r\n\r\n'; crlf "$T/block"; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "CRLF: appended with a CR LF blank line and a CR LF block"
run apply
check "result: unchanged" "$(printf '%s\n' "$OUT" | sed -n 2p)" "CRLF: appended, applied twice: unchanged"
printf 'a\r\nb' >"$P/CLAUDE.md"
run apply
{ printf 'a\r\nb\r\n\r\n'; crlf "$T/block"; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "CRLF: no final line break, CR LF ones added"
printf '# T\r\n\r\n## Workflow\r\n\r\nold\r\n' >"$P/CLAUDE.md"
run apply
check "result: converted" "$(printf '%s\n' "$OUT" | tail -n 1)" "CRLF: unmarked converted"
{ printf '# T\r\n\r\n'; crlf "$T/block"; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "CRLF: unmarked, the block written with CR LF"
# Each input but the first leaves no line outside the span once applied, so only the span's own line
# breaks can say CR LF.
crlf_only() { LC_ALL=C awk '!/\r$/ { n++ } END { print n + 0 }' "$1"; }
for st in none own plugin current stale; do
	case "$st" in
		none) printf '# T\n\nNotes.\n' >"$T/lf" ;;
		own) printf '## Workflow\n\nMine.\n' >"$T/lf" ;;
		plugin) printf '## Workflow\n\nFor reference, the skills are: `x`.\n' >"$T/lf" ;;
		current) cat "$T/block" >"$T/lf" ;;
		stale) { printf '%s\n' "$OLDBEGIN"; sed 's/Active stacks:/Active stack:/' "$T/body"; } >"$T/lf" ;;
	esac
	for e in lf crlf; do
		if [ "$e" = lf ]; then cp "$T/lf" "$P/CLAUDE.md"; else crlf "$T/lf" >"$P/CLAUDE.md"; fi
		run apply; got=$OUT
		run check; got=$got$NL$OUT
		cp "$P/CLAUDE.md" "$T/before"
		run apply; got=$got$NL$OUT
		eval "out_$e=\$got"
		check same "$(same "$P/CLAUDE.md" "$T/before")" "all $e ($st): a second apply changes no byte"
	done
	check "$out_lf" "$out_crlf" "all CR LF ($st): apply, check and apply print what the LF twin prints"
	check 0 "$(crlf_only "$P/CLAUDE.md")" "all CR LF ($st): every line still ends in CR LF"
done
LC_ALL=C awk 'NR > 1 { printf "%s\r\n", p } { p = $0 } END { printf "%s", p }' "$T/block" >"$P/CLAUDE.md"
run apply
crlf "$T/block" >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "all CR LF but the end marker's missing line break: rewritten in CR LF"

# duplicate heading after the end marker
{ cat "$T/block"; printf '\n## Workflow\n\nproject copy\n'; } >"$P/CLAUDE.md"
n=$(($(awk 'END { print NR }' "$T/block") + 2))
run check
check "file: CLAUDE.md
state: current
duplicate: line $n" "$OUT" "duplicate: check names the heading after the end marker"
cp "$P/CLAUDE.md" "$T/before"
run apply
check "file: CLAUDE.md
duplicate: line $n
result: unchanged" "$OUT" "duplicate: apply names it and leaves it"
check same "$(same "$P/CLAUDE.md" "$T/before")" "duplicate: the second heading is left alone"

# read-only target
{ printf '%s\nold\n%s\n' "$OLDBEGIN" "$END"; } >"$P/CLAUDE.md"
chmod 444 "$P/CLAUDE.md"
cp "$P/CLAUDE.md" "$T/before"
run apply
check 6 "$RC" "read-only target: exit 6"
check same "$(same "$P/CLAUDE.md" "$T/before")" "read-only target: unchanged"
check "" "$(ls -A "$P" | grep 'workflow-block')" "read-only target: no temp file left"
chmod 644 "$P/CLAUDE.md"

# symbolic link target
printf '%s\nold\n%s\n' "$OLDBEGIN" "$END" >"$P/real.md"
rm -f "$P/CLAUDE.md"; ln -s real.md "$P/CLAUDE.md"
run apply
check 6 "$RC" "symbolic link target: exit 6 when a write is due"
check yes "$([ -L "$P/CLAUDE.md" ] && echo yes || echo no)" "symbolic link target: the link stays"
rm -f "$P/CLAUDE.md"

# A link to /dev/null planted at the temp name is refused; exec keeps the pid it names.
for state in present absent; do
	proj "plant-$state" '{ "stacks": ["zero"] }'
	[ "$state" = absent ] || { printf '%s\nold\n%s\n' "$OLDBEGIN" "$END" >"$P/CLAUDE.md"; cp "$P/CLAUDE.md" "$T/before"; }
	sh -c 'ln -s /dev/null "$1/CLAUDE.md.workflow-block.$$"; exec sh "$0" apply --project-root "$1" --plugin-root "$2"' \
		"$SCRIPT" "$P" "$PLUG" >/dev/null 2>"$T/err"
	check 6 "$?" "a link at the temp name ($state): exit 6"
	check_contains 'cannot create a temp file' "$(cat "$T/err")" "a link at the temp name ($state): the temp file is the refusal"
	check no "$([ -L "$P/CLAUDE.md" ] && echo yes || echo no)" "a link at the temp name ($state): CLAUDE.md is not a link"
	if [ "$state" = absent ]; then
		check no "$([ -e "$P/CLAUDE.md" ] && echo yes || echo no)" "a link at the temp name ($state): no CLAUDE.md is created"
	else
		check same "$(same "$P/CLAUDE.md" "$T/before")" "a link at the temp name ($state): unchanged"
	fi
done

# ── the target's mode: a read-only target is refused before any text is built ──
mode() { ls -l "$1" | cut -c1-10; }
proj modes '{ "stacks": ["zero"] }'
run render; printf '%s\n' "$OUT" >"$T/block"
for shape in appended stale unmarked; do
	case "$shape" in
		appended) printf '# Project\n\nNotes.\n' ;;
		stale) printf 'top\n\n%s\nold\n%s\n' "$OLDBEGIN" "$END" ;;
		unmarked) printf '# T\n\n## Workflow\n\nold\n' ;;
	esac >"$P/CLAUDE.md"
	chmod 444 "$P/CLAUDE.md"
	touch -t 200001010000 "$P/CLAUDE.md"; touch -t 200001010001 "$T/ref"
	cp "$P/CLAUDE.md" "$T/before"
	run apply
	check 6 "$RC" "mode 444 ($shape): exit 6"
	check yes "$(one_line "$ERR")" "mode 444 ($shape): exactly one stderr line"
	check "" "$OUT" "mode 444 ($shape): stdout empty"
	check same "$(same "$P/CLAUDE.md" "$T/before")" "mode 444 ($shape): bytes kept"
	check "" "$(find "$P/CLAUDE.md" -newer "$T/ref")" "mode 444 ($shape): modification time kept"
	chmod 644 "$P/CLAUDE.md"
done

# Writable only through the group bits: written with the block and its mode kept, or refused cleanly.
printf '# Project\n\nNotes.\n' >"$P/CLAUDE.md"
gid=$(ls -ln "$P/CLAUDE.md" | awk '{ print $4 }')
case " $(id -G) " in
	*" $gid "*) ;;
	*) chgrp "$(id -g)" "$P/CLAUDE.md" 2>/dev/null ;;
esac
gid=$(ls -ln "$P/CLAUDE.md" | awk '{ print $4 }')
chmod 464 "$P/CLAUDE.md" 2>/dev/null
case " $(id -G) " in *" $gid "*) in_group=yes ;; *) in_group=no ;; esac
if [ "$in_group" = yes ] && [ "$(mode "$P/CLAUDE.md")" = "-r--rw-r--" ]; then
	cp "$P/CLAUDE.md" "$T/before"
	{ printf '# Project\n\nNotes.\n\n'; cat "$T/block"; } >"$T/want"
	run apply
	case "$OUT" in
		*"result:"*)
			check 0 "$RC" "mode 464, written: exit 0"
			check same "$(same "$P/CLAUDE.md" "$T/want")" "mode 464, a result reported: the block is in the file"
			check "-r--rw-r--" "$(mode "$P/CLAUDE.md")" "mode 464, written: the mode is kept"
			;;
		*)
			check 6 "$RC" "mode 464, refused: exit 6"
			check yes "$(one_line "$ERR")" "mode 464, refused: exactly one stderr line"
			check "" "$OUT" "mode 464, refused: stdout empty"
			check same "$(same "$P/CLAUDE.md" "$T/before")" "mode 464, refused: bytes kept"
			;;
	esac
else
	echo "SKIP: mode 464 through the group bits: this user is not in the file's group here"
fi
chmod 644 "$P/CLAUDE.md"

# A writable target keeps its mode in every state that writes.
for shape in appended stale unmarked; do
	case "$shape" in
		appended) printf '# Project\n\nNotes.\n' ;;
		stale) printf 'top\n\n%s\nold\n%s\n' "$OLDBEGIN" "$END" ;;
		unmarked) printf '# T\n\n## Workflow\n\nold\n' ;;
	esac >"$P/CLAUDE.md"
	chmod 644 "$P/CLAUDE.md"
	run apply
	check_contains "result: " "$OUT" "mode 644 ($shape): written"
	check "-rw-r--r--" "$(mode "$P/CLAUDE.md")" "mode 644 ($shape): the mode is kept"
done

# ── broken arrangements ──
for shape in begin-only two-begins end-first two-ends; do
	case "$shape" in
		begin-only) printf 'a\n%s\nx\n' "$BEGIN" ; want=2 ;;
		two-begins) printf '%s\n%s\nx\n%s\n' "$BEGIN" "$BEGIN" "$END" ; want=2 ;;
		end-first) printf 'a\n%s\nx\n%s\n' "$END" "$BEGIN" ; want=2 ;;
		two-ends) printf '%s\nx\n%s\n%s\n' "$BEGIN" "$END" "$END" ; want=4 ;;
	esac >"$P/CLAUDE.md"
	cp "$P/CLAUDE.md" "$T/before"
	run check
	check "file: CLAUDE.md
state: broken
broken: line $want" "$OUT" "broken ($shape): check"
	check 0 "$RC" "broken ($shape): check exits 0"
	run apply
	check 5 "$RC" "broken ($shape): apply exits 5"
	check same "$(same "$P/CLAUDE.md" "$T/before")" "broken ($shape): nothing written"
	check yes "$(one_line "$ERR")" "broken ($shape): exactly one non-empty stderr line"
done

# ── unmarked ──
proj um '{ "stacks": ["zero"] }'
run render; printf '%s\n' "$OUT" >"$T/block"
{
	printf '# Title\n\nIntro.\n\n'
	printf '## Workflow\n\nThis project uses the pdex plugin. If it is not\ninstalled in your session, skip this section. Our team rule: ask Ann first.\n\n'
	printf -- '- 0.27.0 leftover: Two standing defaults: sizable or convention-changing work gets researched and its plan agreed before it is built.\n\n'
	printf '## Build\n\nRun make.\n\n'
	printf '## Workflow\n\nSecond copy (old).\n\n'
	printf '## End\n\nbye'
} >"$P/CLAUDE.md"
run check
check "file: CLAUDE.md
state: unmarked" "$OUT" "unmarked: check"
run apply
check 0 "$RC" "unmarked: exit 0"
check "file: CLAUDE.md
dropped: Our team rule: ask Ann first.
dropped: - 0.27.0 leftover: Two standing defaults: sizable or convention-changing work gets researched and its plan agreed before it is built.
dropped: Second copy (old).
result: converted" "$OUT" "unmarked: dropped lines for project and old-template sentences only, then converted"
{
	printf '# Title\n\nIntro.\n\n'
	cat "$T/block"
	printf '\n## Build\n\nRun make.\n\n'
	printf '## End\n\nbye'
} >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "unmarked: two sections collapsed into one block at the first; other text kept byte for byte"
run apply
check "result: unchanged" "$(printf '%s\n' "$OUT" | sed -n 2p)" "unmarked, applied twice: unchanged"

# unmarked section at the end of the file, text before it kept
printf 'Lead.\n## Workflow\nold\n' >"$P/CLAUDE.md"
run apply
{ printf 'Lead.\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "unmarked at the end of the file: replaced to the end"
check_contains "dropped: old" "$OUT" "unmarked at the end: the old line is dropped"

# ── unmarked: wording of an earlier plugin version is retired:, a project's own text dropped: ──
RETIRED="$INIT/scripts/workflow-retired.txt"
DEFAULTS='Two standing defaults: sizable or convention-changing work gets researched and its plan agreed before it is built; and a decision delegated "while I'\''m gone" takes the conservative, reversible option, recorded so it can be vetoed later.'
proj ret '{}'
{
	printf '## Workflow\n\nTwo standing defaults: sizable or convention-changing work gets researched and its plan agreed\n'
	printf 'before it is built; and a decision delegated "while I'\''m gone" takes the conservative, reversible\noption, recorded so it can be vetoed later.\n\n'
	printf 'Our rule: ask Ann first.\n\nFor reference, the skills are: `plan`, `change`, `review`.\n\n%s\n' "$DEFAULTS"
} >"$P/CLAUDE.md"
run apply
check "file: CLAUDE.md
retired: $DEFAULTS
dropped: Our rule: ask Ann first.
retired: For reference, the skills are: \`plan\`, \`change\`, \`review\`.
result: converted" "$OUT" "retired: earlier plugin wording retired:, the project's sentence dropped:, in file order, each once"

# A project sentence that shares only a prefix or a suffix with a retired line stays dropped:.
{
	printf '## Workflow\n\n'
	printf 'Re-run `/pdex:init` to add a stack or update commands/paths\n\n'
	printf 'Please: Re-run `/pdex:init` to add a stack or update commands/paths.\n\n'
	printf 'See: For reference, the skills are: `a`.\n\n'
	printf 'For reference, the skills are: `a`. and ours\n'
} >"$P/CLAUDE.md"
run apply
check "file: CLAUDE.md
dropped: Re-run \`/pdex:init\` to add a stack or update commands/paths
dropped: Please: Re-run \`/pdex:init\` to add a stack or update commands/paths.
dropped: See: For reference, the skills are: \`a\`.
dropped: For reference, the skills are: \`a\`. and ours
result: converted" "$OUT" "retired: a shared prefix or suffix alone stays dropped:"

# The retired sentence named one command: the same sentence naming another is the project's own.
{
	printf '## Workflow\n\n'
	printf 'Run `/pdex:review` to add project-specific review criteria, debug hints, etc.\n\n'
	printf 'Run `/pdex:custom''ize` to add project-specific review criteria, debug hints, etc.\n'
} >"$P/CLAUDE.md"
run apply
check "file: CLAUDE.md
dropped: Run \`/pdex:review\` to add project-specific review criteria, debug hints, etc.
retired: Run \`/pdex:custom""ize\` to add project-specific review criteria, debug hints, etc.
result: converted" "$OUT" "retired: the retired command sentence names customize only, another command stays dropped:"

# The wildcard stands for one or more characters.
printf '## Workflow\n\nFor reference, the skills are: `x`.\n\nFor reference, the skills are: `y`, `z`.\n\nFor reference, the skills are: ``.\n' >"$P/CLAUDE.md"
run apply
check "file: CLAUDE.md
retired: For reference, the skills are: \`x\`.
retired: For reference, the skills are: \`y\`, \`z\`.
dropped: For reference, the skills are: \`\`.
result: converted" "$OUT" "retired: a wildcard matches two fillings, never an empty one"

# The skill list of the earlier templates is in backticks: a project's own list with the same opening is dropped:.
printf '## Workflow\n\nFor reference, the skills are: our deploy script and the release checklist.\n' >"$P/CLAUDE.md"
run apply
check "file: CLAUDE.md
dropped: For reference, the skills are: our deploy script and the release checklist.
result: converted" "$OUT" "retired: a skill-list sentence without a list in backticks stays dropped:"
{
	printf '## Workflow\n\nFor reference, the skills are: `make deploy` and `make release`.\n\n'
	printf 'For reference, the skills are: `deploy`, then see the wiki for `release`.\n\n'
	printf 'For reference, the skills are: `deploy`; `release`.\n'
} >"$P/CLAUDE.md"
run apply
check "file: CLAUDE.md
dropped: For reference, the skills are: \`make deploy\` and \`make release\`.
dropped: For reference, the skills are: \`deploy\`, then see the wiki for \`release\`.
dropped: For reference, the skills are: \`deploy\`; \`release\`.
result: converted" "$OUT" "retired: a skill-list sentence that opens and ends with a backtick but is no list of names stays dropped:"
# Earlier templates had a model join the names with commas, so each comma spelling of the list is the plugin's.
{
	printf '## Workflow\n\nFor reference, the skills are: `commit`,`debug`.\n\n'
	printf 'For reference, the skills are: `commit`, `debug`, and `review`.\n\n'
	printf 'For reference, the skills are: `commit`, `debug` and `review`.\n\n'
	printf 'For reference, the skills are: `commit` , `debug`.\n'
} >"$P/CLAUDE.md"
run apply
check "file: CLAUDE.md
retired: For reference, the skills are: \`commit\`,\`debug\`.
retired: For reference, the skills are: \`commit\`, \`debug\`, and \`review\`.
retired: For reference, the skills are: \`commit\`, \`debug\` and \`review\`.
retired: For reference, the skills are: \`commit\` , \`debug\`.
result: converted" "$OUT" "retired: the skill list joined by a comma with or without blanks, or by a final and, is retired:"

# The next-task part of an earlier template: each of its sentences the block does not hold is retired:.
OLD_PICK="To pick up work, just ask what's next (or say you want to start the next task) — the assistant takes the first \`[ ]\` item in the first incomplete phase, in the order they appear in that file (never pulling a later or backlog item forward), implements it, ticks its box — leaving the change uncommitted for review — and keeps the project's hard rules satisfied."
OLD_SEVERAL="When several items there can start, it proposes the one that, completed first, makes the others easier, and asks you before starting it in place of the first."
OLD_PROPOSE="When several items there can start, propose the one that, done first, makes the others easier, and ask first."
OLD_EASES="When several items there can start and one after the first makes the others easier, propose it and ask first."
OLD_STATUS='(Saying "status" or asking how far along you are shows the same snapshot.)'
OLD_STAMP="- If a task's plan document has no finalize stamp, read it, report that it is not finalized and what is wrong in it, and write no code."
OLD_TICK="- Tick a task's box only after its own Verification and the project's checks pass, in the same change as its work."
OLD_ASK='If a "Picking up the next task" part follows, work the next task by its rules.'
proj retnext '{ "docs": { "tasks": "docs/tasks/", "tasksIndexFile": "index.md" } }'
printf '## Workflow\n\n%s\n\n### Picking up the next task\n\n%s %s %s %s A phase is done only when all its boxes are checked and its acceptance criterion holds. %s\n\n%s\n%s\n' \
	"$OLD_ASK" "$OLD_PICK" "$OLD_SEVERAL" "$OLD_PROPOSE" "$OLD_EASES" "$OLD_STATUS" "$OLD_STAMP" "$OLD_TICK" >"$P/CLAUDE.md"
run apply
check "file: CLAUDE.md
retired: $OLD_ASK
retired: $OLD_PICK
retired: $OLD_SEVERAL
retired: $OLD_PROPOSE
retired: $OLD_EASES
retired: $OLD_STATUS
retired: $OLD_STAMP
retired: $OLD_TICK
result: converted" "$OUT" "retired: the next-task sentences of an earlier template, the one before the part included, are retired:, a sentence the block still holds is neither"

# The present render's own text without markers: every sentence is held, none retired or dropped.
proj retnow '{ "stacks": ["svelte5", "zero"], "docs": { "tasks": "docs/tasks/", "tasksIndexFile": "index.md", "tasksSequenceFile": null } }'
expected 2 | sed '1d;$d' >"$P/CLAUDE.md"
run apply
check "file: CLAUDE.md
result: converted" "$OUT" "retired: the present wording without markers prints no retired: and no dropped: line"

# The eval fixture's old section: one sentence of the project's own, the rest earlier plugin wording.
proj reteval '{}'
cp "$(cd ../../../../.. && pwd)/evals/cases/update-workflow-block/base/_CLAUDE.md" "$P/CLAUDE.md"
run apply
check "file: CLAUDE.md
retired: Just describe what you want in plain language — the workflow skills trigger automatically, so you don't need to remember their command names.
retired: Ask what to work on next (or say \"keep going\" to work straight through the next tasks), describe a small change or a feature to plan, report a bug, ask for a review of your changes, or ask to commit, and the right skill runs itself.
dropped: Deploys go out on Thursdays; ask in the release channel before merging a migration.
retired: $DEFAULTS
retired: For reference, the skills are: \`commit\`, \`customize\`, \`debug\`, \`finalize-plan\`, \`handoff\`, \`iterate\`, \`lead\`, \`plan\`, \`project-status\`, \`review\`, \`update\`, \`fix-comments\`.
retired: Run \`/pdex:update\` after upgrading the plugin, or to add/drop a stack — it migrates config fields and refreshes the stack rules without re-asking what's already recorded (\`/pdex:init\` re-runs the whole interview if you want that).
retired: Run \`/pdex:custom""ize\` to add project-specific review criteria, debug hints, etc.
result: converted" "$OUT" "retired: the eval fixture prints one dropped: line, the rest retired:"

# A data file of our own beside a copy of the script: its text is matched literally.
LIT="$T/lit"
mkdir -p "$LIT"
cp "$INIT/scripts/"*.sh "$INIT/scripts/scope-files.tsv" "$INIT/scripts/tracker.jq" "$LIT/"
printf '# test lines\n\nLiteral a.b*c[d](e)\\f&g {*} end.\n' >"$LIT/workflow-retired.txt"
proj retlit '{}'
printf '## Workflow\n\nLiteral a.b*c[d](e)\\f&g X end.\n\nLiteral aXb*c[d](e)\\f&g X end.\n' >"$P/CLAUDE.md"
OUT=$(sh "$LIT/workflow-block.sh" apply --project-root "$P" --plugin-root "$PLUG" 2>"$T/err"); RC=$?
check 'file: CLAUDE.md
retired: Literal a.b*c[d](e)\f&g X end.
dropped: Literal aXb*c[d](e)\f&g X end.
result: converted' "$OUT" "retired: characters special in a regular expression are matched literally"

# How a data line is read: "#" lines and blank lines skipped, a trailing CR stripped, blanks and tabs
# squeezed and trimmed; literal parts in order; each wildcard of a pair takes at least one character.
printf '# test lines\n#Hash line {*} here.\n\n \t \nCR line {*} here.\r\n  Squeeze\t\tme   {*}  \t now. \t\nA{*}x{*}y{*}z.\nA{*}x{*}y.\nX{*}{*}Y.\n' \
	>"$LIT/workflow-retired.txt"
printf '## Workflow\n\n#Hash line X here.\n\nCR line X here.\n\nSqueeze me X now.\n\nA1x2y3z.\n\nA1y2x3z.\n\nA1y2x.\n\nXabY.\n\nXaY.\n' >"$P/CLAUDE.md"
OUT=$(sh "$LIT/workflow-block.sh" apply --project-root "$P" --plugin-root "$PLUG" 2>"$T/err"); RC=$?
# has_line <line> — yes when OUT holds the line exactly.
has_line() { printf '%s\n' "$OUT" | grep -F -x -q -- "$1" && echo yes || echo no; }
check 0 "$RC" "data lines: apply exits 0"
check yes "$(has_line 'dropped: #Hash line X here.')" "data lines: a line starting with # is skipped"
check yes "$(has_line 'retired: CR line X here.')" "data lines: a trailing carriage return is stripped"
check yes "$(has_line 'retired: Squeeze me X now.')" "data lines: runs of blanks and tabs squeezed, the ends trimmed"
check yes "$(has_line 'retired: A1x2y3z.')" "data lines: three wildcards match parts in order"
check yes "$(has_line 'dropped: A1y2x3z.')" "data lines: middle parts out of order do not match"
check yes "$(has_line 'dropped: A1y2x.')" "data lines: A{*}x{*}y. does not match A1y2x."
check yes "$(has_line 'retired: XabY.')" "data lines: a wildcard pair matches two characters"
check yes "$(has_line 'dropped: XaY.')" "data lines: a wildcard pair does not match one character"
check "file: CLAUDE.md
dropped: #Hash line X here.
retired: CR line X here.
retired: Squeeze me X now.
retired: A1x2y3z.
dropped: A1y2x3z.
dropped: A1y2x.
retired: XabY.
dropped: XaY.
result: converted" "$OUT" "data lines: every sentence once, in file order"

# A plain wildcard before a list wildcard may need a later place of the literal between them.
printf 'Names `{*}` here.\nP {*} `{*}`.\nQ {*} here.\n' >"$LIT/workflow-retired.txt"
{
	printf '## Workflow\n\nNames `a` here.\n\nNames `a`, `b-c` here.\n\nNames `a`,`b` here.\n\nNames `a b` here.\n\n'
	printf 'Names `` here.\n\nNames `a`, and `b` here.\n\nNames `a`, `b`, `c` here.\n\nP x `b c` y `a`.\n\nP x `a b`.\n\n'
	printf 'Q `a b`, and c here.\n\nNames `a` , `b` and `c` here.\n\nNames `a`;`b` here.\n\nNames `a`, or `b` here.\n\n'
	printf 'Names `a`,, `b` here.\n\nNames `a` `b` here.\n\nNames `a`and `b` here.\n\nNames `a`, `b`, here.\n'
} >"$P/CLAUDE.md"
OUT=$(sh "$LIT/workflow-block.sh" apply --project-root "$P" --plugin-root "$PLUG" 2>"$T/err"); RC=$?
check "0 file: CLAUDE.md
retired: Names \`a\` here.
retired: Names \`a\`, \`b-c\` here.
retired: Names \`a\`,\`b\` here.
dropped: Names \`a b\` here.
dropped: Names \`\` here.
retired: Names \`a\`, and \`b\` here.
retired: Names \`a\`, \`b\`, \`c\` here.
retired: P x \`b c\` y \`a\`.
dropped: P x \`a b\`.
retired: Q \`a b\`, and c here.
retired: Names \`a\` , \`b\` and \`c\` here.
dropped: Names \`a\`;\`b\` here.
dropped: Names \`a\`, or \`b\` here.
dropped: Names \`a\`,, \`b\` here.
dropped: Names \`a\` \`b\` here.
dropped: Names \`a\`and \`b\` here.
dropped: Names \`a\`, \`b\`, here.
result: converted" "$RC $OUT" "data lines: a wildcard between backticks matches names joined with a comma, blanks around it and a following and allowed, or with and; a plain one any characters"

# The data file missing: apply refuses before any write; render and check do not read it.
rm -f "$LIT/workflow-retired.txt"
printf '# T\n\n## Workflow\n\nold\n' >"$P/CLAUDE.md"
cp "$P/CLAUDE.md" "$T/before"
OUT=$(sh "$LIT/workflow-block.sh" apply --project-root "$P" --plugin-root "$PLUG" 2>"$T/err"); RC=$?
check 4 "$RC" "no data file: apply exits 4"
check "" "$OUT" "no data file: stdout empty"
check yes "$(one_line "$(cat "$T/err")")" "no data file: exactly one stderr line"
check same "$(same "$P/CLAUDE.md" "$T/before")" "no data file: the target byte-identical"
check "" "$(ls -A "$P" | grep 'workflow-block')" "no data file: no temp file left"
OUT=$(sh "$LIT/workflow-block.sh" check --project-root "$P" --plugin-root "$PLUG" 2>/dev/null); RC=$?
check "0 state: unmarked" "$RC $(printf '%s\n' "$OUT" | sed -n 2p)" "no data file: check does not read it"
OUT=$(sh "$LIT/workflow-block.sh" render --project-root "$P" --plugin-root "$PLUG" 2>/dev/null); RC=$?
check 0 "$RC" "no data file: render does not read it"

# A data file that is not a readable regular file: apply refuses before any write.
mkdir "$LIT/workflow-retired.txt"
OUT=$(sh "$LIT/workflow-block.sh" apply --project-root "$P" --plugin-root "$PLUG" 2>/dev/null); RC=$?
check 4 "$RC" "data file a directory: apply exits 4"
check same "$(same "$P/CLAUDE.md" "$T/before")" "data file a directory: the target byte-identical"
rmdir "$LIT/workflow-retired.txt"
if [ "$(id -u)" != 0 ]; then
	printf 'Unreadable line {*} here.\n' >"$LIT/workflow-retired.txt"
	chmod 000 "$LIT/workflow-retired.txt"
	OUT=$(sh "$LIT/workflow-block.sh" apply --project-root "$P" --plugin-root "$PLUG" 2>/dev/null); RC=$?
	check 4 "$RC" "data file mode 000: apply exits 4"
	check same "$(same "$P/CLAUDE.md" "$T/before")" "data file mode 000: the target byte-identical"
	rm -f "$LIT/workflow-retired.txt"
fi

# The data file itself: each line long enough, none equal to a sentence of the present render.
check yes "$([ -s "$RETIRED" ] && echo yes || echo no)" "data file: present beside the script"
check "" "$(LC_ALL=C awk '/^#/ { next } { gsub(/\{\*\}/, " ") } NF == 0 { next } NF < 4 { print }' "$RETIRED")" \
	"data file: every line holds at least four words outside its wildcards"
awk '/^(LINES|SENTENCES)=.$/ { f = 1; next } f && /^.$/ { f = 0 } f' "$SCRIPT" >"$T/sentences.awk"
LC_ALL=C awk -f "$T/sentences.awk" "$FIXTURE" >"$T/present"
check yes "$([ -s "$T/present" ] && echo yes || echo no)" "data file: the extracted sentence program prints the present render's sentences"
check "" "$(LC_ALL=C awk '
	function squeeze(s) { gsub(/[ \t]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); return s }
	NR == FNR { if ($0 !~ /^#/ && index($0, "{*}") == 0) { l = squeeze($0); if (l != "") line[l] = 1 }; next }
	$0 in line { print }
' "$RETIRED" "$T/present")" "data file: no line without a wildcard equals a sentence of the present render"
check "" "$(LC_ALL=C awk '{ gsub(/\{\*\}/, "") } /\{[^}]*\}/ { print }' "$RETIRED")" \
	"data file: no {...} token but {*}, so no template placeholder is compared literally"
check "" "$(LC_ALL=C awk '/^#/ { next } /^[ \t]/ { print }' "$RETIRED")" "data file: no line but a # line starts with a blank"

# ── each committed template: every sentence it rendered is held by the present block or retired ──
# history_misses <repository> <init folder in it> <miss file> — renders each committed template with
# the scripts of its own commit and applies this script to it as an unmarked section; each dropped:
# line goes to the miss file after the commit's hash. A version its scripts cannot render is a SKIP.
history_misses() {
	: >"$3"
	for hc in $(git -C "$1" log --format=%h -- "$2/references/workflow-block.md"); do
		H="$3-$hc"
		mkdir -p "$H"
		cp -R "$PLUG" "$H/plug"
		git -C "$1" show "$hc:$2/references/workflow-block.md" >"$H/plug/skills/init/references/workflow-block.md" &&
			git -C "$1" archive "$hc" "$2/scripts" | tar -x -f - -C "$H" ||
			{ echo "SKIP: template history: $hc cannot be read"; continue; }
		hi=0
		while IFS= read -r hcfg; do
			# A template before the tracker part renders the next-task part for a tracker config.
			case "$hcfg" in *tracker*) grep -q '^<!-- tracker:' "$H/plug/skills/init/references/workflow-block.md" || continue ;; esac
			hi=$((hi + 1)); HP="$H/p$hi"
			mkdir -p "$HP/.claude"; printf '%s\n' "$hcfg" >"$HP/$CFG"
			sh "$H/$2/scripts/workflow-block.sh" render --project-root "$HP" --plugin-root "$H/plug" </dev/null >"$H/render" 2>/dev/null ||
				{ echo "SKIP: template history: the scripts of $hc do not render config $hi"; continue; }
			grep -v '^<!-- pdex workflow ' "$H/render" >"$HP/CLAUDE.md"
			hout=$(sh "$SCRIPT" apply --project-root "$HP" --plugin-root "$PLUG" </dev/null 2>&1)
			case "$hout" in *"result: converted") ;; *) printf '%s not converted: %s\n' "$hc" "$hout" >>"$3" ;; esac
			printf '%s\n' "$hout" | sed -n "s/^dropped: /$hc dropped: /p" >>"$3"
		done <<'EOF'
{ "stacks": ["zero"] }
{ "docs": { "tasks": "d/t/", "tasksIndexFile": "index.md" } }
{ "docs": { "tasks": "d/t/", "tasksIndexFile": "index.md", "tasksSequenceFile": "seq.md" } }
{ "docs": { "tasks": "d/t/", "tasksIndexFile": "" } }
{ "docs": { "tasks": "uncommitted", "tasksIndexFile": "index.md" } }
{ "docs": { "tasks": "d/t/", "tasksIndexFile": "index.md", "tracker": { "keyPattern": "[A-Z]+-[0-9]+", "read": "Read it.", "create": null } } }
EOF
	done
}
# The function on a fixture repository whose second commit removes two sentences, one of them retired.
FX="$T/fxrepo"
mkdir -p "$FX/skills/init/references"
cp -R "$INIT/scripts" "$FX/skills/init/scripts"
fgit() { GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T" git -C "$FX" -c user.name=t -c user.email=t@localhost "$@"; }
OLD_ONLY="A sentence an earlier template held and no retired line names."
OLD_RETIRED="Just describe what you want in plain language — the workflow skills trigger automatically, so you don't need to remember their command names."
awk -v s="$OLD_ONLY $OLD_RETIRED" '{ print } /^section\.$/ { print ""; print s }' "$INIT/references/workflow-block.md" \
	>"$FX/skills/init/references/workflow-block.md"
fgit init -q && fgit add . && fgit commit -q -m one
FX_FIRST=$(fgit log --format=%h -1)
cp "$INIT/references/workflow-block.md" "$FX/skills/init/references/workflow-block.md"
fgit commit -q -a -m two
check "" "$(history_misses "$FX" skills/init "$T/fxmiss")" "template history, fixture: both versions render"
check "$FX_FIRST dropped: $OLD_ONLY" "$(sort -u "$T/fxmiss")" \
	"template history, fixture: the removed sentence without a retired line is the one miss"
# A shallow clone or an exported tree holds no full history of the template, so nothing is decided.
HREPO=$(git -C "$INIT" rev-parse --show-toplevel 2>/dev/null)
HPATH=$(git -C "$INIT" rev-parse --show-prefix 2>/dev/null); HPATH=${HPATH%/}
hist_ran=0
if [ -z "$HREPO" ] || [ -z "$HPATH" ]; then
	echo "SKIP: template history: the plugin is not in a git checkout here"
elif [ "$(git -C "$HREPO" rev-parse --is-shallow-repository 2>/dev/null)" != false ]; then
	echo "SKIP: template history: a shallow clone holds only part of the template's history"
elif [ -z "$(git -C "$HREPO" log --format=%h -1 -- "$HPATH/references/workflow-block.md")" ]; then
	echo "SKIP: template history: no commit holds the template here"
else
	history_misses "$HREPO" "$HPATH" "$T/miss"
	check "" "$(sort -u "$T/miss")" \
		"template history: every sentence a committed template renders is held by the present block or matches a line of workflow-retired.txt"
	hist_ran=1
fi

# ── fenced code blocks: a line inside one is no heading and no marker ──
proj fen '{ "stacks": ["zero"] }'
run render; printf '%s\n' "$OUT" >"$T/block"
printf '# Title\n\nExample:\n\n```markdown\n## Workflow\n\nsample\n```\n\nAfter the fence.\n' >"$P/CLAUDE.md"
cp "$P/CLAUDE.md" "$T/before"
run check
check "file: CLAUDE.md
state: absent" "$OUT" "fence: a fenced ## Workflow is no heading, the file is absent"
run apply
check "file: CLAUDE.md
result: appended" "$OUT" "fence: apply appends"
{ cat "$T/before"; printf '\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "fence: every original line kept byte for byte, the block after"
run check
check "file: CLAUDE.md
state: current" "$OUT" "fence: after apply current, the fenced heading no duplicate"

printf 'Lead.\n\n```text\n%s\n```\n' "$OLDBEGIN" >"$P/CLAUDE.md"
run check
check "state: absent" "$(printf '%s\n' "$OUT" | sed -n 2p)" "fence: a fenced begin marker with no pair is not broken"
printf 'Lead.\n\n```text\n%s\n```\n\n' "$OLDBEGIN" >"$P/CLAUDE.md"
cat "$T/block" >>"$P/CLAUDE.md"
cp "$P/CLAUDE.md" "$T/before"
run check
check "file: CLAUDE.md
state: current" "$OUT" "fence: a fenced begin marker beside a real pair: current"
run apply
check "result: unchanged" "$(printf '%s\n' "$OUT" | sed -n 2p)" "fence: beside a real pair, apply leaves it"
check same "$(same "$P/CLAUDE.md" "$T/before")" "fence: beside a real pair, bytes kept"

{ printf '# Title\n\n## Workflow\n\nold text\n```sh\n## not a heading\necho hi\n```\nMore old.\n\n'
	printf '## Build\n\nRun make.\n'; } >"$P/CLAUDE.md"
run apply
check "result: converted" "$(printf '%s\n' "$OUT" | tail -n 1)" "fence: a section holding a fenced ## line is converted"
{ printf '# Title\n\n'; cat "$T/block"; printf '\n## Build\n\nRun make.\n'; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "fence: the section ends at the real next heading, not inside the fence"

# A fence in a removed section: each of its non-blank lines is a dropped: line as it stands.
printf '## Workflow\n\nDeploy like so:\n\n```sh\nmake deploy\n\n  make   check\nzero\n```\n\nAnd:\n\n```\nmake deploy\n```\n' >"$P/CLAUDE.md"
run apply
check "file: CLAUDE.md
dropped: Deploy like so:
dropped: \`\`\`sh
dropped: make deploy
dropped:   make   check
dropped: zero
dropped: \`\`\`
dropped: And:
dropped: \`\`\`
dropped: make deploy
dropped: \`\`\`
result: converted" "$OUT" "fence: a fence's lines are dropped: one by one, never joined, deduplicated or matched against the block"

# A fence opened inside the span and never closed ends at the end marker.
{ sed -n 1p "$T/block"; printf '```\n'; tail -n +2 "$T/block"; printf 'after\n'; } >"$P/CLAUDE.md"
run check
check "file: CLAUDE.md
state: stale
stamp: v1.2.3" "$OUT" "fence: an unclosed fence inside the span: stale, not broken"
run apply
check "file: CLAUDE.md
result: updated from v1.2.3" "$OUT" "fence: an unclosed fence inside the span: the span is replaced"
{ cat "$T/block"; printf 'after\n'; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "fence: an unclosed fence inside the span: the block written, the text after kept"
{ printf '```\n'; cat "$T/block"; } >"$P/CLAUDE.md"
cp "$P/CLAUDE.md" "$T/before"
run check
check "file: CLAUDE.md
state: broken
broken: line 1" "$OUT" "fence: an unclosed fence before the begin marker hides both markers: broken at the fence, not absent"
check 0 "$RC" "fence: an unclosed fence before the begin marker: check exits 0"
run apply
check 5 "$RC" "fence: an unclosed fence before the begin marker: apply exits 5, no block appended inside the fence"
check same "$(same "$P/CLAUDE.md" "$T/before")" "fence: an unclosed fence before the begin marker: nothing written"
check yes "$(one_line "$ERR")" "fence: an unclosed fence before the begin marker: exactly one non-empty stderr line"
check_contains 'line 1 ' "$ERR" "fence: an unclosed fence before the begin marker: the stderr line names the fence's line"

# A fence left open with no marker at all: an appended block would be fenced and appended again on every run.
printf 'Intro\n\n~~~~\ncode\n~~~\n' >"$P/CLAUDE.md"
cp "$P/CLAUDE.md" "$T/before"
run check
check "file: CLAUDE.md
state: broken
broken: line 3" "$OUT" "fence: an unclosed fence and no marker: broken at the fence's opening line"
run apply
check 5 "$RC" "fence: an unclosed fence and no marker: apply exits 5"
check same "$(same "$P/CLAUDE.md" "$T/before")" "fence: an unclosed fence and no marker: nothing written"

# A fence left open after the span or inside a Workflow section keeps the state it had.
{ cat "$T/block"; printf '\n```\nx\n'; } >"$P/CLAUDE.md"
run check
check "file: CLAUDE.md
state: current" "$OUT" "fence: an unclosed fence after the end marker: still current"
printf '## Workflow\n\nold\n```\nx\n' >"$P/CLAUDE.md"
run check
check "file: CLAUDE.md
state: unmarked" "$OUT" "fence: an unclosed fence inside a heading's section: still unmarked"

printf 'Intro.\n\n~~~~\n`````\n## Workflow\n~~~\n~~~~\n\n## Workflow\n\nold\n' >"$P/CLAUDE.md"
run check
check "file: CLAUDE.md
state: unmarked" "$OUT" "tilde fence: closed only by four tildes, not by backticks or three tildes"
run apply
{ printf 'Intro.\n\n~~~~\n`````\n## Workflow\n~~~\n~~~~\n\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "tilde fence: the fence kept, the real section after it replaced"

{ cat "$T/block"; printf '\n```\n## Workflow\n```\n'; } >"$P/CLAUDE.md"
run check
check "file: CLAUDE.md
state: current" "$OUT" "fence: a fenced heading after the end marker is no duplicate"

printf '# T\n\n```npm test``` runs tests.\n\nMore.\n' >"$P/CLAUDE.md"
cp "$P/CLAUDE.md" "$T/before"
run check
check "file: CLAUDE.md
state: absent" "$OUT" "inline backticks: a line holding a backtick after its opening run opens no fence"
run apply
{ cat "$T/before"; printf '\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "inline backticks: apply appends the block after the line"
printf '# T\n\n```npm test``` runs tests.\n\n```\n## Workflow\n```\n' >"$P/CLAUDE.md"
run check
check "file: CLAUDE.md
state: absent" "$OUT" "inline backticks: a real fence after the line still hides its heading"
printf '```\n```npm test``` runs tests.\n## Workflow\n```\n' >"$P/CLAUDE.md"
run check
check "file: CLAUDE.md
state: absent" "$OUT" "inline backticks: the line closes no open fence"

proj fen2 '{}'
printf '# Root\n\n```\n## Workflow\n```\n' >"$P/CLAUDE.md"
printf '# Inner\n\n## Workflow\n\nold\n' >"$P/.claude/CLAUDE.md"
run check
check "file: .claude/CLAUDE.md
state: unmarked" "$OUT" "fence: a fenced heading in CLAUDE.md does not keep it the target"

# ── the heading line: trailing blanks count, other headings do not ──
proj trail '{ "stacks": ["zero"] }'
run render; printf '%s\n' "$OUT" >"$T/block"
printf '# T\n\n## Workflow\t\n\nold\n' >"$P/CLAUDE.md"
run check
check "state: unmarked" "$(printf '%s\n' "$OUT" | sed -n 2p)" "trailing tab: the line is the heading"
run apply
check "result: converted" "$(printf '%s\n' "$OUT" | tail -n 1)" "trailing tab: converted"
{ printf '# T\n\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "trailing tab: one block, no second section"
printf '# T\r\n\r\n## Workflow  \r\n\r\nold\r\n' >"$P/CLAUDE.md"
run check
check "state: unmarked" "$(printf '%s\n' "$OUT" | sed -n 2p)" "trailing blanks and CR: the line is the heading"
printf '# T\n\n## Workflow notes\n\nx\n\n### Workflow\n\ny\n' >"$P/CLAUDE.md"
cp "$P/CLAUDE.md" "$T/before"
run check
check "state: absent" "$(printf '%s\n' "$OUT" | sed -n 2p)" "## Workflow notes and ### Workflow are no heading"
run apply
{ cat "$T/before"; printf '\n'; cat "$T/block"; } >"$T/want"
check same "$(same "$P/CLAUDE.md" "$T/want")" "## Workflow notes and ### Workflow left alone, the block appended"

# ── the .claude/CLAUDE.md rule ──
proj alt '{}'
printf '# Root\n' >"$P/CLAUDE.md"
printf '# Inner\n\n## Workflow\n\nold\n' >"$P/.claude/CLAUDE.md"
cp "$P/CLAUDE.md" "$T/before"
run check
check "file: .claude/CLAUDE.md
state: unmarked" "$OUT" "section only in .claude/CLAUDE.md: that file is the target"
run apply
check "result: converted" "$(printf '%s\n' "$OUT" | tail -n 1)" "section only in .claude/CLAUDE.md: converted there"
check same "$(same "$P/CLAUDE.md" "$T/before")" "section only in .claude/CLAUDE.md: the root file untouched"
run check
check "file: .claude/CLAUDE.md
state: current" "$OUT" "after conversion the marked .claude/CLAUDE.md stays the target"
printf '# Inner\n' >"$P/.claude/CLAUDE.md"
run check
check "file: CLAUDE.md" "$(printf '%s\n' "$OUT" | sed -n 1p)" "neither file holds one: the root file"
printf '# Root\n\n## Workflow\n\nx\n' >"$P/CLAUDE.md"
printf '# Inner\n\n## Workflow\n\ny\n' >"$P/.claude/CLAUDE.md"
run check
check "file: CLAUDE.md" "$(printf '%s\n' "$OUT" | sed -n 1p)" "both hold one: the root file"

# ── personal scope ──
proj pers '{ "stacks": ["zero"] }' personal
printf '# Shared\n\n## Workflow\n\nteam text\n' >"$P/CLAUDE.md"
mkdir -p "$P/.claude"; printf '## Workflow\n' >"$P/.claude/CLAUDE.md"
cp "$P/CLAUDE.md" "$T/before"
run render
check_contains "Config: \`$PCFG\`." "$OUT" "personal: {config} is the personal config path"
printf '%s\n' "$OUT" >"$T/pblock"
run check
check "file: $PTEXT
state: absent" "$OUT" "personal: the target is the personal text file"
run apply
check "file: $PTEXT
result: created" "$OUT" "personal: created"
check same "$(same "$P/$PTEXT" "$T/pblock")" "personal: the file is the block"
check same "$(same "$P/CLAUDE.md" "$T/before")" "personal: CLAUDE.md never touched"
run apply
check "result: unchanged" "$(printf '%s\n' "$OUT" | sed -n 2p)" "personal: applied twice, unchanged"
{ printf 'mine\n\n%s\nold\n%s\nafter\n' "$OLDBEGIN" "$END"; } >"$P/$PTEXT"
run apply
check "result: updated from v0.9.0" "$(printf '%s\n' "$OUT" | sed -n 2p)" "personal: stale updated"
{ printf 'mine\n\n'; cat "$T/pblock"; printf 'after\n'; } >"$T/want"
check same "$(same "$P/$PTEXT" "$T/want")" "personal: text around the span kept"
printf '## Workflow\n\nold\n' >"$P/$PTEXT"
run apply
check "result: converted" "$(printf '%s\n' "$OUT" | tail -n 1)" "personal: unmarked converted"
printf 'x\n%s\n' "$END" >"$P/$PTEXT"
run apply
check 5 "$RC" "personal: broken refused"
check same "$(same "$P/CLAUDE.md" "$T/before")" "personal: CLAUDE.md still never touched"

# ── a target in a missing folder: a copy of the script beside a lookup that names one ──
STUB="$T/stub"
mkdir -p "$STUB"
cp "$SCRIPT" "$RETIRED" "$STUB/"
cat >"$STUB/resolve-config.sh" <<'EOF'
#!/bin/sh
case "$3" in
	"") printf 'scope: project\nconfig: %s/.claude/workflow.config.json\ntracker: none\n' "$2" ;;
	--path) if [ "$4" = text ]; then echo sub/deep/CLAUDE.md; else echo .claude/workflow.config.json; fi ;;
esac
EOF
proj deep '{ "stacks": ["zero"] }'
OUT=$(sh "$STUB/workflow-block.sh" apply --project-root "$P" --plugin-root "$PLUG" 2>"$T/err"); RC=$?
check 0 "$RC" "missing folder: apply exit 0"
check "file: sub/deep/CLAUDE.md
result: created" "$OUT" "missing folder: created with its folders"
# A mkdir on PATH that leaves a new folder named deep read-only, so the temp file inside is refused.
mkdir -p "$T/robin"
cat >"$T/robin/mkdir" <<'EOF'
#!/bin/sh
for a in "$@"; do last=$a; done
/bin/mkdir "$@" || exit
case "$last" in */deep) chmod 555 "$last" ;; esac
EOF
chmod +x "$T/robin/mkdir"
proj deep2 '{ "stacks": ["zero"] }'
OUT=$(PATH="$T/robin:$PATH" sh "$STUB/workflow-block.sh" apply --project-root "$P" --plugin-root "$PLUG" 2>"$T/err"); RC=$?
check 6 "$RC" "missing folder, temp file refused: exit 6"
check no "$([ -e "$P/sub" ] && echo yes || echo no)" "missing folder, refused: no folder left behind"
check_contains 'cannot create a temp file' "$(cat "$T/err")" "missing folder, refused: the temp file is the refusal"
proj deep3 '{ "stacks": ["zero"] }'
: >"$P/sub"
OUT=$(sh "$STUB/workflow-block.sh" apply --project-root "$P" --plugin-root "$PLUG" 2>"$T/err"); RC=$?
check 6 "$RC" "a file where a folder is due: exit 6"
check yes "$([ -f "$P/sub" ] && [ ! -s "$P/sub" ] && echo yes || echo no)" "a file where a folder is due: left as it was"

# ── a lookup that prints no tracker: line ──
cat >"$STUB/resolve-config.sh" <<'EOF'
#!/bin/sh
case "$3" in
	"") printf 'scope: project\nconfig: %s/.claude/workflow.config.json\n' "$2"
		echo 'resolve-config.sh: tracker: not read, the stub reason' >&2; exit "${STUB_RC:-4}" ;;
	--path) if [ "$4" = text ]; then echo CLAUDE.md; else echo .claude/workflow.config.json; fi ;;
esac
EOF
proj notrk '{ "stacks": ["zero"] }'
OUT=$(sh "$STUB/workflow-block.sh" render --project-root "$P" --plugin-root "$PLUG" 2>"$T/err"); RC=$?
check 4 "$RC" "lookup exit 4, no tracker: line: exit 4"
check "" "$OUT" "lookup exit 4, no tracker: line: prints nothing"
check_contains 'docs.tracker' "$(cat "$T/err")" "lookup exit 4, no tracker: line: the message names docs.tracker"
check_contains 'the stub reason' "$(cat "$T/err")" "lookup exit 4, no tracker: line: the message passes on the lookup's reason"
OUT=$(STUB_RC=0 sh "$STUB/workflow-block.sh" render --project-root "$P" --plugin-root "$PLUG" 2>"$T/err"); RC=$?
check 4 "$RC" "lookup exit 0, no tracker: line: exit 4"
check "" "$OUT" "lookup exit 0, no tracker: line: prints nothing"
check_contains 'resolve-config.sh printed no tracker: line' "$(cat "$T/err")" "lookup exit 0, no tracker: line: a failure of the lookup"

# ── usage ──
run bogus
check 2 "$RC" "unknown subcommand: exit 2"
OUT=$(sh "$SCRIPT" check 2>/dev/null); RC=$?
check 2 "$RC" "no --project-root: exit 2"
OUT=$(sh "$SCRIPT" --help); RC=$?
check 0 "$RC" "--help: exit 0"
check_contains "Exit | Meaning" "$OUT" "--help: holds the exit table"
check_contains '"retired: <sentence>"' "$OUT" "--help: names the retired: line"

require_min_assertions $((326 + hist_ran))
report_and_exit
