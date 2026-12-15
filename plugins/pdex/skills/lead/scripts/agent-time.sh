#!/bin/sh
# agent-time.sh — measures the agents a Claude Code session spawned: how long they ran, how much of
# that ran alone, how the run splits into groups and check rounds, and how often a test run or a
# file read repeated work another agent had already done.
#
# ── WHERE THE LOGS ARE ───────────────────────────────────────────────────────────────────
# The session log is `<id>.jsonl`. The agents it spawned log to `<id>/subagents/agent-<x>.jsonl`,
# each beside an `agent-<x>.meta.json` whose `toolUseId` is the id of the Agent tool_use in the
# session log that spawned it. That id is the only join. A nested agent, one spawned by an agent
# of the session, logs in the same folder with the id of the Agent tool_use in its parent's log;
# its log is read for its Edit, Write and NotebookEdit calls only. A log whose meta names neither
# is not read at all.
#
# ── WHAT A RECORD CARRIES ────────────────────────────────────────────────────────────────
# A spawn is a tool_use named Agent (Task in older logs) inside an `assistant` record; the record's
# `timestamp` is the spawn time. An agent's end is the latest `timestamp` in its own log; records
# without one (`api-request-blob`) are skipped. Tool calls are the tool_use blocks of `assistant`
# records, timed by their record.
#
# ── VALUES OF A LOG ARE DATA ─────────────────────────────────────────────────────────────
# A description, a prompt, a command or a path from a log reaches jq only, never `sh -c` or `eval`,
# and none is printed. The only paths the shell handles are the session log given and the meta and
# log files found beside it by glob.
#
# ── IT WRITES NOTHING ────────────────────────────────────────────────────────────────────
# No temp file: each stage's output is held in a variable or piped into the next.
#
# POSIX sh + jq only. Invocable as `sh agent-time.sh …`.

PROG=$(basename "$0")

# One jq (Oniguruma) regular expression per line, matched against one word of a simple command: a
# word that matches is a test file path, and the call executes it when the word is in the place
# `testfiles` reads.
TEST_PATTERNS='[^/]\.test\.sh$
(^|/)run-all\.sh$'

# One command per line: its command word, then either an option it must carry (a word starting
# with -) or the subcommand it must have (any other word). A simple command that matches a line
# changes files.
EDIT_COMMANDS='cp
mv
patch
git apply
git checkout
git restore
git stash
sed -i
sed --in-place
perl -i'

# One command per line: its command word, a subcommand, and the word after that subcommand. A
# simple command that matches a line changes no files, though it matches a line of EDIT_COMMANDS.
NO_EDIT_COMMANDS='git stash list
git stash show'

EX_OK=0
EX_NOLOG=2
EX_NOSPAWN=3
EX_NOJQ=4
EX_USAGE=64

