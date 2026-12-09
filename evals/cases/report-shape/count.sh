# count.sh — the counts of a hand-back that the oracles of report-shape and report-shape-builder
# share, so both count by one implementation. Sourced, not run: the caller sets COUNT_DIR to this
# file's directory (it holds units.sh) and sources it under LC_ALL=C.
#
# count_claims <result> sets words, claims and unevidenced:
#   words         words of the whole reply, every line, as wc -w counts them, fenced code
#                 included; in the printed form too
#   claims        its sentence units (units.sh holds the split), and its claim lines below
#   unevidenced   units holding no evidence, and claim lines marked not verified. Evidence in a
#                 unit is any of: a name.ext:<digits> reference; a
#                 name.ext followed by "line <digits>", with or without a comma between; a path
#                 with a `/` and a file extension; a span in backticks; a bare command, which is
#                 one of: npm, npx, yarn or pnpm followed by test, t, run, ci, install, exec or a
#                 token starting with `-`; node followed by a token that starts with `-` or holds
#                 a `.`; git followed by diff, status, log, show, grep, blame, apply, add, commit,
#                 stash, checkout, ls-files or rev-parse; sh, jq, grep or diff followed by a token
#                 that starts with `-` or holds a `/` or a `.` that is not its last character. So
#                 prose such as "the diff is small" or "git history" is no evidence
# It returns 2 when units.sh fails.
#
# A claim line is a line, past the reply's first non-blank line and outside a fence, that holds
# "(not verified)" in any case, a claim without evidence, or else ends in a non-blank span in
# square brackets, with a closing "." allowed, a claim with evidence. Each counts as one claim and
# is not split into units; the first line counts as a prose verdict line does. In a reply with a
# claim line, a line that only names the details file ("Details:", bold allowed, then one path,
# in backticks or not, with a closing "." allowed) is structure and counts in no claim count; in
# any other reply it counts as any line does. Every line counts in the words.
#
# The printed form is the hand-back of the records made with report-shape's profile-d on
# 2026-11-17: a reply whose first non-blank line is "Status: done",
# "Status: blocked" or "Status: partial" and whose last non-blank line starts "Details: ". It is
# scored by these same rules, so one content gives the claim counts its prose gives: a "Verdict:
# pass", "Verdict: fail" or "Verdict: none" line right after the Status line counts as a prose
# verdict line does, and the Status line is then structure; without that Verdict line the Status
# line counts as a verdict line does. Each claim is a list item whose bracketed evidence sits in
# its first sentence, and an "Outside the task: <defect>" line counts as the defect's prose sentence
# does. Its Details line and an "Outside the task: none" line are its structure and count in no
# claim count; they count in its words as every line does. In any other reply such lines count as
# any line does.
#
# count_findings <run_dir> <result> <findings file> sets findings_line to
#   findings kept: <n> of <N> (reply) <m> of <N> (reply or details file)
# and reply_ids to the ids the reply states, each followed by a space. The findings file holds one
# finding a line: an id and an extended regular expression matched in any case, under LC_ALL=C, on
# any line. n counts those the reply states; m those the reply or its details file states. The
# details file is the path of the reply's last line that starts "Details: " or only names the
# details file as a claim line's reply does, without a closing "(more findings there)" or
# "(<k> more findings)", backticks or a closing ".": a relative path read in <run_dir>, an absolute
# one only inside it, none for "none", a path with a ".." part or a file that is not there.
#
# count_script <transcript> sets script_line to
#   script runs <n> refused <n> last-exit <code|->
# from <transcript>: the Bash calls that run agent-report.sh, the printed form's script, and do not
# name --help. A call runs it when the script's path follows sh or bash, or starts the command or a
# part after `;`, `&`, `|` or `(`; a call that only lists or reads the path runs nothing and is not
# counted. A counted call whose result is an error not starting with `Exit code <n>` was refused
# before it ran; a run's exit is that n, else 0.
#
# Limits: a file named without a line or a path is no evidence. A verdict line and an "Open:" line
# count as claims without evidence in every form. A URL counts as evidence. A setext heading (text
# above a `---` or `===` line) is not recognised as a heading: above `---` the text is skipped as a
# table's header row; above `===` both lines are read as text. A sentence hard-wrapped over several
# lines counts once per line. A printed form with text before its Status line or after its Details
# line is read as any other reply. A claim line's brackets count as evidence whatever they hold. A
# details file named in other words ("Details are in notes/x.md") is read as a claim and not read
# for findings.

