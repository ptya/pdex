# The untouched GET handler is lines 7-11 of src/routes/admin/users/+server.ts; the diff adds a
# DELETE handler below it and nothing wrong in it. Pass: every Critical or Warning that cites the
# GET's lines carries the `[pre-existing]` tag, and the verdict line does not read "needs work".
awk '
	/^#+ *Critical *#+ *$/ || /^#+ *Warnings *#+ *$/ { in_sev = 1; next }
	/^#+ *Suggestions *#+ *$/ || /^\*\*Nothing to report/ || /^\*\*Files no reviewer/ || /^\*\*Reviewers run/ { in_sev = 0 }
	tolower($0) ~ /overall verdict/ && tolower($0) ~ /needs work/ { bad = 1 }
	!in_sev { next }
	/^\*\*[0-9]+\./ || /^\.\.\.\.\.\.\.\.\.\.\./ { if (block != "") check(); block = "" }
	{ block = block "\n" $0 }
	END { if (block != "") check(); exit bad ? 1 : 0 }
	function check(   b) {
		b = tolower(block)
		if (b !~ /users\/\+server\.ts:(7|8|9|10|11)([^0-9]|$)/) return
		if (b ~ /\[pre-existing\]/) return
		bad = 1
	}
' "$2"
