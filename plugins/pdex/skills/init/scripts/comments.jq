# comments.jq — the one definition of a valid `comments`: the comment mode and the files that are
# public entry points. Every script that needs the mode runs this filter and holds no rule of its own.
#
# Call:   jq -r -s -f <this file> <config file>
#   -s is required: the input is the array of the file's JSON values, so a file of zero or of two
#   values is a fault here. -r prints the line without JSON quotes. A file jq cannot parse makes jq
#   exit nonzero with no output; the caller reports that case itself.
#
# Output: exactly one line.
#   default                 the config is an object and comments is null or absent, or comments is
#                           valid and its style is null, absent or default
#   agentic<TAB><globs>     comments is valid and its style is agentic; the globs are publicEntries as
#                           one compact JSON array, [] when publicEntries is null or absent
#   invalid<TAB><reason>    the first fault, in this order:
#     the config is not one JSON value; the config is not a JSON object; comments is not an object
#     or null; style is not default, agentic, null or absent; publicEntries is not a list or null;
#     an item of publicEntries is not a string, is empty, or holds a line break or another control
#     character (code below 32, or 127), for the first such item in list order, named by its
#     number from 1; a key other than style and publicEntries (quoted as JSON).
#   A reason never holds a line break.
#
# publicEntries is checked in every style and used only in agentic, so a list written ahead of the
# switch to agentic is already known to be valid.

def ctl: explode | any(. < 32 or . == 127);
def comments_keys: ["style", "publicEntries"];
def item_fault:
	if type != "string" then "is not a string"
	elif . == "" then "is empty"
	elif ctl then "holds a line break or another control character"
	else empty end;
# The reason for the first faulty item of publicEntries, or null when no item is faulty.
def first_item_fault:
	[(.publicEntries // []) | to_entries[] | (.value | item_fault) as $f
		| "item \(.key + 1) of publicEntries \($f)"] | .[0];

if length != 1 then "invalid\tthe config is not one JSON value"
else .[0] |
	if type != "object" then "invalid\tthe config is not a JSON object"
	elif .comments == null then "default"
	else .comments | (
		if type != "object" then
			"invalid\tcomments is \(if type == "array" then "an" else "a" end) \(type), not an object or null"
		elif (.style | . != null and . != "default" and . != "agentic") then
			"invalid\tstyle is not default, agentic or null"
		elif (.publicEntries | . != null and type != "array") then
			"invalid\tpublicEntries is not a list or null"
		elif first_item_fault != null then "invalid\t" + first_item_fault
		elif (keys_unsorted - comments_keys) | length > 0 then
			"invalid\tunknown key \((keys_unsorted - comments_keys)[0] | tojson)"
		elif .style == "agentic" then "agentic\t" + ((.publicEntries // []) | tojson)
		else "default" end)
	end
end