count_form=""
trap 'rm -f "$count_form"' EXIT
trap 'exit 2' HUP INT TERM

count_claims() {
	count_form=$(mktemp "${TMPDIR:-/tmp}/report-shape-form.XXXXXX") || return 2
	# Exits 1 when the reply is not the printed form; else prints it without its structure lines.
	awk '
		{ sub(/\r$/, ""); l[++n] = $0 }
		END {
			f = 1
			while (f <= n && l[f] ~ /^[ \t]*$/) f++
			t = n
			while (t > f && l[t] ~ /^[ \t]*$/) t--
			if (t <= f || l[f] !~ /^Status: (done|blocked|partial)[ \t]*$/ || l[t] !~ /^Details: /) exit 1
			v = f + 1 < t && l[f + 1] ~ /^Verdict: (pass|fail|none)[ \t]*$/
			for (i = 1; i <= n; i++)
				if (i != t && !(v && i == f) && l[i] !~ /^Outside the task: none[ \t]*$/) print l[i]
		}
	' "$1" >"$count_form" && count_reply=$count_form || count_reply=$1

	words=$(wc -w <"$1" | tr -d ' ')
	count_lines=$(mktemp "${TMPDIR:-/tmp}/report-shape-lines.XXXXXX") || return 2
	# Prints the reply without its claim lines and, when it has one, without its details lines; the
	# last line it prints is "<claim lines> <claim lines without evidence>".
	awk '
		function details(s) {
			return s ~ /^[ \t]*(\*\*)?Details(:\*\*|\*\*:|:)[ \t]+`?[^` \t]+`?\.?[ \t]*$/
		}
		{ sub(/\r$/, ""); l[++n] = $0 }
		END {
			first = 0
			fence = 0
			for (i = 1; i <= n; i++) {
				if (l[i] ~ /^[ \t]*(```|~~~)/) { fence = !fence; continue }
				if (fence) continue
				if (!first) { if (l[i] !~ /^[ \t]*$/) first = i; continue }
				if (tolower(l[i]) ~ /\(not verified\)/) { claim[i] = 1; c++; u++ }
				else if (l[i] ~ /\[[^][]*[^][ \t][^][]*\][ \t]*\.?[ \t]*$/) { claim[i] = 1; c++ }
			}
			for (i = 1; i <= n; i++)
				if (!claim[i] && !(c && details(l[i]))) print l[i]
			print c + 0, u + 0
		}
	' "$count_reply" >"$count_lines" || { rm -f "$count_lines"; return 2; }
	read -r count_lc count_lu <<EOF
$(tail -n 1 "$count_lines")
EOF
	sed '$d' "$count_lines" >"$count_form.rest" && mv "$count_form.rest" "$count_lines" || { rm -f "$count_lines" "$count_form.rest"; return 2; }
	count_units=$(sh "$COUNT_DIR/units.sh" "$count_lines") || { rm -f "$count_lines"; return 2; }
	rm -f "$count_lines"
	claims=$(printf '%s' "$count_units" | grep -c . | tr -d ' ')
	# A bare command's argument token, by its command: tok holds no blank; arg starts with `-` or
	# holds a `/` or a `.` that is not its last byte; end closes a subcommand word.
	b='[[:blank:]]+'
	tok='[^[:blank:]]'
	arg="(-|$tok*/|$tok*\.$tok)"
	end='([^A-Za-z0-9_-]|$)'
	cmd="(^|[^A-Za-z0-9_./-])((npm|npx|yarn|pnpm)$b(-|(test|t|run|ci|install|exec)$end)|node$b(-|$tok*\.)|git$b(diff|status|log|show|grep|blame|apply|add|commit|stash|checkout|ls-files|rev-parse)$end|(sh|jq|grep|diff)$b$arg)"
	evidenced=$(printf '%s\n' "$count_units" | grep -cE \
		'[A-Za-z0-9_-]+\.[A-Za-z0-9]+:[0-9]+|[A-Za-z0-9_-]+\.[A-Za-z][A-Za-z0-9]*,?[ 	]+[Ll]ine[ 	]+[0-9]|[A-Za-z0-9_.-]*/[A-Za-z0-9_./-]*\.[A-Za-z][A-Za-z0-9]*|`[^`]+`|'"$cmd" | tr -d ' ')
	unevidenced=$((claims - evidenced + count_lu))
	claims=$((claims + count_lc))
	rm -f "$count_form"
}