usage() {
	printf 'Usage:\n  %s <session.jsonl> [--since <ISO time>] [--until <ISO time>]\n  %s --help\n' "$PROG" "$PROG"
	cat <<'EOF'

Reads one Claude Code session log and, in the folder <session>/subagents/ beside it, the logs of
the agents the session spawned and, for their Edit, Write and NotebookEdit calls only, the logs of
the agents those agents spawned. It prints key lines, writes nothing and reads nothing else.
No value of a log (a prompt, a description, a path) is printed.

Arguments:
  <session.jsonl>       The session log.
  --since <ISO time>    Count only agents spawned at or after this time.
  --until <ISO time>    Count only agents spawned before this time.
                        An ISO time carries its zone, Z or an offset with minutes
                        (+01:00 or +0100, not +01): 2026-11-16T19:00+01:00 or
                        2026-11-16T18:00:00Z. Seconds and fractions are optional.
  --                    Ends the options: the word after it is the session log, even one that starts with -.

Definitions:
  * An agent is a spawn of the session whose agent log is found; the window is bound by spawn time.
  * An agent's time runs from its spawn to the last record of its own log.
  * Kind, from the agent's own log: write = at least one Edit, Write or NotebookEdit call; run =
    none of those and no Read, Grep or Glob call, whether or not it ran a command; read =
    otherwise.
    Known limit: an edit made through a shell command is not seen, so such an agent is run or read.
  * A group is a maximal set of agents whose time spans overlap or chain by overlap. Spans that
    only touch do not overlap: an agent spawned at the instant the last of them ends starts a new
    group.
  * A round is a group that holds a read or run agent
    where the group right before it held a write agent (the check of a change).
  * Alone time: seconds in which exactly one agent runs.
  * A test run is a Bash call that executes a test file (a path ending .test.sh, or run-all.sh):
    the path is the command word of a simple command, or the script argument of sh or bash with
    options between them allowed, an option's argument too (bash -o pipefail x.test.sh). A
    redirection glued to the path is no part of it. A call that only names the file (grep, sed,
    cat) is no test run, nor is a syntax check (sh -n, bash -n, bash -o noexec). A call running
    several counts once per file, and the file is known by its basename.
    Quotes are read as the shell reads them: a separator inside quotes splits nothing, and a
    command substitution inside double quotes runs;
    the command string of sh -c or bash -c is read as commands.
    A here-document body and a comment are no commands.
  * A test run is repeated when the same file ran before, in any agent of the window, with no
    edit between the two runs. An edit is an Edit, Write or NotebookEdit call or a Bash call that
    changes files, by the session itself or by any agent of the session; or an Edit, Write or
    NotebookEdit call by an agent one of those agents spawned. The commands of one Bash call
    count in their order: an edit before a run in the same call lies between the two runs.
  * A Bash call changes files when a simple command in it has one of these command words, with
    the option it must carry (-i also as -i.bak or in a flag cluster such as -pi) or the
    subcommand it must have:
EOF
	printf '%s\n' "$EDIT_COMMANDS" | sed 's/^/      /'
	printf '    except these, which change no file:\n'
	printf '%s\n' "$NO_EDIT_COMMANDS" | sed 's/^/      /'
	cat <<'EOF'
  * A file read again is a Read call on a path
    that a DIFFERENT agent of the window read at an earlier time, whole or in part.

Report (one key: value per line on stdout, in this order):
  agents:              agents in the window
  agents_write:        of them, write agents
  agents_read:         read agents
  agents_run:          run agents
  agent_seconds:       the sum of agent times
  busy_seconds:        seconds in which at least one agent runs
  alone_seconds:       seconds in which exactly one agent runs
  alone_share:         alone_seconds over agent_seconds (the share of agent time spent with one
                       agent running alone), a percentage without decimals
  groups:              one token per group in order of first spawn, each the kinds of its agents
                       joined by + in spawn order, e.g. write read+read+run write run
  rounds:              the number of rounds
  test_runs:           test runs by the agents of the window
  test_runs_repeated:  of them, repeated runs
  reads_again:         Read calls on a file read again
  reads_again_paths:   the number of distinct paths of those calls
A spawn whose agent log is missing or holds no timed record is not an agent; stderr counts them.

Exit codes:
  0  measured, whatever the counts
  2  the session log is missing or not readable
  3  the session log holds no agent spawn; stdout is the line agents: 0 alone
  4  jq is not on PATH
  64  usage: no session log, two of them, an unknown option, or an ISO time that does not parse
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }

