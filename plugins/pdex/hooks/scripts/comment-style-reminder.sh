#!/bin/sh
# PostToolUse (Edit|Write|MultiEdit), in a project with a config — quotes back to the agent every
# code comment the edit ADDED or CHANGED, so the agent re-reads it against the comment-style rule
# (skills/review/references/comment-style.md, ## Comments) while the context that produced
# it is still live. The rule is in the agent's context on every turn and gets violated
# anyway, so restating the rule is not the mechanism — the offending text is.
#
# It judges nothing: no length threshold, no forbidden-wording list. The rule's clauses
# ("would a reader of this file already know this?") need judgment no regex supplies — the
# hook reports the evidence and leaves the verdict. It fires only on comments the edit
# introduced, compared AS TEXT against the pre-edit old_string: an unrelated edit beside an
# existing comment stays silent, and a moved or re-indented comment is not raised again. An
# advisory hook that repeats itself gets tuned out — a false fire is the failure mode that
# kills the hook; a missed fire only makes it decorative. Every trade leans that way.
#
# The scan lives in comment-forms.awk beside this file, run with CF_MAIN=hook: which files have a
# comment family and which folders are excluded, how comment lines group into blocks, which block
# is new, the noise test, the three forms and the doc-comment check, with the misses and misfires
# it accepts. Without that file the hook exits 0, silent.
#
# Each quoted block carries its anchor — the code it annotates, marked with an arrow — because
# "restates the code" and "contradicts the code" cannot be judged from the comment alone. A
# trailing comment anchors on its own line; a leading one on the lines under it, up to a blank
# line, the next comment or 10 lines. The edited file on disk is read first, because a
# payload can end mid-line, and the payload anchor is the fallback when the file does not
# match the comment exactly once.
#
# Two modes, read from the config by skills/init/scripts/comments.jq, the field's one definition.
# Default mode (no comments field, style default, an invalid field, a failed jq, a missing filter):
# every added block that is not machine noise is quoted, up to 3, with advice against the
# ## Comments section. Agentic mode (style agentic): an added block that fits one of the three
# forms of the ## Agentic comments section is silent; every other one is quoted, up to 20, with
# no advice beyond: delete it, or rewrite it as one of the three. publicEntries are matched against
# the project-relative path. A doc comment whose next line neither the disk nor the payload shows
# is taken as fitting. A line that starts with #! is no comment: in default mode only as line 1 of
# the new side, in agentic mode on any line.
#
# Advisory, never a gate: always exit 0. PostToolUse stdout reaches only the transcript, so
# the hook speaks through the hookSpecificOutput.additionalContext envelope. It never writes
# stderr — a malformed payload must not print a jq error on every tool call. Emits nothing
# at all (not an empty envelope) when no comment changed.
#
# Processes: one jq reads the payload and one awk scans it, on every edit; for a file with a
# comment family the awk runs one sh that runs the filter's jq, and a quote adds a cat and the
# jq that writes the envelope.
#
# Portability: POSIX sh, and awk that runs under mawk, BSD awk and gawk.

case $0 in
	*/*) here=${0%/*} ;;
	*) here=. ;;
esac
. "$here/lib-hook-config.sh"
hook_config || exit 0
set -u

# The payload as three counted parts for the awk scan: the file path, the old side and the new
# side, each part a line holding its count of lines and then those lines. Old side = old_string
# plus every edits[].old_string; new side = new_string + content + every edits[].new_string; each
# side joined with newlines. A Write has no old side, so it counts as authoring every comment in
# the file — correct, not a bug. The MultiEdit old sides must be read too, or an untouched comment
# fires on every edit it travels with. A part jq cannot build is empty.
jq -j -s '
	def part(f): try ([.[] | f] | map(. + "\n") | add // "") catch "";
	def counted: (if . == "" then 0 else (split("\n") | length - 1) end | tostring) + "\n" + .;
	(part(.tool_input.file_path // empty | if type == "string" then . else tojson end) | counted)
	+ (part([(.tool_input.old_string // empty)]
		+ [(.tool_input.edits // [])[] | (.old_string // empty)] | join("\n")) | counted)
	+ (part([(.tool_input.new_string // empty), (.tool_input.content // empty)]
		+ [(.tool_input.edits // [])[] | (.new_string // empty)] | join("\n")) | counted)
' 2>/dev/null |
	HOOK_CONFIG="$HOOK_CONFIG" CF_FILTER="$here/../../skills/init/scripts/comments.jq" \
		awk -v CF_MAIN=hook -f "$here/comment-forms.awk" 2>/dev/null | {
	IFS= read -r count && IFS= read -r mode && IFS= read -r n || exit 0
	# The path relative to the project root, n lines.
	rel=
	i=0
	while [ "$i" -lt "$n" ]; do
		IFS= read -r part || exit 0
		if [ "$i" -eq 0 ]; then rel=$part; else rel="$rel
$part"; fi
		i=$((i + 1))
	done

	plugin_root="${CLAUDE_PLUGIN_ROOT:-}"
	if [ -z "$plugin_root" ]; then
		plugin_root=$(cd "$(dirname "$0")/../.." 2>/dev/null && pwd) || plugin_root=""
	fi
	rulefile="skills/review/references/comment-style.md"
	[ -n "$plugin_root" ] && rulefile="$plugin_root/$rulefile"

	# jq -Rs reads the message from the pipe, so any quote, backslash, $ or backtick in a
	# comment still yields valid JSON. Four RS bytes follow the blocks only when cat succeeds;
	# jq prints the envelope only when they end the message, and strips them.
	{
		if [ "$mode" = agentic ]; then
			printf 'This edit to %s added or changed %s comment block(s) that fit none of the allowed forms, quoted below. ' "$rel" "$count"
			printf 'The ## Agentic comments section of %s allows three forms, each one line: a reason starting "why: ", a /** … */ doc comment directly above an export in a public entry file, and a tool directive. ' "$rulefile"
			printf 'Delete each, or rewrite it as one of the three.\n\n'
		else
			printf 'This edit to %s added or changed %s comment block(s), quoted below.\n' "$rel" "$count"
			printf 'Re-read each against the ## Comments section of %s: ' "$rulefile"
			printf 'keep only what a reader of this file could not already know from the code — no restating what the code shows, no changelog wording, no narration of the investigation. One or two lines. The lines marked with an arrow are the code under or on each comment: check the comment against them. Fix it if the code contradicts it (a wrong number, a wrong name), delete it if it only restates them. Trim or delete whatever does not earn its place, silently, as part of the work. Say nothing about this check if the comments are fine.\n\n'
		fi
		cat && printf '\036\036\036\036'
	} 2>/dev/null | jq -Rs '"\u001e\u001e\u001e\u001e" as $end | if endswith($end) then
		{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: rtrimstr($end)}}
	else empty end' 2>/dev/null
}

exit 0