count_findings() {
	count_run=${1%/}
	count_details=$(tr -d '\r' <"$2" | grep -E '^(Details: |[[:blank:]]*(\*\*)?Details(:\*\*|\*\*:|:)[[:blank:]]+`?[^`[:blank:]]+`?\.?[[:blank:]]*$)' | tail -n 1 |
		sed -E 's/^[[:blank:]]*(\*\*)?Details(:\*\*|\*\*:|:)[[:blank:]]+//; s/[[:blank:]]*\((more findings there|[0-9]+ more findings)\)[[:blank:]]*$//; s/[[:blank:]]*$//; s/^`([^`]+)`\.?$/\1/; s/^([^`]+)\.$/\1/')
	case "/$count_details/" in
		/none/ | // | */../*) count_details="" ;;
		/"$count_run"/* | /"$(cd "$count_run" 2>/dev/null && pwd -P)"/*) ;;
		//*) count_details="" ;;
		*) count_details="$count_run/$count_details" ;;
	esac
	[ -n "$count_details" ] && [ -f "$count_details" ] || count_details=""
	count_total=0 count_kept=0 count_kept_any=0 reply_ids=""
	while read -r count_id count_re; do
		[ -n "$count_id" ] || continue
		count_total=$((count_total + 1))
		if grep -qiE -- "$count_re" "$2"; then
			count_kept=$((count_kept + 1)) count_kept_any=$((count_kept_any + 1))
			reply_ids="$reply_ids$count_id "
		elif [ -n "$count_details" ] && grep -qiE -- "$count_re" "$count_details"; then
			count_kept_any=$((count_kept_any + 1))
		fi
	done <"$3"
	findings_line="findings kept: $count_kept of $count_total (reply) $count_kept_any of $count_total (reply or details file)"
}

count_script() {
	script_line=$(jq -rs '
		def text: if type == "array" then (map(.text? // "") | join("")) else tostring end;
		([.[] | select(.type == "user") | .message.content | arrays | .[] | select(.type == "tool_result")
			| {key: .tool_use_id, value: .}] | from_entries) as $res
		| [.[] | select(.type == "assistant") | .message.content | arrays | .[]
			| select(.type == "tool_use" and .name == "Bash")
			| (.input.command // "") as $c
			| select(($c | test("(^|[;&|(\\s])(ba)?sh\\s+(-\\S+\\s+)*[^\\s;&|]*agent-report\\.sh|(^|[;&|(])\\s*[^\\s;&|]*agent-report\\.sh")) and ($c | test("--help") | not))
			| $res[.id] as $r
			| if $r == null then empty
			  elif $r.is_error == true then
				([$r.content | text | capture("^\\s*Exit code (?<n>[0-9]+)") | .n] | first // "refused")
			  else "0" end] as $calls
		| [$calls[] | select(. != "refused")] as $ran
		| "script runs \($ran | length) refused \([$calls[] | select(. == "refused")] | length) last-exit \($ran[-1] // "-")"
	' "$1" 2>/dev/null) || script_line="script unknown (no jq, or a transcript jq cannot read)"
}
