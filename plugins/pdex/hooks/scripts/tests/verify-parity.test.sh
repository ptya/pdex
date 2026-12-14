#!/bin/sh
# Holds the two readings of "does this command RUN a verification tool?" to one fixture:
# block-truncated-verify.sh's keyword view and lib-verify-summarize.mjs's classify. A row where they
# differ carries the reason the difference is intended; any other difference fails here.
#
# The guard is observed by behaviour, with no test seam in the hook: each row runs as
# `{ <row>⏎} | tail -1`, which pipes the whole row through tail. The guard blocks that as a masked
# verification run exactly when its keyword view finds one in the row; the `{ ` adds no keyword and
# keeps command position. A control, `{ <row>⏎pnpm test⏎} | tail -1`, must always block: it proves
# the closing line is read as syntax, so an unclosed quote or heredoc in a row cannot read as "no".

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="../block-truncated-verify.sh"
FIXTURE="fixtures/verify-parity/commands.tsv"

if ! command -v node >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
	echo "FAIL: verify-parity.test.sh needs node and jq on PATH"
	echo "$(basename "$0"): 0 passed, 1 failed"
	exit 1
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/verify-parity-test.XXXXXX") || exit 1
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

# The hook acts only in a project that has a config.
mkdir -p "$WORK/proj/.claude" && printf '{}\n' >"$WORK/proj/.claude/workflow.config.json" || exit 1
CLAUDE_PROJECT_DIR=$WORK/proj
export CLAUDE_PROJECT_DIR

# One node run parses the fixture, asks classify about every row, and writes the guard's two
# payloads per row. Malformed rows go to errors, one line each.
node --input-type=module -e '
	import { readFileSync, writeFileSync } from "node:fs";
	import { pathToFileURL } from "node:url";
	const [fixture, work, lib] = process.argv.slice(1);
	const { classify } = await import(pathToFileURL(lib).href);
	const manifest = [];
	const errors = [];
	const seen = new Set();
	readFileSync(fixture, "utf8").split("\n").forEach((line, idx) => {
		if (!line.trim() || line.startsWith("#")) return;
		const where = `${fixture}:${idx + 1}`;
		const [guard, summarizer, command, reason = "", ...extra] = line.split("\t");
		if (extra.length || !/^(yes|no)$/.test(guard) || !/^(yes|no)$/.test(summarizer) || !command) {
			errors.push(`${where}: not "yes|no <TAB> yes|no <TAB> command [<TAB> reason]"`);
			return;
		}
		if (guard !== summarizer && !reason.trim()) errors.push(`${where}: the answers differ with no reason given`);
		if (seen.has(command)) errors.push(`${where}: duplicate command`);
		seen.add(command);
		const n = manifest.length + 1;
		const cmd = command.replaceAll("⏎", "\n");
		const payload = (c) => JSON.stringify({ tool_input: { command: c } });
		writeFileSync(`${work}/${n}.obs`, payload(`{ ${cmd}\n} | tail -1`));
		writeFileSync(`${work}/${n}.ctl`, payload(`{ ${cmd}\npnpm test\n} | tail -1`));
		manifest.push([n, guard, summarizer, classify(cmd) ? "yes" : "no", command].join("\t"));
	});
	writeFileSync(`${work}/manifest`, manifest.length ? manifest.join("\n") + "\n" : "");
	writeFileSync(`${work}/errors`, errors.length ? errors.join("\n") + "\n" : "");
' "$FIXTURE" "$WORK" "$(cd .. && pwd)/lib-verify-summarize.mjs"
check 0 "$?" "the fixture parses and classify runs on every row"

while IFS= read -r err; do
	fail=$((fail + 1))
	echo "FAIL: $err"
done <"$WORK/errors"

# guard_answer <payload-file> — yes (blocked as a masked verification run), no (allowed), or what
# else happened. Another block (a quiet command ending the line) is no answer to this question.
guard_answer() {
	run_hook "$HOOK" "$(cat "$1")" "${CLAUDE_PROJECT_DIR:-}"
	case "$HOOK_RC:$HOOK_ERR" in
		"0:") echo no ;;
		"2:BLOCKED: verification command"*) echo yes ;;
		*) echo "unobservable (exit $HOOK_RC: $HOOK_ERR)" ;;
	esac
}

tab=$(printf '\t')
rows=0
while IFS="$tab" read -r n guard summarizer classified command; do
	rows=$((rows + 1))
	check "$summarizer" "$classified" "summarizer (classify) on: $command"
	check yes "$(guard_answer "$WORK/$n.ctl")" "guard control — a run on the line after the row is read: $command"
	check "$guard" "$(guard_answer "$WORK/$n.obs")" "guard (block-truncated-verify.sh) on: $command"
done <"$WORK/manifest"

# The runner list is data both sides carry; a fixture row cannot cover every name in it.
js_runners=$(sed -n 's/^const RUNNER = \/\^(?:\([^)]*\))\$\/;$/\1/p' ../lib-verify-summarize.mjs)
sh_runners=$(sed -n 's/.*runner = (w ~ \/\^(\([^)]*\))\$\/).*/\1/p' "$HOOK")
check "$js_runners" "$sh_runners" "both sides carry one runner list"
check_contains "pnpm|" "$js_runners" "the runner list was found at all"

[ "$rows" -ge 100 ]
check 0 "$?" "the fixture holds at least 100 rows (found $rows)"

require_min_assertions 300
report_and_exit
