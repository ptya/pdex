# tracker.jq — the one definition of a valid `docs.tracker`. Every script that decides whether a
# config's tracker is valid runs this filter and holds no rule of its own.
#
# Call:   jq -r -s -f <this file> <config file>
#   -s is required: the input is the array of the file's JSON values, so a file of zero or of two
#   values is a fault here. -r prints the line without JSON quotes. A file jq cannot parse makes jq
#   exit nonzero with no output; the caller reports that case itself.
#
# Output: exactly one line.
#   none                    the config is an object and docs or docs.tracker is null or absent
#   set<TAB><keyPattern>    a valid tracker; the pattern as written, with no control character
#   invalid<TAB><reason>    the first fault, in this order:
#     the config is not one JSON value; the config is not a JSON object; docs is not an object;
#     the value is not an object or null; keyPattern is missing, not a string, empty, exactly none
#     or exactly invalid (words the lookup's tracker: line reserves); read is missing, not a string
#     or empty; create is neither a string nor null; a key other than keyPattern, read and create
#     (quoted as JSON); a line break or another control character (code below 32, or 127) in
#     keyPattern, read or create, in that order. These control-character faults come last, and
#     each such reason ends with "holds a line break or another control character".
#   A reason never holds a line break.
#
# The pattern is not checked as a regular expression here: a caller that needs that runs
# `grep -E` with the pattern as one argument, never through a shell string.

def ctl: explode | any(. < 32 or . == 127);
def tracker_keys: ["keyPattern", "read", "create"];

if length != 1 then "invalid\tthe config is not one JSON value"
else .[0] |
	if type != "object" then "invalid\tthe config is not a JSON object"
	elif .docs == null then "none"
	elif (.docs | type) != "object" then "invalid\tdocs is not an object"
	elif .docs.tracker == null then "none"
	else .docs.tracker | (
		if type != "object" then
			"invalid\tthe value is \(if type == "array" then "an" else "a" end) \(type), not an object or null"
		elif has("keyPattern") | not then "invalid\tkeyPattern is missing"
		elif (.keyPattern | type) != "string" then "invalid\tkeyPattern is not a string"
		elif .keyPattern == "" then "invalid\tkeyPattern is empty"
		elif .keyPattern == "none" then "invalid\tkeyPattern is none, which reads as no tracker"
		elif .keyPattern == "invalid" then "invalid\tkeyPattern is invalid, which reads as an invalid tracker"
		elif has("read") | not then "invalid\tread is missing"
		elif (.read | type) != "string" then "invalid\tread is not a string"
		elif .read == "" then "invalid\tread is empty"
		elif (.create | type) as $t | ($t != "string" and $t != "null") then
			"invalid\tcreate is neither a string nor null"
		elif (keys_unsorted - tracker_keys) | length > 0 then
			"invalid\tunknown key \((keys_unsorted - tracker_keys)[0] | tojson)"
		elif (.keyPattern | ctl) then "invalid\tkeyPattern holds a line break or another control character"
		elif (.read | ctl) then "invalid\tread holds a line break or another control character"
		elif ((.create // "") | ctl) then "invalid\tcreate holds a line break or another control character"
		else "set\t" + .keyPattern end)
	end
end