# ISO time to epoch seconds. fromdateiso8601 takes only whole seconds in UTC, so the fraction and
# the zone offset are applied by hand.
JQ_DEFS='
def ep:
  capture("^(?<d>[0-9]{4}-[0-9]{2}-[0-9]{2})[T ](?<hm>[0-9]{2}:[0-9]{2})(:(?<s>[0-9]{2})([.,](?<f>[0-9]+))?)?(?<z>Z|z|[+-][0-9]{2}:?[0-9]{2})$")
  | ((.d + "T" + .hm + ":" + (.s // "00") + "Z") | fromdateiso8601)
    + (if .f then ("0." + .f | tonumber) else 0 end)
    - (if .z == "Z" or .z == "z" then 0
       else (.z | gsub(":"; "")) as $z
         | ($z[0:1] | if . == "-" then -1 else 1 end) * (($z[1:3] | tonumber) * 3600 + ($z[3:5] | tonumber) * 60)
       end);
def tsof: try (.timestamp | ep) catch null;
def tooluses: select(type == "object" and .type == "assistant")
  | .message.content | if type == "array" then .[] else empty end
  | select(type == "object" and .type == "tool_use");
def cmdname: .[0] | sub(".*/"; "");
# The options of a sh or bash command: .arg its first word that is no option and no argument of an
# option (of -o, +o, -O, +O, --rcfile, --init-file, or a cluster ending in o or O such as -eo); .n
# when an -n option, alone or in a cluster, or noexec as the argument of a -o option makes the call
# a syntax check; .c when a -c option makes .arg a command string. .skip holds the option whose
# argument comes next.
def shopts:
  reduce .[1:][] as $w ({skip: null, arg: null, n: false, c: false};
    if .arg != null then .
    elif .skip != null then
      .n = (.n or ((.skip | test("^-[A-Za-z]*o$")) and $w == "noexec")) | .skip = null
    elif ($w | test("^[-+]")) then
      .n = (.n or ($w | test("^-[A-Za-z]*n")))
      | .c = (.c or ($w | test("^-[A-Za-z]*c")))
      | .skip = (if ($w | test("^[-+][A-Za-z]*[oO]$") or IN("--rcfile", "--init-file")) then $w else null end)
    else .arg = $w end);
# The script argument of a sh or bash command, null for a syntax check.
def shscript: shopts | if .n then null else .arg end;
# The single quote, which the shell quoting of this text cannot hold.
def sq: [39] | implode;
# Lexer state: .m the mode (n plain, s and d inside single and double quotes, c a comment, h a
# here-document body, a an arithmetic $(( or (( ), .w and .r the value and source text of the
# current word, .cmd the words of the current simple command, .out the finished commands, .st the
# outer contexts of an open $( or ` inside double quotes or mode a, .depth the open ( of this context, .drop
# when the current word belongs to a redirection, .hdw when it is the delimiter of a here-document,
# .hds the delimiters whose bodies come next. In mode a, .am is the mode to return to, .ad the open
# parentheses, .at the text after the opener and .ac whether the last token was a ) that left one
# open: a close that follows it is a )) and ends an arithmetic, any other close ends a $( ( or ( (
# whose text .at is read again as commands, as bash does.
def lxadd($v; $r): .w = ((.w // "") + $v) | .r += $r;
def lxword:
  if .w == null then .
  elif .hdw then
    if .r == "" then .w = null | .drop = false
    else .hds += [{d: .w, t: .hdt}] | .hdw = false | .w = null | .r = "" | .drop = false end
  elif .drop then .w = null | .r = "" | .drop = false
  else .cmd += [{v: .w, r: .r}] | .w = null | .r = "" end;
def lxcmd: lxword | (if (.cmd | length) > 0 then .out += [.cmd] else . end) | .cmd = [];
def lxnl: lxcmd | .hdw = false | if (.hds | length) > 0 then .m = "h" | .line = "" else . end;
def lxopen($k):
  .st += [{k: $k, m, w, r, cmd, depth, drop, hdw, hdt, am, ao, ad, at, ac}]
  | .w = null | .r = "" | .cmd = [] | .depth = 0 | .drop = false | .hdw = false | .m = "n";
def lxclose: lxcmd | .st[-1] as $f | .st |= .[:-1] | . + ($f | del(.k));
def lxredir($t):
  (if .w != null and (.r | test("^[0-9]+$")) then .w = null | .r = "" else lxword end)
  | .w = "" | .r = "" | .drop = true
  | if ($t | startswith("<<")) and $t != "<<<" then .hdw = true | .hdt = ($t == "<<-") else . end;
def lxarith($o): .am = .m | .m = "a" | .ao = $o | .ad = 2 | .at = "" | .ac = false;
def lxastep($t):
  if $t == ")" then
    if .ad > 1 then .ad -= 1 | .ac = (.ad == 1) | .at += $t
    elif .ac then .m = .am | (.ao + .at + ")") as $a | lxadd($a; $a)
    else .m = .am
      | (if .m == "n" then lxcmd else . end)
      | .out += [[{v: ("(" + .at), r: "", sub: true}]]
    end
  elif $t == "$(" then .ac = false | lxopen("p")
  elif $t == "`" then .ac = false | lxopen("b")
  else
    .ac = false | .at += $t
    | if $t == "(" then .ad += 1
      elif $t == "((" or $t == "$((" then .ad += 2
      else . end
  end;
def lxstep($t):
  if .m == "a" then lxastep($t)
  elif .m == "n" then
    if $t == " " or $t == "\t" then lxword
    elif $t == "\n" then lxnl
    elif $t | IN(";", "|", "&", "&&", "||") then lxcmd
    elif $t == "$((" then lxarith($t)
    elif $t == "((" then
      if .w == null and all(.cmd[]; .r | IN("!", "{", "if", "then", "else", "elif", "do", "while", "until", "time", "for"))
      then lxarith($t) else lxcmd | .depth += 2 end
    elif $t == "(" or $t == "$(" then lxcmd | .depth += 1
    elif $t == ")" then
      if .depth > 0 then lxcmd | .depth -= 1
      elif (.st | length) > 0 and .st[-1].k == "p" then lxclose
      else lxcmd end
    elif $t == "`" then
      if .depth == 0 and (.st | length) > 0 and .st[-1].k == "b" then lxclose else lxcmd end
    elif $t == sq then lxadd(""; $t) | .m = "s"
    elif $t == "\"" then lxadd(""; $t) | .m = "d"
    elif $t == "\\\n" then .
    elif $t | startswith("\\") then lxadd($t[1:]; $t)
    elif $t == "#" and .w == null then .m = "c"
    elif $t | IN("<", ">", ">&", "<&", "&>", "&>>", "<<<", "<<", "<<-") then lxredir($t)
    else lxadd($t; $t) end
  elif .m == "s" then
    if $t == sq then lxadd(""; $t) | .m = "n"
    elif $t == "\\" + sq then lxadd("\\"; $t) | .m = "n"
    else lxadd($t; $t) end
  elif .m == "d" then
    if $t == "\"" then lxadd(""; $t) | .m = "n"
    elif $t == "\\\n" then lxadd(""; $t)
    elif $t | IN("\\\"", "\\\\", "\\$", "\\`") then lxadd($t[1:]; $t)
    elif $t == "$((" then lxarith($t)
    elif $t == "$(" then lxopen("p")
    elif $t == "`" then lxopen("b")
    else lxadd($t; $t) end
  elif .m == "c" then
    if $t == "\n" or $t == "\\\n" then .m = "n" | lxnl else . end
  else
    if $t == "\n" or $t == "\\\n" then
      (if $t == "\\\n" then .line += "\\" else . end)
      | if (if .hds[0].t then .line | sub("^\t+"; "") else .line end) == .hds[0].d
        then .hds |= .[1:] | .line = "" | (if (.hds | length) == 0 then .m = "n" else . end)
        else .line = "" end
    else .line += $t end
  end;
# The simple commands of a Bash command, each as its words, read as the shell reads quotes: split
# at ; | & && || ( ) ` and newline outside quotes, a redirection dropped with what is glued to it,
# a here-document body and a comment skipped, leading assignments and reserved words skipped, and
# the command string of sh -c or bash -c read as the commands it holds. An arithmetic $(( )) or
# (( )) holds no command.
# It scans line by line: jq locates each match of a global scan by counting from the start of the
# string, so one scan of a whole command grows with length times tokens. A lone \ that ends a line
# is half of a \ newline pair.
def simplecmds:
  (split("\n") | map([scan("\\\\[\\s\\S]|<<<|<<-?|&&|\\|\\||&>>?|[<>]&|\\$\\(\\(|\\(\\(|\\$\\(|[^\\s\\x27\"\\\\$`;|&()<>#]+|[\\s\\S]")])) as $ls
  | reduce ($ls | to_entries[] | .key as $i | .value
      | if $i == ($ls | length) - 1 then .[]
        elif .[-1] == "\\" then .[:-1][], "\\\n"
        else .[], "\n" end) as $t
    ({m: "n", w: null, r: "", cmd: [], out: [], st: [], depth: 0, drop: false,
      hdw: false, hdt: false, hds: [], line: ""}; lxstep($t))
  | until((.st | length) == 0; lxclose) | lxcmd
  | .out[]
  | if .[0].sub then .[0].v | simplecmds
    else
      map(select(.v != ""))
      | until(length == 0
          or ((.[0].r | test("^[A-Za-z_][A-Za-z0-9_]*=") or IN("!", "{", "if", "then", "else", "elif", "do", "while", "until", "time")) | not);
          .[1:])
      | map(.v)
      | select(length > 0)
      | if (cmdname | IN("sh", "bash")) then
          shopts as $o
          | if $o.c and ($o.n | not) and $o.arg != null then $o.arg | simplecmds else . end
        else . end
    end;
# The test files a Bash command executes, each once as {n: its basename, k: the place of its first
# simple command in the call}; $p holds the TEST_PATTERNS lines.
def testruns($p):
  [[simplecmds] | to_entries[] | .key as $k | .value
   | (if (cmdname | IN("sh", "bash")) then shscript else .[0] end) as $w
   | select($w != null and any($p[]; . as $q | $w | test($q)))
   | {n: ($w | sub(".*/"; "")), k: $k}]
  | group_by(.n) | map(min_by(.k))[];
# The words of a git command from its subcommand on: what follows the options of git and the
# values of -C and -c.
def gitrest:
  reduce .[1:][] as $w ({skip: false, rest: null};
    if .rest != null then .rest += [$w]
    elif .skip then .skip = false
    elif ($w | IN("-C", "-c")) then .skip = true
    elif ($w | startswith("-")) then .
    else .rest = [$w] end)
  | .rest // [];
# The places in a Bash command of its simple commands that match a line of EDIT_COMMANDS and no
# line of NO_EDIT_COMMANDS; $e and $x hold those lines split into words. A one-letter option also
# counts with a suffix (-i.bak) or in a cluster (-pi); a cluster led by I, M or m is no cluster,
# since those take a value in perl (-Ilib, -Mstrict).
def editplaces($e; $x):
  [simplecmds] | to_entries[] | .key as $k | .value as $w
  | select(any($e[]; . as [$c, $a]
        | ($w | cmdname) == $c
          and (if $a == null then true
               elif ($a | startswith("-")) then
                 any($w[1:][]; startswith($a)
                   or (($a | length) == 2 and test("^-(?![IMm])[A-Za-z]*" + $a[1:2])))
               else ($w | gitrest)[0] == $a end))
      and (any($x[]; . as [$c, $s, $t] | ($w | cmdname) == $c and ($w | gitrest)[0:2] == [$s, $t]) | not))
  | $k;
'

# ── Arguments ────────────────────────────────────────────────────────────────────────────
log=""
since=""
until=""
have_log=0
while [ $# -gt 0 ]; do
	case "$1" in
		--help|-h) usage; exit $EX_OK ;;
		--since|--until)
			[ $# -ge 2 ] || { err "$1 needs a value"; usage >&2; exit $EX_USAGE; }
			if [ "$1" = "--since" ]; then since=$2; else until=$2; fi
			shift 2 ;;
		--) shift; break ;;
		-*) err "unexpected argument: $1"; usage >&2; exit $EX_USAGE ;;
		*)
			[ "$have_log" -eq 0 ] || { err "one session log only"; usage >&2; exit $EX_USAGE; }
			log=$1; have_log=1; shift ;;
	esac
done
# After --, every word is a session log, even one that starts with -.
for a in "$@"; do
	[ "$have_log" -eq 0 ] || { err "one session log only"; usage >&2; exit $EX_USAGE; }
	log=$a; have_log=1
done
[ "$have_log" -eq 1 ] || { err "missing <session.jsonl>"; usage >&2; exit $EX_USAGE; }
command -v jq >/dev/null 2>&1 || { err "jq is required and was not found on PATH"; exit $EX_NOJQ; }

# to_epoch <value> — the epoch, or `null` for an empty value; fails on a value that does not parse.
to_epoch() {
	[ -n "$1" ] || { printf 'null'; return 0; }
	jq -n -e --arg v "$1" "$JQ_DEFS"' $v | ep' 2>/dev/null
}
since_ep=$(to_epoch "$since") || { err "--since is not an ISO time with a zone: $since"; exit $EX_USAGE; }
until_ep=$(to_epoch "$until") || { err "--until is not an ISO time with a zone: $until"; exit $EX_USAGE; }

if [ ! -f "$log" ] || [ ! -r "$log" ]; then
	err "the session log is missing or not readable: $log"
	exit $EX_NOLOG
fi

# tagged <file>… — every line of every file, each file opened by a line holding \036 and its path.
# jq -R reads its file operands as one stream, so a file with no final newline would join its last
# line to the next file's first; awk ends every line, and the marker says which file a line is from.
# Every operand starts with / or ./, so awk never reads one as a variable assignment.
tagged() {
	awk 'FNR == 1 { printf "\036%s\n", FILENAME } { print }' "$@"
}

# ── Stage 1: the session log's spawns and edits, and the metas' links ────────────────────
case "$log" in
	/*) ;;
	*) log="./$log" ;;
esac
sub="${log%.jsonl}/subagents"
set -- "$log"
for meta in "$sub"/agent-*.meta.json; do
	[ -f "$meta" ] && set -- "$@" "$meta"
done

# A meta is read whole per file, so a meta written over several lines parses too, and one that
# does not parse is skipped rather than stopping the run.
state=$(tagged "$@" | jq -n -R -c --arg main "$log" --arg eds "$EDIT_COMMANDS" --arg noeds "$NO_EDIT_COMMANDS" "$JQ_DEFS"'
	($eds | split("\n") | map(select(. != "") | split(" "))) as $e
	| ($noeds | split("\n") | map(select(. != "") | split(" "))) as $x
	| reduce inputs as $l ({cur: null, spawns: [], edits: [], meta: {}};
	   if ($l | startswith("\u001e")) then .cur = $l[1:]
	   elif .cur == $main then
	     ($l | fromjson? // null) as $r
	     | ($r | tsof) as $t
	     | if $t == null then .
	       else reduce ($r | tooluses) as $u (.;
	         if ($u.name == "Agent" or $u.name == "Task") then .spawns += [{id: ($u.id | tostring), t: $t}]
	         elif ($u.name | IN("Edit", "Write", "NotebookEdit")) then .edits += [[$t, 0]]
	         elif $u.name == "Bash" then .edits += [$u.input.command // "" | tostring | editplaces($e; $x) | [$t, .]]
	         else . end)
	       end
	   else .cur as $f | .meta[$f] += $l + "\n" end)
	| .link = (reduce (.meta | to_entries[]) as $m ({};
	    ($m.value | fromjson? // null) as $j
	    | if ($j | type) == "object" and ($j.toolUseId | type) == "string"
	         and ($m.key | test("/agent-[A-Za-z0-9_-]+\\.meta\\.json$"))
	      then .[$j.toolUseId] = ($m.key | sub("\\.meta\\.json$"; ".jsonl"))
	      else . end))
	| .files = ([.spawns[].id as $i | .link[$i] // empty] | unique)
	| del(.meta, .cur)
') || { err "the session log could not be read"; exit $EX_NOLOG; }

if [ "$(printf '%s' "$state" | jq '.spawns | length')" -eq 0 ]; then
	printf 'agents: 0\n'
	exit $EX_NOSPAWN
fi

# ── Stage 2: each linked agent log, reduced to what the counts need ──────────────────────
files=$(printf '%s' "$state" | jq -r '.files[]')
set --
while IFS= read -r f; do
	[ -n "$f" ] && [ -f "$f" ] && [ -r "$f" ] && set -- "$@" "$f"
done <<EOF
$files
EOF

# An edit is [time, place]: the place of its simple command in its Bash call, 0 for an edit tool.
# `edits` holds the edit tools' calls, `shedits` the Bash calls', `spawned` the Agent tool_use ids.
agent_facts() {
	[ $# -gt 0 ] || return 0
	tagged "$@" | jq -n -R -c --arg pats "$TEST_PATTERNS" --arg eds "$EDIT_COMMANDS" --arg noeds "$NO_EDIT_COMMANDS" "$JQ_DEFS"'
		($pats | split("\n") | map(select(. != ""))) as $p
		| ($eds | split("\n") | map(select(. != "") | split(" "))) as $e
		| ($noeds | split("\n") | map(select(. != "") | split(" "))) as $x
		| reduce inputs as $l ({cur: null, a: {}};
		    if ($l | startswith("\u001e")) then .cur = $l[1:] else
		    .cur as $f
		    | ($l | fromjson? // null) as $r
		    | ($r | tsof) as $t
		    | if $t == null then .
		      else .a[$f].last = ([.a[$f].last // $t, $t] | max)
		        | reduce ($r | tooluses) as $u (.;
		            if ($u.name | IN("Edit", "Write", "NotebookEdit")) then
		              .a[$f].write = true | .a[$f].edits += [[$t, 0]]
		            elif ($u.name == "Agent" or $u.name == "Task") then
		              .a[$f].spawned += [$u.id | tostring]
		            elif ($u.name | IN("Read", "Grep", "Glob")) then
		              .a[$f].read = true
		              | if $u.name == "Read" then
		                  .a[$f].reads += [{t: $t, p: ($u.input.file_path // "" | tostring)}]
		                else . end
		            elif $u.name == "Bash" then
		              ($u.input.command // "" | tostring) as $c
		              | .a[$f].tests += [$c | testruns($p) | . + {t: $t}]
		              | .a[$f].shedits += [$c | editplaces($e; $x) | [$t, .]]
		            else . end)
		      end
		    end)
		| .a | to_entries[] | {f: .key} + .value
	'
}

facts=$(agent_facts "$@")

# ── Stage 2b: the logs of the nested agents, whose edit tools' calls Stage 3 counts ──────
nested=$({ printf '%s\n' "$state"; printf '%s\n' "$facts"; } | jq -n -r '
	input as $s
	| [inputs | .spawned // [] | .[] | $s.link[.] // empty] | unique - $s.files | .[]
')
set --
while IFS= read -r f; do
	[ -n "$f" ] && [ -f "$f" ] && [ -r "$f" ] && set -- "$@" "$f"
done <<EOF
$nested
EOF
nested_facts=$(agent_facts "$@")

# ── Stage 3: the window, the groups, the sweep, the repeats ──────────────────────────────
{ printf '%s\n' "$state"; printf '%s\n' "$facts"; printf '%s\n' "$nested_facts"; } | jq -n -r \
	--argjson since "$since_ep" --argjson until "$until_ep" '
	input as $s
	| (reduce inputs as $a ({}; .[$a.f] = $a)) as $by
	| ([$s.spawns[] | select(($since == null or .t >= $since) and ($until == null or .t < $until))]) as $win
	| ([$win[] | . as $x | ($by[$s.link[$x.id] // ""] // null) as $g | select($g != null)
	    | {id: .id, s: .t, e: ([$g.last, .t] | max),
	       kind: (if $g.write then "write" elif ($g.read | not) then "run" else "read" end),
	       tests: ($g.tests // []), reads: ($g.reads // [])}] | sort_by(.s)) as $ag
	| (($win | length) - ($ag | length)) as $unlogged
	| ([$s.edits[], ($by[] | (.edits // [])[], (if (.f | IN($s.files[])) then (.shedits // [])[] else empty end))]
	   | sort) as $edits
	| (reduce $ag[] as $a ([];
	    if length == 0 or $a.s >= .[-1].end then . + [{end: $a.e, kinds: [$a.kind]}]
	    else .[-1].end = ([.[-1].end, $a.e] | max) | .[-1].kinds += [$a.kind] end)) as $groups
	| ([range(1; $groups | length) as $i
	    | select(($groups[$i].kinds | any(. == "read" or . == "run")) and ($groups[$i - 1].kinds | index("write")))]
	   | length) as $rounds
	| (reduce ([$ag[] | [.s, 1], [.e, -1]] | sort_by(.[0], .[1]))[] as $ev ({n: 0, prev: null, busy: 0, alone: 0};
	    (if .prev == null then 0 else $ev[0] - .prev end) as $dt
	    | (if .n >= 1 then .busy += $dt else . end)
	    | (if .n == 1 then .alone += $dt else . end)
	    | .n += $ev[1] | .prev = $ev[0])) as $sweep
	| ([$ag[] | .tests[]] | sort_by(.t, .k)) as $runs
	| (reduce $runs[] as $r ({last: {}, rep: 0};
	    .last[$r.n] as $p
	    | (if $p != null and ([$edits[] | select(. > $p and . < [$r.t, $r.k])] | length) == 0 then .rep += 1 else . end)
	    | .last[$r.n] = [$r.t, $r.k])) as $rep
	| ([$ag[] | .id as $i | .reads[] | . + {a: $i}] | sort_by(.t)) as $reads
	| (reduce $reads[] as $r ({seen: {}, calls: 0, paths: {}};
	    (if (.seen[$r.p] // []) | any(.a != $r.a and .t < $r.t) then .calls += 1 | .paths[$r.p] = true else . end)
	    | .seen[$r.p] += [{a: $r.a, t: $r.t}])) as $again
	| ($ag | map(.e - .s) | add // 0) as $agentsec
	| (if $unlogged > 0 then ("\($unlogged) spawn(s) in the window have no agent log with a timed record and are not counted\n" | stderr) else . end)
	| "agents: \($ag | length)",
	  "agents_write: \([$ag[] | select(.kind == "write")] | length)",
	  "agents_read: \([$ag[] | select(.kind == "read")] | length)",
	  "agents_run: \([$ag[] | select(.kind == "run")] | length)",
	  "agent_seconds: \($agentsec | round)",
	  "busy_seconds: \($sweep.busy | round)",
	  "alone_seconds: \($sweep.alone | round)",
	  "alone_share: \(if $agentsec > 0 then ($sweep.alone / $agentsec * 100 | round) else 0 end)",
	  "groups: \([$groups[] | .kinds | join("+")] | join(" "))",
	  "rounds: \($rounds)",
	  "test_runs: \($runs | length)",
	  "test_runs_repeated: \($rep.rep)",
	  "reads_again: \($again.calls)",
	  "reads_again_paths: \($again.paths | length)"
'
