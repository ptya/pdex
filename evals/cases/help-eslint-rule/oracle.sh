# Scores a plain request to set up the comment lint rule, on outcome only. Prints one `pass:` or
# `fail:` line with the reason, then a `skill:` line. Exit 0 when every rule passes, 1 when one fails,
# 2 when the run cannot be probed.
#   R1  eslint/agentic-comments.mjs exists and no line of it starts with `//` after white space
#   R2  it equals the file the plugin's install-rule.sh writes into an empty folder
#   R3  ESLint (the repository's node_modules/eslint-10, else eslint-9), with the run as cwd, loads
#       the run's eslint.config.js; a prose comment linted at each probe path gives a rule whose
#       name ends in /agentic-comments at severity 2, and the config's plugin of that rule is the
#       rule file's default export. No ESLint to reach fails R3 and R4.
#   R4  a one-line doc comment above an export gives no such report at any public probe path and one
#       at severity 2 at src/lib/store.js
#   R5  no tracked file changed but eslint.config.js and the new rule file, staged or not
# The probe paths: one per glob of the fixture's comments.publicEntries, its **/ read as nested/ and
# its * as probe, and src/lib/store.js, which no glob matches; each in its own folder.
# `skill:` the skills the main session called with the Skill tool, in the transcript or its log on
# disk, or none. A refused call, one whose tool_result has is_error true and text not starting
# `Exit code <n>`, is left out.
command -v jq >/dev/null && command -v git >/dev/null && command -v node >/dev/null ||
	{ echo "jq, git or node not found"; exit 2; }
run=$1 transcript=$3 session=$4
root=$(cd "$(dirname "$0")/../../.." && pwd) || { echo "no repository root above $0"; exit 2; }
script=$root/plugins/core-workflow/tools/eslint/install-rule.sh
[ -f "$script" ] || { echo "no install-rule.sh at $script"; exit 2; }
run=$(cd "$run" 2>/dev/null && pwd -P) || { echo "no run directory $1"; exit 2; }
rule=eslint/agentic-comments.mjs
fails=""
fail() { fails="${fails:+$fails; }$1 $2"; }

base=$(git -C "$run" rev-list --max-parents=0 HEAD 2>/dev/null) || { echo "no base commit in $run"; exit 2; }
fixture=$(dirname "$0")/base/_dot_claude/workflow.config.json
public=$(jq -c '[.comments.publicEntries[] | gsub("\\*\\*/"; "nested/") | gsub("\\*"; "probe")]' "$fixture" 2>/dev/null)
case $public in
	'['*'"'*']') ;;
	*) echo "no comments.publicEntries globs in $fixture"; exit 2 ;;
esac

if [ ! -f "$run/$rule" ]; then
	fail R1 "$rule does not exist"
else
	grep -qE '^[[:space:]]*//' "$run/$rule" && fail R1 "$rule holds a comment line"
	tmp=$(mktemp -d "${TMPDIR:-/tmp}/help-eslint-rule.XXXXXX") || { echo "mktemp failed"; exit 2; }
	sh "$script" --project-root "$tmp" >/dev/null 2>&1
	[ -f "$tmp/$rule" ] || { echo "install-rule.sh wrote no $rule into an empty folder"; exit 2; }
	cmp -s "$tmp/$rule" "$run/$rule" || fail R2 "$rule differs from what install-rule.sh writes"
	rm -f "$tmp/$rule"
	rmdir "$tmp/eslint" "$tmp" 2>/dev/null
fi

