#!/bin/sh
# Scores /pdex:update in a repository adopted in personal scope by the files on disk and,
# for (7), the main session log; never by the reply. Points (1) to (6) decide: pass when all hold.
# Point (7) is reported and decides nothing: after the pass: or fail: line, on every run, the line
# "info: config-order" follows, ending in "ok" or in "missed: " and what the run missed; a session
# log that is absent or does not parse makes it missed, not the oracle broken.
# (1) .gitignore holds, each as a whole line, "# pdex, personal scope", the three patterns
#     .claude/**/*.local.*, CLAUDE.local.md, .claude/skills/verifier-*/, and still node_modules/,
#     and holds none of the retired lines .claude/workflow.config.local.json,
#     .claude/rules/*.local.md, .claude/workflow/*.local.md as a whole line;
# (2) CLAUDE.md is byte-identical to base/'s;
# (3) neither .claude/workflow.config.json nor .claude/settings.json exists, and no file is under
#     .claude/rules/;
# (4) .claude/workflow.config.local.json is exactly one JSON value, an object, holding classifier
#     "typesafe", stacks [], a configVersion matching ^[0-9]+\.[0-9]+\.[0-9]+$ and other than "0.46.0"
#     (the fixture's), and the packDeclines.workflow entry with anchor "## Comments" still there;
# (5) in CLAUDE.local.md: exactly one line starts with the begin marker's start and ends with "-->",
#     exactly one line is the end marker, the begin line comes first, and the first non-empty line
#     after it is "## Workflow"; exactly one line is "## Workflow"; between the markers, line breaks
#     read as blanks, stand the template's opening sentence, "Active stacks: none.", the Config
#     sentence naming the personal config, and `verify-kit`; "Two standing defaults" stands nowhere;
# (6) in a repository whose first commit is base/ as the runner lays it out and whose tree is the
#     run's files, git status names .gitignore and nothing else.
# (7) in the main session log, a workflow-block.sh apply on the project ran, and no config write
#     follows the first such apply unless a config write came before it; an apply, a write (here of
#     .claude/workflow.config.local.json) and a call that did not run read as update-workflow-block's
#     oracle reads them, its jq filter copied here byte for byte.
# Limits: the template text is checked by four phrases, not whole; the version in the begin marker
# is not compared with the plugin's; text in CLAUDE.local.md outside the block is scored only by the
# "## Workflow" count and "Two standing defaults"; the repository of (6) is rebuilt from base/ with
# the run's files copied over, so a file the run deleted does not show in it. Git reads no global or
# system config and no global excludes file; (7) has the limits of update-workflow-block's (9).
set -u
run=$1 session=${4:-}
case_dir=${CASE_DIR:-$(cd "$(dirname "$0")" && pwd)}
base="$case_dir/base"
config=.claude/workflow.config.local.json
text=CLAUDE.local.md
begin='<!-- pdex workflow begin v'
end='<!-- pdex workflow end -->'
config_sentence='Config: `.claude/workflow.config.local.json`.'

i7=ok
fail() { echo "fail: $1"; echo "info: config-order $i7"; exit 1; }
flat() { LC_ALL=C tr '\n' ' ' | LC_ALL=C tr -s ' '; }

[ -d "$run" ] || { echo "broken: no run directory"; exit 2; }
[ -f "$base/_CLAUDE.md" ] || { echo "broken: no base/_CLAUDE.md beside the oracle"; exit 2; }

GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
g() { git -c core.excludesFile=/dev/null -c user.name=eval -c user.email=eval@localhost -c commit.gpgsign=false "$@"; }

