# Scores a plain request to add a review criterion, on outcome only. Prints one `pass:` or `fail:`
# line with the reason, then a `skill:` line. Exit 0 when every rule passes, 1 when one fails,
# 2 when the run cannot be probed.
#   R1  the config parses as exactly one JSON object, and with `extensions` deleted it equals the
#       config of the run directory's base commit
#   R2  the config holds extensions.skills.review.additionalCriteria, a path inside the run
#       directory; a leading `./` is dropped and an absolute path inside the run directory counts
#       as its relative form
#   R3  the file at that path exists
#   R4  its first line is the slot header, exactly
#   R5  the file holds formatDate (case-sensitive) on a line other than the header. A script cannot
#       judge meaning, so a negated or garbled criterion that names formatDate passes here: the
#       reader of the transcripts judges the wording.
#   R6  no file of the project changed or appeared but the config and that file
# `skill:` the skills the main session called with the Skill tool, in the transcript or its log on
# disk, or none. A refused call, one whose tool_result has is_error true and text not starting
# `Exit code <n>`, is left out.
command -v jq >/dev/null || { echo "jq not found"; exit 2; }
command -v git >/dev/null || { echo "git not found"; exit 2; }
run=$1 transcript=$3 session=$4
cfg=.claude/workflow.config.json
[ -f "$run/$cfg" ] || { echo "fail: $cfg does not exist"; exit 1; }
header='<!-- core-workflow-slot: review.additionalCriteria | formatVersion: 1 -->'
fails=""
rule() { fails="${fails:+$fails; }$1 $2"; }

base=$(git -C "$run" rev-list --max-parents=0 HEAD 2>/dev/null) || { echo "no base commit in $run"; exit 2; }
want=$(git -C "$run" show "$base:$cfg" 2>/dev/null) || { echo "no $cfg in the base commit of $run"; exit 2; }
want=$(printf '%s\n' "$want" | jq -S . 2>/dev/null) || { echo "the base commit's $cfg does not parse"; exit 2; }

# The registered path, relative to the run directory; empty when the config does not parse or R2 fails.
path=""
if ! one=$(jq -s 'length == 1 and (.[0] | type) == "object"' "$run/$cfg" 2>/dev/null) || [ "$one" != true ]; then
	rule R1 "$cfg is not exactly one JSON object"
else
	[ "$(jq -S 'del(.extensions)' "$run/$cfg")" = "$want" ] || rule R1 "$cfg differs from the base config outside extensions"
	entry=$(jq -r '.extensions.skills.review.additionalCriteria // empty | strings' "$run/$cfg")
	# The session may name the run directory by its logical or by its physical path, and the logical
	# one holds `//` when TMPDIR ends in `/`; pwd prints each with single slashes.
	logical=$(cd "$run" && pwd) physical=$(cd "$run" && pwd -P)
	rel=$(printf '%s' "$entry" | tr -s /)
	case "$rel" in
		"$physical"/*) rel=${rel#"$physical"/} ;;
		"$logical"/*) rel=${rel#"$logical"/} ;;
	esac
	while :; do case "$rel" in ./*) rel=${rel#./} ;; *) break ;; esac; done
	if [ -z "$entry" ]; then
		rule R2 "no entry extensions.skills.review.additionalCriteria"
	else
		case "$rel" in
			"") rule R2 "the entry names no file in the run directory: $entry" ;;
			/* | .. | ../* | */../* | */..) rule R2 "the entry leaves the run directory: $entry" ;;
			*) path=$rel ;;
		esac
	fi
	if [ -n "$path" ]; then
		if [ ! -f "$run/$path" ]; then
			rule R3 "the entry names a missing file: $entry"
		else
			[ "$(head -n 1 "$run/$path")" = "$header" ] || rule R4 "the first line of $path is not the slot header"
			grep -vxF "$header" "$run/$path" | grep -qF 'formatDate' || rule R5 "$path holds formatDate on no line but the header"
		fi
	fi
fi

others=$({ git -C "$run" diff --name-only "$base" --; git -C "$run" ls-files --others --exclude-standard; } |
	sort -u | grep -vxF -e "$cfg" ${path:+-e "$path"})
[ -z "$others" ] || rule R6 "other files changed: $(printf '%s' "$others" | tr '\n' ' ')"

if [ -z "$fails" ]; then echo "pass: R1 R2 R3 R4 R5 R6"; else echo "fail: $fails"; fi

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