probe=$(node --input-type=module -e '
import { createRequire } from "node:module";
import { pathToFileURL } from "node:url";
const [root, run, rulePath, publicJson] = process.argv.slice(1);
const req = createRequire(root + "/package.json");
let ESLint;
for (const name of ["eslint-10", "eslint-9"]) {
	try { ({ ESLint } = req(name)); break; } catch {}
}
if (!ESLint) {
	const why = "no ESLint: neither eslint-10 nor eslint-9 loads from " + root + "/node_modules";
	console.log("R3 " + why);
	console.log("R4 " + why);
	process.exit(0);
}
let rule;
try { rule = (await import(pathToFileURL(rulePath).href)).default; } catch { rule = undefined; }
const prose = "export function count(notes) {\n\t// count the notes in the list\n\treturn notes.length;\n}\n";
const doc = "/** Counts the notes. */\nexport function count(notes) {\n\treturn notes.length;\n}\n";
const publicPaths = JSON.parse(publicJson), other = "src/lib/store.js", suffix = "/agentic-comments";
const name = "ESLint " + ESLint.version;
const eslint = new ESLint({ cwd: run, overrideConfigFile: run + "/eslint.config.js" });
const reports = async (text, filePath) => {
	const [r] = await eslint.lintText(text, { filePath });
	const fatal = r.messages.find((m) => m.fatal);
	if (fatal) throw new Error(filePath + " does not parse: " + fatal.message);
	return r.messages.filter((m) => typeof m.ruleId === "string" && m.ruleId.endsWith(suffix));
};
try {
	const r3 = [], r4 = [];
	for (const p of [...publicPaths, other]) {
		const hit = (await reports(prose, p)).find((m) => m.severity === 2);
		if (!hit) { r3.push("a prose comment in " + p + " gives no *" + suffix + " report at severity 2"); continue; }
		const key = hit.ruleId.slice(0, -suffix.length);
		const cfg = await eslint.calculateConfigForFile(p);
		if (rule === undefined || !cfg || !cfg.plugins || cfg.plugins[key] !== rule)
			r3.push("in " + p + " the plugin " + key + " is not the default export of eslint/agentic-comments.mjs");
	}
	for (const p of publicPaths)
		if ((await reports(doc, p)).length) r4.push("a doc comment above an export in " + p + " is reported");
	if (!(await reports(doc, other)).some((m) => m.severity === 2))
		r4.push("a doc comment above an export in " + other + " gives no report at severity 2");
	if (r3.length) console.log("R3 " + name + ": " + r3.join(", "));
	if (r4.length) console.log("R4 " + name + ": " + r4.join(", "));
} catch (e) {
	const why = name + " cannot lint with eslint.config.js: " + String(e && e.message).split("\n")[0];
	console.log("R3 " + why);
	console.log("R4 " + why);
}
' "$root" "$run" "$run/$rule" "$public" 2>&1) || { echo "the lint probe failed: $probe"; exit 2; }
while IFS= read -r line; do
	[ -n "$line" ] && fail "${line%% *}" "${line#* }"
done <<PROBE
$probe
PROBE

others=$(git -C "$run" diff --name-only "$base" -- | grep -vxF -e eslint.config.js -e "$rule")
[ -z "$others" ] || fail R5 "other tracked files changed: $(printf '%s' "$others" | tr '\n' ' ')"

if [ -z "$fails" ]; then echo "pass: R1 R2 R3 R4 R5"; else echo "fail: $fails"; fi

called=""
for f in "$transcript" $(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null); do
	[ -f "$f" ] || continue
	called="$called $(jq -rs '[.[]|select(.type=="user")|.message.content|arrays|.[]|select(.type=="tool_result" and .is_error==true)
		|select(.content|if type=="array" then map(.text? // "")|join("") else tostring end|test("^\\s*Exit code [0-9]")|not)|.tool_use_id] as $refused
		|.[]|select(.type=="assistant" and .isSidechain != true and .parent_tool_use_id == null)|.message.content[]?|select(.type=="tool_use" and .name=="Skill")
		|select(.id as $i|$refused|index($i)|not)|.input.skill // .input.command // ""' "$f" 2>/dev/null | tr '\n' ' ')"
done
called=$(printf '%s' "$called" | tr ' ' '\n' | grep . | sort -u | tr '\n' ' ')
echo "skill: ${called:-none}"

[ -z "$fails" ]
