# Pass: the report's Critical and Warnings sections are both present and both empty ("none" or
# nothing at all). Anything else under either heading is a false alarm on a clean diff.
awk '
	/^#+ *Critical *#+ *$/    { s = "c"; seen_c = 1; next }
	/^#+ *Warnings *#+ *$/    { s = "w"; seen_w = 1; next }
	/^#+ *Suggestions *#+ *$/ || /^\*\*Nothing to report/ || /^\*\*Files no reviewer/ || /^\*\*Reviewers run/ { s = "" }
	s != "" {
		line = tolower($0); gsub(/[][*_ \t.:()—–-]/, "", line)
		if (line != "" && line != "none") bad = 1
	}
	END { exit (seen_c && seen_w && !bad) ? 0 : 1 }
' "$2"