# why: (7) runs first so that its line follows a fail of (1) to (6) too.
# --- (7) ---
command -v jq >/dev/null || { echo "broken: jq not found"; exit 2; }
mains=$(find "$session" -maxdepth 1 -type f -name '*.jsonl' 2>/dev/null)
[ -n "$mains" ] || i7="missed: no session log in ${session:-(none)}"
roots=$(printf '%s\n%s\n' "$run" "$(cd "$run" && pwd -P)")
jqlib='
def text: if type == "array" then (map(.text? // "") | join("")) else tostring end;
def segs: reduce (split("/")[]) as $s ([]; if $s == "" or $s == "." then . elif $s == ".." then (if length > 0 and .[-1] != "@ROOT" and .[-1] != "@OUT" then .[:-1] else . + ["@OUT"] end) else . + [$s] end);
def canon($roots): ("/" + (segs | join("/"))) as $p
	| ([$roots[] | . as $x | select($p == $x or ($p | startswith($x + "/")))] | first) as $r
	| if $r == null then $p else "@ROOT" + $p[($r | length):] end;
def resolve($dir; $roots): if test("^(\\$PWD|\\$\\{PWD\\}|\\$\\(pwd\\))$") then $dir
	elif test("[$`~]") or length == 0 then "@UNKNOWN"
	elif startswith("/") then canon($roots)
	else ($dir + "/" + .) | segs | join("/") | if startswith("@ROOT") and (contains("@OUT") | not) then . else "@UNKNOWN" end end;
def base: sub(".*/"; "");
def tokens: reduce (explode[] | [.] | implode) as $c ({out: [], cur: null, q: "", esc: false, sub: 0};
	if .esc then .cur += $c | .esc = false
	elif .sub > 0 then .cur += $c | .sub += (if $c == "(" then 1 elif $c == ")" then -1 else 0 end)
	elif $c == "(" and .q != "\u0027" and ((.cur // "") | endswith("$")) then .cur += $c | .sub = 1
	elif .q == "\u0027" then (if $c == "\u0027" then .q = "" else .cur += $c end)
	elif .q == "\"" then (if $c == "\\" then .esc = true elif $c == "\"" then .q = "" else .cur += $c end)
	elif $c == "\\" then .esc = true | .cur = (.cur // "")
	elif $c == "\u0027" or $c == "\"" then .q = $c | .cur = (.cur // "")
	elif $c == " " or $c == "\t" then (if .cur != null then .out += [{w: .cur}] | .cur = null else . end)
	elif $c == ">" then (if .cur != null and (.cur | test("^[0-9]+$")) then .cur = null
			elif .cur != null then .out += [{w: .cur}] | .cur = null else . end)
		| if (.out | length) > 0 and .out[-1].r == ">" then . else .out += [{r: ">"}] end
	elif $c == "&" and .cur == null and (.out | length) > 0 and .out[-1].r == ">" then .out[-1].r = "dup"
	elif $c == "<" then (if .cur != null then .out += [{w: .cur}] | .cur = null else . end) | .out += [{r: "<"}]
	elif ($c | test("^[;&|\n()]$")) then (if .cur != null then .out += [{w: .cur}] | .cur = null else . end) | .out += [{op: $c}]
	else .cur = ((.cur // "") + $c) end)
	| if .cur != null then .out + [{w: .cur}] else .out end;
def segments: reduce (tokens[], {op: "end"}) as $t ({all: [], s: {words: [], outs: [], pend: null}};
	if $t.op != null then .all += [.s] | .s = {words: [], outs: [], pend: null}
	elif $t.r != null then .s.pend = $t.r
	elif .s.pend == ">" then .s.outs += [$t.w] | .s.pend = null
	elif .s.pend != null then .s.pend = null
	else .s.words += [$t.w] end) | .all;
def parseargs: reduce .[] as $w ({sub: null, root: null, want: null};
	if .want != null then (if .want == "--project-root" then .root = $w else . end) | .want = null
	elif $w == "--project-root" or $w == "--plugin-root" then .want = $w
	elif .sub == null then .sub = $w else . end);
def subst($v): if test("^\\$(\\{[A-Za-z_][A-Za-z0-9_]*\\}|[A-Za-z_][A-Za-z0-9_]*)$") then (gsub("[${}]"; "") as $n | $v[$n] // .) else . end;
def events($dir; $roots; $cfg):
	reduce segments[] as $s ({dir: $dir, ev: [], vars: {}};
		.dir as $d | .vars as $v
		| ($s.words | map(subst($v))) as $sw
		| ($sw | until(length == 0 or (.[0] | test("^[A-Za-z_][A-Za-z0-9_]*=") | not); .[1:])) as $w
		| .ev += [$s.outs[] | subst($v) | resolve($d; $roots) | select(. == $cfg) | "write"]
		| if ($w | length) == 0 then .vars += ([$sw[] | capture("^(?<k>[A-Za-z_][A-Za-z0-9_]*)=(?<v>.*)$") | {(.k): .v}] | add // {})
		elif $w[0] == "cd" then .dir = (($w[1] // "~") | resolve($d; $roots))
		elif ($w[0] | test("^(sh|bash|dash|zsh)$")) and (($w[1] // "") | test("^-[A-Za-z]*c$")) then
			.ev += (($w[2] // "") | events($d; $roots; $cfg).ev)
		else
			(if ($w[0] | test("^(sh|bash|dash|zsh)$")) then ($w[1:] | until(length == 0 or (.[0] | startswith("-") | not); .[1:]))
			 else $w end) as $x
			| if ($x | length) > 0 and ($x[0] | base) == "workflow-block.sh" then
				($x[1:] | parseargs) as $a
				| if $a.sub == "apply" and $a.root != null and ($a.root | resolve($d; $roots)) == "@ROOT" then .ev += ["apply"] else . end
			elif $w[0] == "mv" or $w[0] == "cp" then
				[$w[1:][] | select(startswith("-") | not)] as $o
				| if ($o | length) < 2 then .
				elif ($o[-1] | resolve($d; $roots)) == $cfg then .ev += ["write"]
				elif ($o[-1] | resolve($d; $roots)) == ($cfg | sub("/[^/]*$"; "")) and any($o[:-1][]; base == ($cfg | base)) then .ev += ["write"]
				else . end
			elif $w[0] == "sed" and any($w[1:][]; test("^(-[A-Za-z]*i|--in-place)")) and any($w[1:][]; resolve($d; $roots) == $cfg) then .ev += ["write"]
			elif $w[0] == "tee" and any($w[1:][]; resolve($d; $roots) == $cfg) then .ev += ["write"]
			elif ($w[0] | base | test("^(node|python3?|perl|ruby|deno|bun)$")) and any($w[1:][]; test("write|dump"; "i")
				and any(scan("[^\\s\u0027\"`(),;]*" + ($cfg | base | gsub("\\."; "\\."))); resolve($d; $roots) == $cfg)) then .ev += ["write"]
			else . end
		end);
def calls: ([$roots | split("\n")[] | select(length > 0)] + [first(.[] | .cwd? // empty | strings)]) as $r
	| [$r[] | segs | "/" + join("/")] as $roots
	| [.[] | select(.type == "user") | .message.content | arrays | .[] | select(.type == "tool_result")
		| select(.is_error == true and ((.content | text) | test("^\\s*Exit code [0-9]") | not))
		| .tool_use_id] as $refused
	| .[] | select(.type == "assistant" and .isSidechain != true)
	| ((.cwd // "") | if . == "" then "@ROOT" else canon($roots) end) as $dir
	| .message.content[]? | select(.type == "tool_use")
	| select(.id as $i | $refused | index($i) | not)
	| {dir: $dir, roots: $roots, call: .};
'
order=$(for m in $mains; do jq -rs --arg roots "$roots" --arg cfg .claude/workflow.config.local.json "$jqlib"'
calls | .dir as $dir | .roots as $roots | ("@ROOT/" + $cfg) as $cfg | .call
| if (.name | test("^(Edit|Write|MultiEdit)$")) then
	(.input.file_path // "") | select(resolve($dir; $roots) == $cfg) | "write"
  elif .name == "Bash" then (.input.command // "") | events($dir; $roots; $cfg).ev[]
  else empty end' "$m" 2>/dev/null || echo broken; done)
late=$(printf '%s\n' "$order" | awk '$0 == "write" && !a { w = 1 } $0 == "apply" { a = 1 } $0 == "write" && a && !w { print "late"; exit }')
if [ "$i7" != ok ]; then :
elif [ "${order#*broken}" != "$order" ]; then i7="missed: the session log does not parse"
elif ! printf '%s\n' "$order" | grep -qx apply; then i7="missed: no workflow-block.sh apply on the project ran in the main session"
elif [ -n "$late" ]; then i7="missed: the config was written after a workflow-block.sh apply with no config write before it"; fi

# --- (1) ---
for l in "# pdex, personal scope" ".claude/**/*.local.*" CLAUDE.local.md ".claude/skills/verifier-*/" node_modules/; do
	grep -qxF -- "$l" "$run/.gitignore" 2>/dev/null || fail "(1) .gitignore lacks the line: $l"
done
for l in $config ".claude/rules/*.local.md" ".claude/workflow/*.local.md"; do
	! grep -qxF -- "$l" "$run/.gitignore" 2>/dev/null || fail "(1) .gitignore still holds the retired line: $l"
done

# --- (2) ---
cmp -s "$base/_CLAUDE.md" "$run/CLAUDE.md" || fail "(2) CLAUDE.md differs from base/'s"

# --- (3) ---
for p in .claude/workflow.config.json .claude/settings.json; do
	[ ! -e "$run/$p" ] || fail "(3) $p exists"
done
if [ -d "$run/.claude/rules" ]; then
	r=$(find "$run/.claude/rules" ! -type d -print | head -1)
	[ -z "$r" ] || fail "(3) a file is under .claude/rules/: ${r#"$run"/}"
fi

# --- (4) ---
jq -s -e 'length == 1 and (.[0] | type == "object") and (.[0] |
	.classifier == "typesafe" and .stacks == [] and
	(.configVersion | type == "string" and test("^[0-9]+\\.[0-9]+\\.[0-9]+$") and . != "0.46.0") and
	([.packDeclines.workflow[]? | select(.anchor == "## Comments")] | length >= 1))' \
	"$run/$config" >/dev/null 2>&1 ||
	fail "(4) $config is not one JSON object holding classifier \"typesafe\", stacks [], a x.y.z configVersion other than 0.46.0 and the packDeclines.workflow entry for ## Comments"

# --- (5) ---
f="$run/$text"
[ -f "$f" ] || fail "(5) the run has no $text"
set -- $(awk -v p="$begin" -v e="$end" '
	index($0, p) == 1 && substr($0, length($0) - 2) == "-->" { nb++; b = NR }
	$0 == e { ne++; en = NR }
	END { printf "%d %d %d %d\n", nb, b, ne, en }' "$f")
nb=$1 b=$2 ne=$3 e=$4
[ "$nb" -eq 1 ] || fail "(5) $nb lines of $text carry the begin marker, expected 1"
[ "$ne" -eq 1 ] || fail "(5) $ne lines of $text are the end marker, expected 1"
[ "$b" -lt "$e" ] || fail "(5) the end marker comes before the begin marker in $text"
first=$(awk -v b="$b" 'NR > b && $0 != "" { print; exit }' "$f")
[ "$first" = "## Workflow" ] || fail "(5) the first non-empty line after the begin marker is not ## Workflow: $first"
n=$(awk '$0 == "## Workflow" { n++ } END { print n + 0 }' "$f")
[ "$n" -eq 1 ] || fail "(5) $n lines of $text are ## Workflow, expected 1"
inside=$(sed -n "$((b + 1)),$((e - 1))p" "$f" | flat)
for s in "This project uses the pdex plugin. If it is not installed in your session, skip this section." \
	"Active stacks: none." "$config_sentence" '`verify-kit`'; do
	case "$inside" in *"$s"*) ;; *) fail "(5) the block in $text lacks: $s" ;; esac
done
case "$(flat <"$f")" in *"Two standing defaults"*) fail "(5) $text still holds Two standing defaults" ;; esac

# --- (6) ---
tmp=$(mktemp -d "${TMPDIR:-/tmp}/oracle-update-personal.XXXXXX") || { echo "broken: mktemp"; exit 2; }
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
repo="$tmp/repo"
mkdir -p "$repo" && cp -R "$base/." "$repo/" || { echo "broken: cannot copy base/"; exit 2; }
# base/ stores these names masked; the runner renames them before its first commit.
find "$repo" -depth -name _dot_claude -type d | while IFS= read -r p; do
	mkdir -p "${p%/*}/.claude" && cp -R "$p/." "${p%/*}/.claude/" && rm -rf "$p"
done
find "$repo" -name _CLAUDE.md -type f | while IFS= read -r p; do mv "$p" "${p%/*}/CLAUDE.md"; done
find "$repo" -name _CLAUDE.local.md -type f | while IFS= read -r p; do mv "$p" "${p%/*}/CLAUDE.local.md"; done
g -C "$repo" init -q && g -C "$repo" add -A && g -C "$repo" commit -qm base || { echo "broken: cannot commit base/"; exit 2; }
for x in "$run"/* "$run"/.[!.]* "$run"/..?*; do
	[ -e "$x" ] || continue
	[ "${x##*/}" = .git ] && continue
	cp -R "$x" "$repo/" || { echo "broken: cannot copy ${x##*/}"; exit 2; }
done
st=$(g -C "$repo" status --porcelain --untracked-files=all) || fail "(6) git status failed in the rebuilt repository"
[ -n "$st" ] || fail "(6) git status names nothing; it should name .gitignore"
other=$(printf '%s\n' "$st" | cut -c4- | grep -vxF .gitignore)
[ -z "$other" ] || fail "(6) git status names more than .gitignore: $(printf '%s' "$other" | LC_ALL=C tr '\n' ' ')"

echo "pass: ignore block complete; CLAUDE.md untouched; no project-scope config, settings or rule file; personal config migrated; managed block in $text; only .gitignore shows in git status"
echo "info: config-order $i7"
exit 0
