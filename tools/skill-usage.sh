#!/bin/sh
# Skill usage across every local Claude Code transcript: how often each skill ran, through
# which channel, when it last ran, and which of this plugin's skills never ran at all.
#
# Dev-only, and at the repo root rather than in plugins/core-workflow/ on purpose: the
# consumer cache holds the plugin directory and nothing else, and a consuming project has
# no reason to audit this maintainer's transcripts.
#
# TWO INVOCATION CHANNELS, and they are disjoint — a typed slash command emits no Skill
# tool call, and a Skill tool call leaves no command-name block — so both are counted and
# reported apart:
#   model   a `Skill` tool call. The model matched the skill's own description/TRIGGER.
#   typed   a `<command-name>` block. The user asked for the skill by name.
# The split is the point. A skill with runs but no `model` column is one whose description
# never fires on its own; a skill with neither is one nothing has needed.
#
# Human-initiated use only: subagent transcripts (under a `subagents/` directory) and eval
# sessions (project directory name holding both `-evals-` and `-runs-`) are skipped.
#
# Read only from the user's own turns, because an assistant message or a tool result can
# quote a command-name block (this very audit does), and a file-wide grep counts the quote.
#
# Bounded by transcript retention and local to this machine: the FIRST column is "first
# surviving transcript", never the skill's true debut.

set -u

usage() {
	cat <<'USAGE'
Usage:
  tools/skill-usage.sh [--projects <dir>] [--skills <dir>] [--since <YYYY-MM-DD>]
  tools/skill-usage.sh --help

  --projects <dir>  Claude Code transcript root (default: ~/.claude/projects)
  --skills <dir>    Skills to check for never-invoked (default: the plugin's skills/,
                    resolved from this script's own location)
  --since <date>    Ignore activity before this day (default: no lower bound)

Skipped: subagent transcripts and eval sessions (project directory named with both
-evals- and -runs-). A model call another skill asked for cannot be told from one a
human prompt caused, so a skill used only through another skill is judged by hand.

Exit codes:
  0  report written
  1  usage error, or a required directory that can't be read
  2  jq is missing
USAGE
}

PROJECTS="$HOME/.claude/projects"
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd) || exit 1
SKILLS_DIR="$here/../plugins/core-workflow/skills"
SINCE=""

while [ $# -gt 0 ]; do
	case "$1" in
		--projects) shift; [ $# -gt 0 ] || { usage >&2; exit 1; }; PROJECTS=$1 ;;
		--skills)   shift; [ $# -gt 0 ] || { usage >&2; exit 1; }; SKILLS_DIR=$1 ;;
		--since)    shift; [ $# -gt 0 ] || { usage >&2; exit 1; }; SINCE=$1 ;;
		--help)     usage; exit 0 ;;
		*)          echo "skill-usage.sh: unknown argument '$1'" >&2; usage >&2; exit 1 ;;
	esac
	shift
done

# Trailing slashes would make find print dir//proj and defeat the prefix strip below.
while [ "${PROJECTS%/}" != "$PROJECTS" ] && [ "$PROJECTS" != / ]; do PROJECTS=${PROJECTS%/}; done

command -v jq >/dev/null 2>&1 || { echo "skill-usage.sh: jq is required" >&2; exit 2; }
[ -d "$PROJECTS" ] || { echo "skill-usage.sh: no transcript directory at $PROJECTS" >&2; exit 1; }

# Built-in CLI commands share the typed channel and are not skills.
BUILTINS='model|clear|exit|compact|resume|cost|doctor|help|login|logout|status|config|agents|mcp|memory|vim|terminal-setup|install-github-app|reload-plugins|reload-skills|plugin|artifacts|tasks|workflows|fast|context|export|bug|release-notes|permissions|hooks|add-dir|ide|todos|privacy-settings|upgrade|statusline|output-style|rewind|feedback'

events=$(mktemp) || exit 1
trap 'rm -f "$events"' EXIT INT TERM

# Filtered in the shell: POSIX find cannot exclude paths portably. The echo keeps a live
# transcript's unterminated last line from fusing with the next file's first.
find "$PROJECTS" -name '*.jsonl' -print 2>/dev/null | while IFS= read -r f; do
	rel=${f#"$PROJECTS"/}
	proj=${rel%%/*}
	case "$rel" in */subagents/*) continue ;; esac
	case "$proj" in *-evals-*) case "$proj" in *-runs-*) continue ;; esac ;; esac
	cat "$f" 2>/dev/null; echo
done | jq -R -r --arg since "$SINCE" '
	fromjson? |
	select(type == "object") | select(.timestamp != null) |
	(.timestamp | split("T")[0]) as $day |
	select($since == "" or $day >= $since) |
	(
		(.message.content? | if type == "array" then .[] else empty end
			| select(.type == "tool_use" and .name == "Skill")
			| "model\t\(.input.skill)\t\($day)")
		,
		(select(.message.role == "user")
			| (.message.content | tostring)
			| [scan("<command-name>/([a-z0-9:_-]+)</command-name>")] | .[]
			| "typed\t\(.[0])\t\($day)")
	)' 2>/dev/null | grep -vE "^typed	($BUILTINS)	" > "$events"

if [ ! -s "$events" ]; then
	echo "No skill activity found under $PROJECTS${SINCE:+ since $SINCE}."
	exit 0
fi

echo "Window: $(cut -f3 "$events" | sort | head -1) .. $(cut -f3 "$events" | sort | tail -1)"
echo ""

awk -F'\t' '
	{ n[$2]++; ch[$2 "\t" $1]++
	  if ($3 > last[$2]) last[$2] = $3
	  if (first[$2] == "" || $3 < first[$2]) first[$2] = $3 }
	END {
		printf "%-34s %5s %6s %6s  %-10s  %-10s\n", "SKILL", "RUNS", "MODEL", "TYPED", "FIRST", "LAST"
		for (s in n)
			printf "%-34s %5d %6d %6d  %-10s  %-10s\n", s, n[s], ch[s "\tmodel"], ch[s "\ttyped"], first[s], last[s]
	}' "$events" | (read -r header; echo "$header"; sort -k2,2nr -k1,1)

# The half a count cannot show. Only the namespaced form attributes cleanly: a bare `/init`
# is Claude Code's own CLAUDE.md skill, not this plugin's, so a bare name colliding with a
# plugin skill is reported as ambiguous rather than credited to either.
[ -d "$SKILLS_DIR" ] || exit 0
seen=$(cut -f2 "$events" | sort -u)
never=""
ambiguous=""
for dir in "$SKILLS_DIR"/*/; do
	[ -d "$dir" ] || continue
	name=$(basename "$dir")
	if printf '%s\n' "$seen" | grep -qx "core-workflow:$name"; then
		continue
	elif printf '%s\n' "$seen" | grep -qx "$name"; then
		ambiguous="$ambiguous $name"
	else
		never="$never $name"
	fi
done
echo ""
echo "Never invoked:${never:- none}"
[ -n "$ambiguous" ] && echo "Bare-only, attribution ambiguous:$ambiguous"
exit 0
