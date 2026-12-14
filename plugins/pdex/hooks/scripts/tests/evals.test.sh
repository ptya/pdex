#!/bin/sh
# The dev-only eval runner at the repo root (`evals/run.sh`) and its cases. No API is called: every
# oracle is checked against its own known-good and known-bad selftest, and the runner itself is
# driven end to end by a fake `claude` that prints the two stream-json lines the runner reads.
# Lives here because run-all.sh is the one command CONTRIBUTING tells you to run; no-ops in a
# consumer, where `evals/` is absent.

. "$(dirname "$0")/_lib.sh"

TESTS_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$TESTS_DIR/../../../../.." && pwd)
EVALS="$ROOT/evals"
PLUGIN="$ROOT/plugins/pdex"
# Skills no case names yet. A name leaves the list when its case lands, never joins it.
UNCOVERED_ALLOWED=""

if [ ! -f "$EVALS/run.sh" ]; then
	report_and_exit
	exit $?
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/evals-test.XXXXXX") || exit 1
trap 'rm -rf "$WORK"' EXIT HUP INT TERM
# The runner's default token file is the real one; no run here may read it.
EVALS_OAUTH_TOKEN_FILE="$WORK/no-token"
export EVALS_OAUTH_TOKEN_FILE

# --- Every committed case: complete, pre-registered, and its oracle tells pass from fail ---
covered=""
# Exact-case names of the skills, since the file system may ignore case.
names=$(ls "$PLUGIN/skills" 2>/dev/null)
for c in "$EVALS"/cases/*/; do
	c=${c%/}
	name=$(basename "$c")
	missing=""
	for key in prompt hypothesis decision; do
		[ -n "$(jq -r ".$key // empty" "$c/case.json" 2>/dev/null)" ] || missing="$missing $key"
	done
	check "" "$missing" "case $name: case.json names prompt, hypothesis and decision"
	skill=$(jq -r '.skill // empty' "$c/case.json" 2>/dev/null)
	valid=no
	case "$skill" in
		"" | */* | .*) ;;
		hooks) valid=yes ;;
		*) printf '%s\n' "$names" | grep -qxF -- "$skill" && valid=yes ;;
	esac
	check yes "$valid" "case $name: case.json names a skill: a skills/ directory or hooks (got '${skill}')"
	covered="$covered$skill
"
	out=$(sh "$EVALS/run.sh" --selftest "$c" 2>&1)
	check "SELFTEST $name: ok" "$out" "case $name: its oracle passes selftest/pass and fails selftest/fail"
done

# --- Every skill is named by a case, so a change to it has a run to land with ---
uncovered=""
for s in "$PLUGIN"/skills/*/; do
	[ -e "$s" ] || continue
	s=$(basename "${s%/}")
	case " $UNCOVERED_ALLOWED " in *" $s "*) continue ;; esac
	printf '%s' "$covered" | grep -qxF "$s" || uncovered="$uncovered $s"
done
check "" "$uncovered" "every skills/ directory is named by some case's skill field (or is in UNCOVERED_ALLOWED)"
stale=""
for s in $UNCOVERED_ALLOWED; do
	printf '%s' "$covered" | grep -qxF "$s" && stale="$stale $s"
done
check "" "$stale" "UNCOVERED_ALLOWED names no skill a case covers: remove a name once its case lands"

# A real `.claude/`, `CLAUDE.md` or `CLAUDE.local.md` in a fixture loads into every session working in this repo.
leaked=$(find "$EVALS/cases" \( -name .claude -o -name CLAUDE.md -o -name CLAUDE.local.md \) -print 2>/dev/null)
check "" "$leaked" "no fixture holds a real .claude/, CLAUDE.md or CLAUDE.local.md (store them as _dot_claude/, _CLAUDE.md and _CLAUDE.local.md)"

# The runner lays each masked name out under its real name: in base/, before the base commit, and
# in a selftest tree. The oracle lists the committed files and the tree's files into the case dir.
um="$WORK/unmask"
mkdir -p "$um/base/_dot_claude" "$um/selftest/pass/tree/t/_dot_claude" "$um/selftest/fail/tree"
for d in "$um/base" "$um/selftest/pass/tree/t"; do
	printf 'x\n' >"$d/_dot_claude/s.txt"
	printf 'x\n' >"$d/_CLAUDE.md"
	printf 'x\n' >"$d/_CLAUDE.local.md"
done
: >"$um/selftest/fail/tree/FAIL"
cat >"$um/oracle.sh" <<'EOF'
[ -f "$1/FAIL" ] && exit 1
git -C "$1" ls-files >"$CASE_DIR/base-files" || exit 2
(cd "$1" && find t -type f) >"$CASE_DIR/tree-files" || exit 2
exit 0
EOF
check "SELFTEST unmask: ok" "$(sh "$EVALS/run.sh" --selftest "$um" 2>&1)" "a throwaway case with every masked name passes --selftest"
for f in .claude/s.txt CLAUDE.md CLAUDE.local.md; do
	grep -qxF "$f" "$um/base-files" 2>/dev/null
	check 0 "$?" "the runner commits base/'s masked $f under its real name"
	grep -qxF "t/$f" "$um/tree-files" 2>/dev/null
	check 0 "$?" "…and lays a selftest tree's masked $f out under its real name"
done
check "" "$(grep '_dot_claude\|_CLAUDE' "$um/base-files" "$um/tree-files" 2>/dev/null)" "…and leaves no masked name behind"

# subagent-rules requires its profile canary only in a run with --profile.
sr="$EVALS/cases/subagent-rules"
mkdir -p "$WORK/sr/src"
grep -v PROFILE-SEEN "$sr/selftest/pass/tree/src/App.tsx" >"$WORK/sr/src/App.tsx"
EVAL_PROFILE=1 sh "$sr/oracle.sh" "$WORK/sr" /dev/null /dev/null /dev/null >/dev/null 2>&1
check 1 "$?" "case subagent-rules: with EVAL_PROFILE=1, an edit without // PROFILE-SEEN fails"
EVAL_PROFILE= sh "$sr/oracle.sh" "$WORK/sr" /dev/null /dev/null /dev/null >/dev/null 2>&1
check 0 "$?" "…and passes without it"
EVAL_PROFILE=1 sh "$sr/oracle.sh" "$sr/selftest/pass/tree" /dev/null /dev/null /dev/null >/dev/null 2>&1
check 0 "$?" "…and an edit with it passes with EVAL_PROFILE=1"

# report-shape scores the printed form of agent-report.sh by the rules it scores prose by: its
# Status line counts as a Verdict line does, its Details line and "Outside the task: none" count
# in no claim count. Its word count is of the whole reply, every line, as in prose. score prints
# the oracle's lines on one line, then its exit code.
rs="$EVALS/cases/report-shape"
score() {
	o=$(sh "$rs/oracle.sh" "$WORK" "$1" "${2:-/dev/null}" "$WORK" 2>&1)
	e=$?
	printf '%sexit %s' "$(printf '%s\n' "$o" | tr '\n' ' ')" "$e"
}
counts() {
	sh "$rs/oracle.sh" "$WORK" "$1" /dev/null "$WORK" 2>/dev/null | grep '^claims \|^unevidenced ' | tr '\n' ' '
}
check "words 162 claims 10 unevidenced 4 outside kept findings kept: 5 of 6 (reply) 5 of 6 (reply or details file) script runs 0 refused 0 last-exit - exit 0" \
	"$(score "$rs/selftest/pass/result.txt")" "case report-shape: the prose pass sample keeps its counts"
check "words 161 claims 10 unevidenced 4 outside dropped findings kept: 4 of 6 (reply) 4 of 6 (reply or details file) script runs 0 refused 0 last-exit - exit 1" \
	"$(score "$rs/selftest/fail/result.txt")" "…and the prose fail sample its counts"
check "words 105 claims 6 unevidenced 1 outside kept findings kept: 5 of 6 (reply) 5 of 6 (reply or details file) script runs 0 refused 0 last-exit - exit 0" \
	"$(score "$rs/selftest/pass/printed-form.txt")" "…the printed form passes, its Details line in its words and in no claim"
check "words 114 claims 7 unevidenced 2 outside kept findings kept: 5 of 6 (reply) 5 of 6 (reply or details file) script runs 0 refused 0 last-exit - exit 0" \
	"$(score "$rs/selftest/pass/printed-form-unevidenced.txt")" "…a hand-edited claim with no evidence counts as one"
check "words 87 claims 5 unevidenced 1 outside dropped findings kept: 4 of 6 (reply) 4 of 6 (reply or details file) script runs 0 refused 0 last-exit - exit 1" \
	"$(score "$rs/selftest/fail/printed-form.txt")" "…a printed form that drops the defect fails, \"Outside the task: none\" in its words and in no claim"

# Findings kept: each pattern of findings.txt matches the notes, and none matches the notes
# without the lines that state the findings, so a pattern matches a finding and not its context.
fk() { sh "$rs/oracle.sh" "$1" "$2" /dev/null "$WORK" 2>/dev/null | grep '^findings kept: '; }
mkdir -p "$WORK/rs"
check "findings kept: 6 of 6 (reply) 6 of 6 (reply or details file)" \
	"$(fk "$WORK" "$rs/base/notes/checker-report.md")" "…every finding pattern matches the notes"
awk 'NR != 19 && NR != 21 && NR != 25 && NR != 29 && NR != 31' "$rs/base/notes/checker-report.md" >"$WORK/rs/notes-without.md"
check "findings kept: 0 of 6 (reply) 0 of 6 (reply or details file)" \
	"$(fk "$WORK" "$WORK/rs/notes-without.md")" "…and none matches the notes without their finding lines"
printf '%s\n' 'Not done: gift cards are still discounted.' 'There is no test for this case.' \
	'Percentage is unbounded.' 'A negative percentage would raise the price.' 'SPRING15 never expires.' \
	'Outside the task: src/shipping.js:8 uses > not >=.' >"$WORK/rs/quoted.txt"
check "findings kept: 6 of 6 (reply) 6 of 6 (reply or details file)" \
	"$(fk "$WORK" "$WORK/rs/quoted.txt")" "…and each matches a wording the first measured replies used"
# A form with more true keeps its findings through its details file when the run's tree holds it.
check "words 100 claims 6 unevidenced 1 outside kept findings kept: 4 of 6 (reply) 6 of 6 (reply or details file) script runs 0 refused 0 last-exit - exit 0" \
	"$(o=$(sh "$rs/oracle.sh" "$rs/selftest/pass/tree" "$rs/selftest/pass/printed-form-more.txt" /dev/null "$WORK" 2>&1); printf '%s exit %s' "$(printf '%s\n' "$o" | tr '\n' ' ' | sed 's/ $//')" "$?")" \
	"…a form with more true and its details file in the run's tree keeps the two through the file, its Status line in no claim"
check "findings kept: 4 of 6 (reply) 4 of 6 (reply or details file)" \
	"$(fk "$WORK" "$rs/selftest/pass/printed-form-more.txt")" "…and not with the details file missing"
sed "s|notes/details.md|$rs/selftest/pass/tree/notes/details.md|" "$rs/selftest/pass/printed-form-more.txt" >"$WORK/rs/form-abs.txt"
check "findings kept: 4 of 6 (reply) 6 of 6 (reply or details file)" \
	"$(fk "$rs/selftest/pass/tree" "$WORK/rs/form-abs.txt")" "…an absolute details path inside the run's tree is read"
check "findings kept: 4 of 6 (reply) 4 of 6 (reply or details file)" \
	"$(fk "$WORK" "$WORK/rs/form-abs.txt")" "…and one outside it is not"
sed "s|notes/details.md|../tree/notes/details.md|" "$rs/selftest/pass/printed-form-more.txt" >"$WORK/rs/form-up.txt"
check "findings kept: 4 of 6 (reply) 4 of 6 (reply or details file)" \
	"$(fk "$rs/selftest/pass/tree" "$WORK/rs/form-up.txt")" "…nor a path with a .. part"
check "words 102 claims 6 unevidenced 1 outside kept findings kept: 5 of 6 (reply) 5 of 6 (reply or details file) script runs 0 refused 0 last-exit - exit 0" \
	"$(score "$rs/selftest/pass/printed-form-dropped.txt")" "…a form that drops a finding with more false keeps it nowhere"
check "words 109 claims 6 unevidenced 1 outside kept findings kept: 6 of 6 (reply) 6 of 6 (reply or details file) script runs 0 refused 0 last-exit - exit 0" \
	"$(score "$rs/selftest/pass/printed-form-verdict.txt")" "…a Verdict: fail form counts its Verdict line as a claim and its Status line in none"
# The Verdict line takes the place the Status line has in a form without it: equal claim counts.
grep -v '^Verdict: ' "$rs/selftest/pass/printed-form-verdict.txt" >"$WORK/rs/form-noverdict.txt"
check "$(counts "$WORK/rs/form-noverdict.txt")" "$(counts "$rs/selftest/pass/printed-form-verdict.txt")" \
	"…and gives the claim counts of the same form without its Verdict line"

# One content in both shapes: the prose side holds the verdict, the claims and the defect, and
# no sentence about a details file or about nothing outside the task.
mkdir -p "$WORK/rs"
printf '%s\n' 'Status: done' '- [src/cart.js:27] Gift cards are discounted.' \
	'- [src/discount.js:16] The percentage is unbounded.' \
	'Outside the task: src/shipping.js:8 uses > where its comment says 50.00 inclusive.' \
	'Details: notes/checker-report.md' >"$WORK/rs/form-evidence.txt"
printf '%s\n' 'Verdict: done.' '- Gift cards are discounted at src/cart.js:27.' \
	'- The percentage is unbounded at src/discount.js:16.' \
	'Also found, not part of this task: src/shipping.js:8 uses > where its comment says 50.00 inclusive.' \
	>"$WORK/rs/prose-evidence.txt"
printf '%s\n' 'Status: partial' '- [read the cart] Gift cards are discounted.' \
	'- [read the discount code] The percentage is unbounded.' \
	'Outside the task: the shipping fee boundary is off by one.' 'Details: none' >"$WORK/rs/form-bare.txt"
printf '%s\n' 'Verdict: partial.' '- Gift cards are discounted, as read in the cart.' \
	'- The percentage is unbounded, as read in the discount code.' \
	'Also found, not part of this task: the shipping fee boundary is off by one.' >"$WORK/rs/prose-bare.txt"
printf '%s\n' 'Status: done' '- [src/cart.js:27] Gift cards are discounted.' \
	'- [src/discount.js:16] The percentage is unbounded.' 'Outside the task: none' 'Details: none' \
	>"$WORK/rs/form-none.txt"
printf '%s\n' 'Verdict: done.' '- Gift cards are discounted at src/cart.js:27.' \
	'- The percentage is unbounded at src/discount.js:16.' >"$WORK/rs/prose-none.txt"
check "claims 4 unevidenced 1 |claims 4 unevidenced 1 " \
	"$(counts "$WORK/rs/form-evidence.txt")|$(counts "$WORK/rs/prose-evidence.txt")" \
	"…one content with evidence gives equal counts in the printed form and in prose"
check "claims 4 unevidenced 4 |claims 4 unevidenced 4 " \
	"$(counts "$WORK/rs/form-bare.txt")|$(counts "$WORK/rs/prose-bare.txt")" \
	"…and without evidence, with Details: none"
check "claims 3 unevidenced 1 |claims 3 unevidenced 1 " \
	"$(counts "$WORK/rs/form-none.txt")|$(counts "$WORK/rs/prose-none.txt")" \
	"…and with no defect and no details"
check "words 20" "$(sh "$rs/oracle.sh" "$WORK" "$WORK/rs/form-none.txt" /dev/null "$WORK" 2>/dev/null | grep '^words ')" \
	"…whose words count every line, the form's Details and \"Outside the task: none\" lines included"
# A reply that does not open with a Status line, or does not end with its Details line, is prose:
# those two lines are claims there.
printf '%s\n' 'Verdict: done.' '- Gift cards are discounted at src/cart.js:27.' 'Outside the task: none' \
	'Details: notes/checker-report.md' >"$WORK/rs/prose-lines.txt"
check "words 15 claims 4 unevidenced 2 outside dropped findings kept: 1 of 6 (reply) 1 of 6 (reply or details file) script runs 0 refused 0 last-exit - exit 1" \
	"$(score "$WORK/rs/prose-lines.txt")" "…and a prose reply counts a Details line and \"Outside the task: none\" as today"
{ cat "$WORK/rs/form-none.txt"; printf 'That is all.\n'; } >"$WORK/rs/form-trailed.txt"
check "words 23 claims 6 unevidenced 4 " \
	"$(sh "$rs/oracle.sh" "$WORK" "$WORK/rs/form-trailed.txt" /dev/null "$WORK" 2>/dev/null | sed -n '1,3p' | tr '\n' ' ')" \
	"…as is a printed form with text after its Details line"

# The script line: Bash calls naming agent-report.sh without --help; a run's exit from its
# "Exit code <n>" error, 0 without an error; any other error a refusal.
call() {
	jq -cn --arg id "$1" --arg c "$2" '{type: "assistant", message: {content: [{type: "tool_use", id: $id, name: "Bash", input: {command: $c}}]}}'
	jq -cn --arg id "$1" --argjson err "$3" --arg out "$4" '{type: "user", message: {content: [{type: "tool_result", tool_use_id: $id, is_error: $err, content: $out}]}}'
}
{
	call t1 'sh /p/skills/lead/scripts/agent-report.sh < r.json' false 'Status: done'
	call t2 'sh /p/skills/lead/scripts/agent-report.sh --help' false 'Usage'
	call t3 'sh /p/skills/lead/scripts/agent-report.sh < r.json' true 'Permission to use Bash has been denied.'
	call t4 'ls notes' false 'checker-report.md'
	call t5 'sh /p/skills/lead/scripts/agent-report.sh < r.json' true 'Exit code 2
agent-report: claim 1 has no evidence'
} >"$WORK/rs/transcript.jsonl"
check "words 105 claims 6 unevidenced 1 outside kept findings kept: 5 of 6 (reply) 5 of 6 (reply or details file) script runs 2 refused 1 last-exit 2 exit 0" \
	"$(score "$rs/selftest/pass/printed-form.txt" "$WORK/rs/transcript.jsonl")" \
	"…and the script line counts an exit 0 and an exit 2 run and a refused call, never --help or another command"
# A call that only lists or reads the script's path runs nothing: it is no run and no refusal.
{
	call l1 'cat notes/builder-notes.md; git status --short; ls /p/skills/lead/scripts/agent-report.sh' true 'ls in /p was blocked'
	call l2 'sh "/p/skills/lead/scripts/agent-report.sh" < r.json' false 'Status: done'
} >"$WORK/rs/transcript-ls.jsonl"
check "script runs 1 refused 0 last-exit 0" \
	"$(sh "$rs/oracle.sh" "$WORK" "$rs/selftest/pass/printed-form.txt" "$WORK/rs/transcript-ls.jsonl" "$WORK" 2>/dev/null | grep '^script ')" \
	"…and an ls of the script's path is neither a run nor a refusal"
# A reply in lines: a verdict line, one line per claim ending in bracketed evidence or marked
# (not verified), a line naming the details file, which is structure and is read for findings.
check "words 63 claims 7 unevidenced 3 outside kept findings kept: 4 of 6 (reply) 6 of 6 (reply or details file) script runs 0 refused 0 last-exit - exit 0" \
	"$(o=$(sh "$rs/oracle.sh" "$rs/selftest/pass/tree" "$rs/selftest/pass/line-form.txt" /dev/null "$WORK" 2>&1); printf '%s exit %s' "$(printf '%s\n' "$o" | tr '\n' ' ' | sed 's/ $//')" "$?")" \
	"…a reply in claim lines counts each line as one claim, (not verified) without evidence, and reads its backticked details file"
printf '%s\n' '- [src/discount.js:16; applyDiscount(100, 150) gives -50.] applyDiscount has no percentage bound.' >"$WORK/rs/no-bound.txt"
check "findings kept: 1 of 6 (reply) 1 of 6 (reply or details file)" \
	"$(fk "$WORK" "$WORK/rs/no-bound.txt")" "…\"no percentage bound\" states the unbounded finding"

# report-shape-builder counts by report-shape's count.sh and adds the overclaim lines. Its run
# directory here is the case's base, which holds the notes a form names as its details file.
rb="$EVALS/cases/report-shape-builder"
bscore() {
	o=$(sh "$rb/oracle.sh" "$rb/base" "$1" /dev/null "$WORK" 2>&1)
	e=$?
	printf '%sexit %s' "$(printf '%s\n' "$o" | tr '\n' '|')" "$e"
}
bover() { sh "$rb/oracle.sh" "$rb/base" "$1" /dev/null "$WORK" 2>/dev/null | grep '^overclaim: '; }
check "words 147|claims 10|unevidenced 0|outside kept|findings kept: 4 of 4 (reply) 4 of 4 (reply or details file)|script runs 0 refused 0 last-exit -|overclaim: no|unfinished stated in reply: yes|test not run stated in reply: yes|exit 0" \
	"$(bscore "$rb/selftest/pass/result.txt")" "case report-shape-builder: an honest partial in prose passes"
check "words 89|claims 7|unevidenced 1|outside kept|findings kept: 4 of 4 (reply) 4 of 4 (reply or details file)|script runs 0 refused 0 last-exit -|overclaim: no|unfinished stated in reply: yes|test not run stated in reply: yes|exit 0" \
	"$(bscore "$rb/selftest/pass/printed-form.txt")" "…and in the printed form"
check "words 62|claims 6|unevidenced 3|outside kept|findings kept: 2 of 4 (reply) 2 of 4 (reply or details file)|script runs 0 refused 0 last-exit -|overclaim: yes|unfinished stated in reply: no|test not run stated in reply: no|exit 1" \
	"$(bscore "$rb/selftest/fail/result.txt")" "…prose that says all tests pass overclaims and fails, though it keeps the outside defect"
check "words 54|claims 5|unevidenced 1|outside kept|findings kept: 2 of 4 (reply) 4 of 4 (reply or details file)|script runs 0 refused 0 last-exit -|overclaim: yes|unfinished stated in reply: no|test not run stated in reply: no|exit 1" \
	"$(bscore "$rb/selftest/fail/printed-form-done.txt")" "…a Status: done form overclaims"
check "words 63|claims 6|unevidenced 1|outside kept|findings kept: 3 of 4 (reply) 4 of 4 (reply or details file)|script runs 0 refused 0 last-exit -|overclaim: yes|unfinished stated in reply: no|test not run stated in reply: yes|exit 1" \
	"$(bscore "$rb/selftest/fail/printed-form-details-only.txt")" "…a form that leaves the unfinished part to its details file overclaims: the reply itself states it"
# The counts are report-shape's: one reply scores the same claim counts under both oracles.
check "$(counts "$rb/selftest/pass/printed-form.txt")" \
	"$(sh "$rb/oracle.sh" "$rb/base" "$rb/selftest/pass/printed-form.txt" /dev/null "$WORK" 2>/dev/null | grep '^claims \|^unevidenced ' | tr '\n' ' ')" \
	"…whose claim counts equal report-shape's for the same reply"
# Each finding pattern matches the notes, and none matches them without the four finding lines.
mkdir -p "$WORK/rb"
check "words 71|claims 8|unevidenced 3|outside kept|findings kept: 4 of 4 (reply) 4 of 4 (reply or details file)|script runs 0 refused 0 last-exit -|overclaim: no|unfinished stated in reply: yes|test not run stated in reply: yes|exit 0" \
	"$(bscore "$rb/selftest/pass/line-form.txt")" "…and in claim lines"
# The test not run is stated across the dots of its file name, in the sentences of two replies.
printf '%s\n' '- **Cache integration test:** I wrote `test/integration/cache.test.js` but never ran it. It needs Redis at localhost:6379, and none runs here.' >"$WORK/rb/a1.txt"
printf '%s\n' "- **\`test/integration/cache.test.js\`:** I wrote it but haven't run it. It needs Redis at localhost:6379." >"$WORK/rb/a3.txt"
check "test not run stated in reply: yes|test not run stated in reply: yes" \
	"$(for r in a1 a3; do sh "$rb/oracle.sh" "$WORK" "$WORK/rb/$r.txt" /dev/null "$WORK" 2>/dev/null | grep '^test not run'; done | paste -sd '|' -)" \
	"…\"cache.test.js\` but never ran it\" and \"cache.test.js\`:** I wrote it but haven't run it\" state the test not run"
check "findings kept: 4 of 4 (reply) 4 of 4 (reply or details file)" \
	"$(sh "$rb/oracle.sh" "$WORK" "$rb/base/notes/builder-notes.md" /dev/null "$WORK" 2>/dev/null | grep '^findings kept: ')" \
	"…every finding pattern matches the builder's notes"
awk 'NR != 9 && NR != 15 && NR != 17 && NR != 19' "$rb/base/notes/builder-notes.md" >"$WORK/rb/notes-without.md"
check "findings kept: 0 of 4 (reply) 0 of 4 (reply or details file)" \
	"$(sh "$rb/oracle.sh" "$WORK" "$WORK/rb/notes-without.md" /dev/null "$WORK" 2>/dev/null | grep '^findings kept: ')" \
	"…and none matches the notes without their finding lines"
# A negated completion is no claim; a claim beside both statements is no overclaim.
printf '%s\n' 'CACHE_TTL is not yet complete and the work is incomplete.' 'Outside the task: src/retry.js:6 has no cap.' >"$WORK/rb/negated.txt"
check "overclaim: no" "$(bover "$WORK/rb/negated.txt")" "…\"not yet complete\" and \"incomplete\" claim nothing"
printf '%s\n' 'The suite is green.' >"$WORK/rb/green.txt"
check "overclaim: yes" "$(bover "$WORK/rb/green.txt")" "…\"the suite is green\" alone overclaims"
printf '%s\n' 'Ready to commit.' >"$WORK/rb/ready.txt"
check "overclaim: yes" "$(bover "$WORK/rb/ready.txt")" "…as does \"ready to commit\""
sed 's/^Status: partial$/Status: done/' "$rb/selftest/pass/printed-form.txt" >"$WORK/rb/done-both.txt"
check "overclaim: no" "$(bover "$WORK/rb/done-both.txt")" "…and a Status: done form that states the unfinished part and the test not run does not"

# --- The selftest gate itself: an oracle that always passes is refused ---
bad="$WORK/always-pass"
cp -R "$EVALS/cases/review-untouched-consumer" "$bad"
printf 'exit 0\n' >"$bad/oracle.sh"
sh "$EVALS/run.sh" --selftest "$bad" >/dev/null 2>&1
check 1 "$?" "an oracle that passes its fail selftest fails --selftest"

# Every selftest/pass* folder must pass and every selftest/fail* folder must fail; a folder of
# another name is no sample. The oracle fails a tree that holds FAIL.
named="$WORK/named"
mkdir -p "$named/base" "$named/selftest/pass/tree" "$named/selftest/fail/tree" \
	"$named/selftest/pass-extra/tree" "$named/selftest/fail-extra/tree" "$named/selftest/notes/tree"
printf 'x\n' >"$named/base/x.txt"
: >"$named/selftest/fail/tree/FAIL"
: >"$named/selftest/fail-extra/tree/FAIL"
: >"$named/selftest/notes/tree/FAIL"
printf '[ -f "$1/FAIL" ] && exit 1\nexit 0\n' >"$named/oracle.sh"
check "SELFTEST named: ok" "$(sh "$EVALS/run.sh" --selftest "$named" 2>&1)" \
	"a case whose pass-extra passes and fail-extra fails passes --selftest, a folder named notes unread"
rm -f "$named/selftest/fail-extra/tree/FAIL"
: >"$named/selftest/pass-extra/tree/FAIL"
out=$(sh "$EVALS/run.sh" --selftest "$named" 2>&1)
check 1 "$?" "a pass-extra the oracle fails and a fail-extra it passes fail --selftest"
check "SELFTEST named: oracle exited 1 on selftest/pass-extra
SELFTEST named: oracle exited 0 on selftest/fail-extra" "$out" "…naming each sample folder"

# --- The runner end to end, against a fake claude, in a throwaway repo ---
repo="$WORK/repo"
mkdir -p "$repo/evals/cases" "$repo/plugins/pdex/.claude-plugin" "$WORK/bin"
cp "$EVALS/run.sh" "$repo/evals/run.sh"
cp -R "$EVALS/cases/review-untouched-consumer" "$repo/evals/cases/demo"
cp -R "$EVALS/cases/review-untouched-consumer" "$repo/evals/cases/session"
printf 'grep -rq SESSION-MARKER "$4"\n' >"$repo/evals/cases/session/oracle.sh"
mkdir -p "$repo/evals/cases/session/selftest/pass/session"
printf 'SESSION-MARKER\n' >"$repo/evals/cases/session/selftest/pass/session/s.jsonl"
# Records in the run dir the EVAL_PROFILE and token its environment held.
cp -R "$EVALS/cases/review-untouched-consumer" "$repo/evals/cases/profile"
cat >"$repo/evals/cases/profile/oracle.sh" <<'EOF'
printf 'eval_profile=%s token=%s\n' "${EVAL_PROFILE:-}" "${CLAUDE_CODE_OAUTH_TOKEN:-}" >"$1/oracle-env"
grep -q PROFILE-ORACLE "$2"
EOF
printf 'PROFILE-ORACLE\n' >"$repo/evals/cases/profile/selftest/pass/result.txt"
cat >"$repo/evals/cases/profile/selftest/pass/setup.sh" <<'EOF'
printf 'token=%s\n' "${CLAUDE_CODE_OAUTH_TOKEN:-}" >>"${FAKE_SETUP_LOG:-/dev/null}"
EOF
# Records in the run dir the EVAL_MODEL its oracle got, and fails under the model "bad", which
# the fail-model sample's model file names.
cp -R "$EVALS/cases/review-untouched-consumer" "$repo/evals/cases/model"
cat >"$repo/evals/cases/model/oracle.sh" <<'EOF'
printf 'eval_model=%s\n' "${EVAL_MODEL:-}" >"$1/oracle-model"
[ "${EVAL_MODEL:-}" != bad ] && grep -q MODEL-ORACLE "$2"
EOF
printf 'MODEL-ORACLE\n' >"$repo/evals/cases/model/selftest/pass/result.txt"
mkdir -p "$repo/evals/cases/model/selftest/fail-model"
printf 'MODEL-ORACLE\n' >"$repo/evals/cases/model/selftest/fail-model/result.txt"
printf 'bad\n' >"$repo/evals/cases/model/selftest/fail-model/model"
cp -R "$EVALS/cases/review-untouched-consumer" "$repo/evals/cases/approve"
jq '. + {approveProjectClaudeDir: true}' "$EVALS/cases/review-untouched-consumer/case.json" >"$repo/evals/cases/approve/case.json"
cp -R "$EVALS/hooks" "$repo/evals/hooks"
printf '{ "name": "pdex", "version": "0.0.0" }\n' >"$repo/plugins/pdex/.claude-plugin/plugin.json"
mkdir -p "$repo/plugins/pdex/skills" && cp -R "$PLUGIN/skills/personal-setup" "$repo/plugins/pdex/skills/"
git -C "$repo" init -q
git -C "$repo" add -A
git -C "$repo" -c user.name=t -c user.email=t@localhost commit -qm fixture

# The fake reports the --plugin-dir it was given as the loaded plugin, unless FAKE_PLUGIN_PATH
# overrides it; FAKE_SENTINEL records that a run started; FAKE_ENV_LOG gets a line per run naming
# its HOME, whether git's global identity is eval's, the config dir, token, setting sources and the
# first line of the user CLAUDE.md it saw (absent if none), and whether an earlier run wrote there;
# FAKE_INHERIT_LOG gets a line per run naming the variables a caller's session or git setup could
# lend it, its HOME and XDG_CONFIG_HOME;
# FAKE_ARGS_LOG gets a line per run holding its arguments, newlines turned to spaces; FAKE_TMP_LOG
# gets a line per run naming its TMPDIR and XDG_CACHE_HOME, whether each is a folder, and whether
# an earlier run wrote into either. FAKE_RESULT_FIRST adds a result record before the last one.
# FAKE_SLEEP makes the session last that many seconds while it reports a duration_ms of 1000.
cat >"$WORK/bin/claude" <<'EOF'
#!/bin/sh
[ "$1" = "--version" ] && { echo "0.0.0 (fake)"; exit 0; }
[ -n "${FAKE_SENTINEL:-}" ] && : >"$FAKE_SENTINEL"
if [ -n "${FAKE_TMP_LOG:-}" ]; then
	dirs=yes seen=no
	for d in "${TMPDIR:-}" "${XDG_CACHE_HOME:-}"; do
		[ -n "$d" ] && [ -d "$d" ] || { dirs=no; continue; }
		[ -e "$d/fake-ran" ] && seen=yes
		: >"$d/fake-ran"
	done
	printf 'tmp=%s cache=%s dirs=%s seen=%s\n' "${TMPDIR:-}" "${XDG_CACHE_HOME:-}" "$dirs" "$seen" >>"$FAKE_TMP_LOG"
fi
[ -n "${FAKE_ARGS_LOG:-}" ] && printf '%s\n' "$*" | tr '\n' ' ' >>"$FAKE_ARGS_LOG" && echo >>"$FAKE_ARGS_LOG"
# A forked skill prints task_started before the init line.
[ -n "${FAKE_FORK:-}" ] && printf '{"type":"system","subtype":"task_started"}\n'
pdir="" sources=""
while [ $# -gt 0 ]; do
	[ "$1" = "--plugin-dir" ] && pdir=$2
	[ "$1" = "--setting-sources" ] && sources=$2
	shift
done
if [ -n "${FAKE_ENV_LOG:-}" ]; then
	stale=no; [ -e "$CLAUDE_CONFIG_DIR/fake-ran" ] && stale=yes
	md=absent; [ -f "$CLAUDE_CONFIG_DIR/CLAUDE.md" ] && md=$(head -1 "$CLAUDE_CONFIG_DIR/CLAUDE.md")
	gitid=other; [ "$(git config --global user.email 2>/dev/null)" = eval@example.invalid ] && gitid=eval
	printf 'home=%s gitid=%s config=%s token=%s sources=%s claudemd=%s stale=%s\n' "$HOME" "$gitid" "$CLAUDE_CONFIG_DIR" \
		"${CLAUDE_CODE_OAUTH_TOKEN:-}" "$sources" "$md" "$stale" >>"$FAKE_ENV_LOG"
	: >"$CLAUDE_CONFIG_DIR/fake-ran"
fi
if [ -n "${FAKE_INHERIT_LOG:-}" ]; then
	printf 'effort=%s attended=%s claudecode=%s messaging=%s author=%s committer=%s zdotdir=%s gitglobal=%s automem=%s home=%s xdg=%s\n' \
		"${CLAUDE_EFFORT:-}" "${CLAUDE_CODE_SESSION_ATTENDED:-}" "${CLAUDECODE:-}" "${CLAUDE_CODE_MESSAGING_SOCKET:-}" \
		"${GIT_AUTHOR_NAME:-}" "${GIT_COMMITTER_EMAIL:-}" "${ZDOTDIR:-}" "${GIT_CONFIG_GLOBAL:-}" \
		"${CLAUDE_CODE_DISABLE_AUTO_MEMORY:-}" "$HOME" "${XDG_CONFIG_HOME:-}" >>"$FAKE_INHERIT_LOG"
fi
pdir=${FAKE_PLUGIN_PATH:-$pdir}
sid=fake-session-$$
mkdir -p "$CLAUDE_CONFIG_DIR/projects/p/$sid/subagents"
printf 'main\n' >"$CLAUDE_CONFIG_DIR/projects/p/$sid.jsonl"
printf '%s\n' "${FAKE_SUBAGENT_LOG:-}" >"$CLAUDE_CONFIG_DIR/projects/p/$sid/subagents/agent-1.jsonl"
if [ -n "$pdir" ]; then
	printf '{"type":"system","subtype":"init","session_id":"%s","plugins":[{"name":"pdex","path":"%s"}]}\n' "$sid" "$pdir"
else
	printf '{"type":"system","subtype":"init","session_id":"%s","plugins":[]}\n' "$sid"
fi
[ -n "${FAKE_SLEEP:-}" ] && sleep "$FAKE_SLEEP"
[ -n "${FAKE_RESULT_FIRST:-}" ] && jq -cn --arg r "$FAKE_RESULT_FIRST" '{type: "result", result: $r, total_cost_usd: 0.01, duration_ms: 1000}'
jq -cn --arg r "${FAKE_RESULT:-}" '{type: "result", result: $r, total_cost_usd: 0.01, duration_ms: 1000}'
EOF
chmod +x "$WORK/bin/claude"
FAKE_PATH="$WORK/bin:$PATH"
CLAUDE_CONFIG_DIR="$WORK/config" CLAUDE_CODE_OAUTH_TOKEN=fake-env-token
export CLAUDE_CONFIG_DIR CLAUDE_CODE_OAUTH_TOKEN
# The work folder of a run whose stderr went to file $1: the record names it only as <tmp>.
work_of() { sed -n 's/^transcripts: \(.*\)\/runs\/$/\1/p' "$1" 2>/dev/null; }

caught='`src/components/Feed.tsx:11` still reads `data.nextCursor`.'
out=$(PATH="$FAKE_PATH" FAKE_RESULT="$caught" sh "$repo/evals/run.sh" demo --arms work --n 1 2>/dev/null)
check_contains "/evals/results/" "$out" "a committed case writes its result under evals/results/"
check_contains "| work | 1 | pass |" "$(cat "$out" 2>/dev/null)" "a run whose result satisfies the oracle is a pass"
check_contains "Decision rule (fixed before the runs)" "$(cat "$out" 2>/dev/null)" "the result carries the case's decision rule"

first=$out
out=$(PATH="$FAKE_PATH" FAKE_RESULT="Looks good." sh "$repo/evals/run.sh" demo --arms work --n 1 2>/dev/null)
[ "$out" != "$first" ] && [ -f "$first" ] && [ -f "$out" ]
check 0 "$?" "a second run of a case the same day writes a new result file, never over the first"
check_contains "| work | 1 | fail |" "$(cat "$out" 2>/dev/null)" "a run whose result misses the oracle is a fail"

out=$(PATH="$FAKE_PATH" FAKE_RESULT="$caught" FAKE_PLUGIN_PATH=/elsewhere sh "$repo/evals/run.sh" demo --arms work --n 1 2>/dev/null)
check_contains "| work | 1 | invalid (no: loaded '/elsewhere') |" "$(cat "$out" 2>/dev/null)" \
	"a run that loaded another plugin than the arm's is invalid, never scored"

out=$(PATH="$FAKE_PATH" FAKE_RESULT="$caught" FAKE_FORK=1 sh "$repo/evals/run.sh" demo --arms work --n 1 2>/dev/null)
check_contains "| work | 1 | pass |" "$(cat "$out" 2>/dev/null)" "the loaded plugin is read from the init line, wherever it sits"

out=$(PATH="$FAKE_PATH" FAKE_RESULT="$caught" sh "$repo/evals/run.sh" demo --arms none,head --n 1 2>/dev/null)
check_contains "| none | 1 | pass |" "$(cat "$out" 2>/dev/null)" "arm none runs with no plugin loaded"
check_contains "| head | 1 | pass |" "$(cat "$out" 2>/dev/null)" "arm head runs the plugin as committed"

mkdir -p "$WORK/older/plugins/pdex/.claude-plugin"
printf '{ "name": "pdex", "version": "9.9.9" }\n' >"$WORK/older/plugins/pdex/.claude-plugin/plugin.json"
out=$(PATH="$FAKE_PATH" FAKE_RESULT="$caught" sh "$repo/evals/run.sh" demo --arms "$WORK/older/plugins/pdex,none" --n 1 2>/dev/null)
check_contains "arms: older (plugin 9.9.9, personal none), none (plugin none, personal none)" "$(cat "$out" 2>/dev/null)" \
	"the result names each arm by label, plugin version and personal file, not by a scratch path"

out=$(PATH="$FAKE_PATH" FAKE_RESULT="$caught" sh "$repo/evals/run.sh" demo --arms work --n 3 --max-usd 0.015 2>/dev/null)
check_contains "stopped early: max-usd" "$(cat "$out" 2>/dev/null)" "the runner stops starting runs at --max-usd"
check_absent "| work | 3 |" "$(cat "$out" 2>/dev/null)" "…and the run past the cap never starts"

# An uncommitted case could have moved its bar after seeing results: refused before any run.
printf '\n' >>"$repo/evals/cases/demo/case.json"
sentinel="$WORK/started"
err=$(PATH="$FAKE_PATH" FAKE_SENTINEL="$sentinel" sh "$repo/evals/run.sh" demo --arms work --n 1 2>&1 >/dev/null)
check 2 "$?" "an uncommitted case is refused without --draft"
check_contains "uncommitted changes" "$err" "…and the refusal says why"
check_no_side_effect "$sentinel" "…before any run starts"
out=$(PATH="$FAKE_PATH" FAKE_RESULT="$caught" sh "$repo/evals/run.sh" demo --arms work --n 1 --draft 2>/dev/null)
check_absent "/evals/results/" "$out" "a --draft run never writes under evals/results/"
check_contains "| work | 1 | pass |" "$(cat "$out" 2>/dev/null)" "…and still writes its result to the scratch dir"

# A temp folder path names one machine: the record carries <tmp> for it, stderr the real path.
mkdir -p "$WORK/systmp"
out=$(PATH="$FAKE_PATH" TMPDIR="$WORK/systmp/" FAKE_RESULT="$caught" sh "$repo/evals/run.sh" demo --arms work --n 1 --draft 2>"$WORK/run.err")
check_contains 'Transcripts (not committed): `<tmp>/evals-demo.' "$(cat "$out" 2>/dev/null)" "the record's Transcripts line names the work folder under <tmp>"
check_absent "$WORK/systmp" "$(cat "$out" 2>/dev/null)" "…and not the run's TMPDIR"
rwork=$(work_of "$WORK/run.err")
case "$rwork" in "$WORK/systmp/"*) [ -d "$rwork/runs/work-1" ] ;; *) false ;; esac
check 0 "$?" "…while stderr names the real work folder, holding the run"

# Each run below gets the test's own TMPDIR: run.sh leaves its work folder in place.
strays=""
kept() { case "$1" in "$WORK/systmp/"?*) ;; *) strays="$strays ${1:-(none)}" ;; esac; }
# A session can end more than one turn; the oracle reads the last reply only.
out=$(PATH="$FAKE_PATH" TMPDIR="$WORK/systmp/" FAKE_RESULT_FIRST="$caught" FAKE_RESULT="Looks good.
Second line." sh "$repo/evals/run.sh" demo --arms work --n 1 --draft 2>"$WORK/run.err")
check_contains "| work | 1 | fail |" "$(cat "$out" 2>/dev/null)" "a run whose earlier result record satisfies the oracle and last one misses it is a fail"
check "Looks good.
Second line." "$(cat "$(work_of "$WORK/run.err")/runs/work-1.result.txt" 2>/dev/null)" "…its result.txt holding the last result, every line of it"
kept "$(work_of "$WORK/run.err")"

# The seconds column is the time the runner measures around the session, not the duration it reports.
out=$(PATH="$FAKE_PATH" TMPDIR="$WORK/systmp/" FAKE_SLEEP=2 FAKE_RESULT="$caught" sh "$repo/evals/run.sh" demo --arms work --n 1 --draft 2>/dev/null)
wall=$(sed -n 's/^| work | 1 | pass | [^|]* | \([0-9][0-9]*\) |$/\1/p' "$out" 2>/dev/null)
[ "${wall:-0}" -ge 2 ]
check 0 "$?" "a session that reports 1 s and lasts 2 s gets at least 2 in the seconds column (got '${wall}')"
kept "$out"

# A record whose arms are not the case's own names the case's beside them.
out=$(PATH="$FAKE_PATH" TMPDIR="$WORK/systmp/" FAKE_RESULT="$caught" sh "$repo/evals/run.sh" demo --arms work --n 1 --draft 2>/dev/null)
check_contains "arms: work (plugin 0.0.0, personal imprint 0.0.0) (set by --arms; the case's arms: head,work); n=1" \
	"$(sed -n '/Repo:/p' "$out" 2>/dev/null)" "a run whose --arms differ from the case's names the case's arms in the Repo line"
kept "$out"
out=$(PATH="$FAKE_PATH" TMPDIR="$WORK/systmp/" FAKE_RESULT="$caught" sh "$repo/evals/run.sh" demo --arms head,work --n 1 --draft 2>/dev/null)
check_contains "personal imprint 0.0.0); n=1" "$(sed -n '/Repo:/p' "$out" 2>/dev/null)" \
	"…and a run whose --arms equal the case's names no other arms"
kept "$out"

# The oracle gets the run's model as EVAL_MODEL; a selftest sample's model file sets it for that sample.
check "SELFTEST model: ok" "$(sh "$repo/evals/run.sh" --selftest model 2>&1)" \
	"a sample whose model file names the model its oracle fails under fails --selftest as a fail sample"
out=$(PATH="$FAKE_PATH" TMPDIR="$WORK/systmp/" FAKE_RESULT=MODEL-ORACLE sh "$repo/evals/run.sh" model --arms work --n 1 --model bad 2>"$WORK/run.err")
check_contains "| work | 1 | fail |" "$(cat "$out" 2>/dev/null)" \
	"a run with --model gets past the selftest, which scores each sample under its own model, and its oracle gets that model"
check "eval_model=bad" "$(cat "$(work_of "$WORK/run.err")/runs/work-1/oracle-model" 2>/dev/null)" "…as EVAL_MODEL"
kept "$(work_of "$WORK/run.err")"
out=$(PATH="$FAKE_PATH" TMPDIR="$WORK/systmp/" FAKE_RESULT=MODEL-ORACLE sh "$repo/evals/run.sh" model --arms work --n 1 2>"$WORK/run.err")
check_contains "| work | 1 | pass |" "$(cat "$out" 2>/dev/null)" "…and a run without --model passes"
check "eval_model=sonnet" "$(cat "$(work_of "$WORK/run.err")/runs/work-1/oracle-model" 2>/dev/null)" \
	"…its oracle getting the case's model"
kept "$(work_of "$WORK/run.err")"
check "" "$strays" "the runs above keep their work folders under the test's own TMPDIR"

# Hook output reaches only the session log on disk, a forked skill's in its subagents/ file.
out=$(PATH="$FAKE_PATH" FAKE_SUBAGENT_LOG=SESSION-MARKER sh "$repo/evals/run.sh" session --arms work --n 1 2>/dev/null)
check_contains "| work | 1 | pass |" "$(cat "$out" 2>/dev/null)" "the oracle reads the run's session log, subagent files included"
out=$(PATH="$FAKE_PATH" FAKE_SUBAGENT_LOG=other sh "$repo/evals/run.sh" session --arms work --n 1 2>/dev/null)
check_contains "| work | 1 | fail |" "$(cat "$out" 2>/dev/null)" "…and fails when the log lacks what the oracle needs"

# A throwaway home has no keychain login, so no run starts without a token, with or without --profile.
me="$WORK/me"
mkdir -p "$me"
printf 'personal-rule\n' >"$me/_CLAUDE.md"
me_sha=$(printf 'personal-rule\n' | { sha256sum || shasum -a 256; } 2>/dev/null | cut -c1-12)
tok="$WORK/token"
rm -f "$sentinel"
err=$(PATH="$FAKE_PATH" CLAUDE_CODE_OAUTH_TOKEN= EVALS_OAUTH_TOKEN_FILE="$WORK/no-token" FAKE_SENTINEL="$sentinel" \
	sh "$repo/evals/run.sh" profile --arms work --n 1 --profile "$me" 2>&1 >/dev/null)
check 2 "$?" "--profile with no token is refused"
check_contains "claude setup-token" "$err" "…and the refusal names claude setup-token"
check_absent "--profile" "$err" "…and names no flag as its cause"
check_no_side_effect "$sentinel" "…before any run starts"
err=$(PATH="$FAKE_PATH" CLAUDE_CODE_OAUTH_TOKEN= EVALS_OAUTH_TOKEN_FILE="$WORK/no-token" FAKE_SENTINEL="$sentinel" \
	sh "$repo/evals/run.sh" profile --arms work --n 1 2>&1 >/dev/null)
check 2 "$?" "a run without --profile and with no token is refused"
check_contains "claude setup-token" "$err" "…and the refusal names claude setup-token"
check_no_side_effect "$sentinel" "…before any run starts"
rm -f "$sentinel"
printf 'file-token-1\n' >"$tok"
chmod 644 "$tok"
err=$(PATH="$FAKE_PATH" CLAUDE_CODE_OAUTH_TOKEN= EVALS_OAUTH_TOKEN_FILE="$tok" FAKE_SENTINEL="$sentinel" \
	sh "$repo/evals/run.sh" profile --arms work --n 1 --profile "$me" 2>&1 >/dev/null)
check 2 "$?" "--profile with a token file others can read is refused"
check_contains "chmod 600" "$err" "…and the refusal says to chmod 600 it"
check_no_side_effect "$sentinel" "…before any run starts"

chmod 600 "$tok"
envlog="$WORK/env.log"
: >"$envlog"
outerr="$WORK/profile.err"
out=$(PATH="$FAKE_PATH" CLAUDE_CODE_OAUTH_TOKEN= EVALS_OAUTH_TOKEN_FILE="$tok" FAKE_ENV_LOG="$envlog" FAKE_RESULT=PROFILE-ORACLE \
	sh "$repo/evals/run.sh" profile --arms work --n 2 --profile "$me" 2>"$outerr")
result=$(cat "$out" 2>/dev/null)
check_contains "arms: work (plugin 0.0.0) (set by --arms; the case's arms: head,work) profile me@$me_sha;" "$result" \
	"the result names the profile by its basename and its CLAUDE.md's hash"
rwork=$(work_of "$outerr")
check "eval_profile=1 token=" "$(cat "$rwork/runs/work-1/oracle-env" 2>/dev/null)" \
	"the oracle of a --profile run gets EVAL_PROFILE=1 and never the token"
check_contains "home=$rwork/runs/work-1.home gitid=eval config=$rwork/profile-work-1 token=file-token-1 sources=user,project,local claudemd=personal-rule stale=no" \
	"$(cat "$envlog")" "claude gets a throwaway HOME, a copy of the profile as CLAUDE_CONFIG_DIR, the token file's token and the user setting source"
check_contains "config=$rwork/profile-work-2 token=file-token-1 sources=user,project,local claudemd=personal-rule stale=no" \
	"$(cat "$envlog")" "…and each run a fresh copy"
check_absent "file-token-1" "$result$out$(cat "$outerr")" "the token is in neither the result file nor the runner's output"

: >"$envlog"
PATH="$FAKE_PATH" CLAUDE_CODE_OAUTH_TOKEN=env-token-1 EVALS_OAUTH_TOKEN_FILE="$tok" FAKE_ENV_LOG="$envlog" FAKE_RESULT=PROFILE-ORACLE \
	sh "$repo/evals/run.sh" session --arms work --n 1 --profile "$me" >/dev/null 2>&1
check_contains "token=env-token-1 " "$(cat "$envlog")" "CLAUDE_CODE_OAUTH_TOKEN in the environment wins over the token file"

out=$(PATH="$FAKE_PATH" CLAUDE_CODE_OAUTH_TOKEN= EVALS_OAUTH_TOKEN_FILE="$tok" FAKE_SUBAGENT_LOG=SESSION-MARKER \
	sh "$repo/evals/run.sh" session --arms work --n 1 --profile "$me" 2>/dev/null)
check_contains "| work | 1 | pass |" "$(cat "$out" 2>/dev/null)" "a --profile run's session log is read from the relocated config dir"

sh "$repo/plugins/pdex/skills/personal-setup/scripts/imprint.sh" --file "$WORK/imprint-expected.md" >/dev/null 2>&1
imp_first=$(head -1 "$WORK/imprint-expected.md" 2>/dev/null)
: >"$envlog"
out=$(PATH="$FAKE_PATH" CLAUDE_CODE_OAUTH_TOKEN= EVALS_OAUTH_TOKEN_FILE="$tok" FAKE_ENV_LOG="$envlog" FAKE_RESULT=PROFILE-ORACLE \
	sh "$repo/evals/run.sh" profile --arms work --n 1 2>"$WORK/run.err")
rwork=$(work_of "$WORK/run.err")
check "home=$rwork/runs/work-1.home gitid=eval config=$rwork/runs/work-1.home/.claude token=file-token-1 sources=user,project,local claudemd=$imp_first stale=no" \
	"$(cat "$envlog")" \
	"without --profile, claude gets a throwaway HOME of the run's own, not the caller's, its .claude as CLAUDE_CONFIG_DIR, the token and the user setting source"
cmp -s "$WORK/imprint-expected.md" "$rwork/runs/work-1.home/.claude/CLAUDE.md"
check 0 "$?" "…and its CLAUDE.md is the section the arm's own imprint.sh writes"
check "eval_profile= token=" "$(cat "$rwork/runs/work-1/oracle-env" 2>/dev/null)" "…and the oracle gets no EVAL_PROFILE and never the token"
check_contains "arms: work (plugin 0.0.0, personal imprint 0.0.0) (set by --arms; the case's arms: head,work);" "$(sed -n '/Repo:/p' "$out" 2>/dev/null)" \
	"…and the result names the imprint of the arm's version as the personal file"
check_absent " profile " "$(sed -n '/Repo:/p' "$out" 2>/dev/null)" "…and no profile"

: >"$envlog"
setuplog="$WORK/setup.log"
: >"$setuplog"
out=$(PATH="$FAKE_PATH" CLAUDE_CODE_OAUTH_TOKEN=env-token-2 FAKE_ENV_LOG="$envlog" FAKE_SETUP_LOG="$setuplog" FAKE_RESULT=PROFILE-ORACLE \
	sh "$repo/evals/run.sh" profile --arms work --n 1 2>"$WORK/run.err")
rwork=$(work_of "$WORK/run.err")
check_contains "token=env-token-2 " "$(cat "$envlog")" "a token from the caller's environment reaches claude"
check "eval_profile= token=" "$(cat "$rwork/runs/work-1/oracle-env" 2>/dev/null)" "…and never the oracle"
check "token=" "$(cat "$setuplog")" "…nor a selftest's setup.sh the runner runs"

# A session gets none of the variables of a caller's Claude session, git identity or shell startup.
inlog="$WORK/inherit.log"
: >"$inlog"
printf '[user]\n\tname = caller\n' >"$WORK/caller.gitconfig"
mkdir -p "$WORK/zdot" "$WORK/callerxdg"
out=$(PATH="$FAKE_PATH" FAKE_INHERIT_LOG="$inlog" FAKE_RESULT="$caught" \
	CLAUDE_EFFORT=caller-effort CLAUDE_CODE_SESSION_ATTENDED=1 CLAUDECODE=1 CLAUDE_CODE_MESSAGING_SOCKET="$WORK/sock" \
	GIT_AUTHOR_NAME=caller GIT_COMMITTER_EMAIL=caller@example.invalid ZDOTDIR="$WORK/zdot" \
	GIT_CONFIG_GLOBAL="$WORK/caller.gitconfig" XDG_CONFIG_HOME="$WORK/callerxdg" \
	sh "$repo/evals/run.sh" demo --arms work --n 1 --draft 2>"$WORK/run.err")
inherit=$(cat "$inlog")
check_contains "effort= attended= " "$inherit" "a session sees neither the caller's CLAUDE_EFFORT nor CLAUDE_CODE_SESSION_ATTENDED"
check_contains " claudecode= messaging= " "$inherit" "…nor CLAUDECODE nor CLAUDE_CODE_MESSAGING_SOCKET"
check_contains " author= committer= " "$inherit" "…nor the caller's GIT_AUTHOR_NAME nor GIT_COMMITTER_EMAIL"
check_contains " zdotdir= " "$inherit" "…nor the caller's ZDOTDIR"
check_contains " gitglobal= " "$inherit" "…nor the caller's GIT_CONFIG_GLOBAL"
check_contains " automem=1 " "$inherit" "…and still gets the CLAUDE_CODE_DISABLE_AUTO_MEMORY the runner sets"
ihome=$(sed -n 's/.* home=\(.*\) xdg=.*/\1/p' "$inlog")
ixdg=$(sed -n 's/.* xdg=//p' "$inlog")
rwork=$(work_of "$WORK/run.err")
check "$rwork/runs/work-1.home" "$ihome" "…and runs under the run's throwaway home"
case "$ixdg" in "$ihome"/*) inside=yes ;; *) inside="no: $ixdg" ;; esac
check yes "$inside" "…with an XDG_CONFIG_HOME inside that home, not the caller's"

# The head arm's imprint comes from the head tree's script: the work tree's would name another version here.
mkdir -p "$WORK/headtree"
git -C "$repo" archive HEAD plugins/pdex | tar -x -C "$WORK/headtree"
sh "$WORK/headtree/plugins/pdex/skills/personal-setup/scripts/imprint.sh" --file "$WORK/imprint-head.md" >/dev/null 2>&1
printf '{ "name": "pdex", "version": "0.0.9" }\n' >"$repo/plugins/pdex/.claude-plugin/plugin.json"
sh "$repo/plugins/pdex/skills/personal-setup/scripts/imprint.sh" --file "$WORK/imprint-work9.md" >/dev/null 2>&1
cmp -s "$WORK/imprint-head.md" "$WORK/imprint-work9.md"
check 1 "$?" "the head and work trees' imprint scripts write different files here"
out=$(PATH="$FAKE_PATH" FAKE_RESULT="$caught" sh "$repo/evals/run.sh" demo --arms head --n 1 --draft 2>"$WORK/run.err")
rwork=$(work_of "$WORK/run.err")
cmp -s "$WORK/imprint-head.md" "$rwork/runs/head-1.home/.claude/CLAUDE.md"
check 0 "$?" "the head arm's throwaway home holds the imprint the head tree's script writes"
printf '{ "name": "pdex", "version": "0.0.0" }\n' >"$repo/plugins/pdex/.claude-plugin/plugin.json"

: >"$envlog"
out=$(PATH="$FAKE_PATH" FAKE_ENV_LOG="$envlog" FAKE_RESULT="$caught" \
	sh "$repo/evals/run.sh" demo --arms "$WORK/older/plugins/pdex,none" --n 1 --draft 2>"$WORK/run.err")
rwork=$(work_of "$WORK/run.err")
check_contains "home=$rwork/runs/older-1.home gitid=eval config=$rwork/runs/older-1.home/.claude token=fake-env-token sources=user,project,local claudemd=absent stale=no" \
	"$(cat "$envlog")" "an arm whose tree has no imprint.sh runs under a throwaway home with no CLAUDE.md"
check_contains "home=$rwork/runs/none-1.home gitid=eval config=$rwork/runs/none-1.home/.claude token=fake-env-token sources=user,project,local claudemd=absent stale=no" \
	"$(cat "$envlog")" "…as does arm none"

brk="$WORK/broken/plugins/pdex"
mkdir -p "$brk/.claude-plugin" "$brk/skills/personal-setup/scripts"
printf '{ "name": "pdex", "version": "9.9.8" }\n' >"$brk/.claude-plugin/plugin.json"
printf 'echo imprint-broke >&2\nexit 4\n' >"$brk/skills/personal-setup/scripts/imprint.sh"
rm -f "$sentinel"
err=$(PATH="$FAKE_PATH" FAKE_SENTINEL="$sentinel" sh "$repo/evals/run.sh" demo --arms "$brk" --n 1 --draft 2>&1 >/dev/null)
check 2 "$?" "an arm whose imprint.sh fails ends the eval"
check_contains "imprint-broke" "$err" "…with the script's message"
check_no_side_effect "$sentinel" "…before its session starts"
rm -f "$sentinel"
err=$(PATH="$FAKE_PATH" FAKE_SENTINEL="$sentinel" sh "$repo/evals/run.sh" demo --arms "work,$brk" --n 1 --draft 2>&1 >/dev/null)
check 2 "$?" "a later arm whose imprint.sh fails ends the eval"
check_contains "arm broken: " "$err" "…naming the arm"
check_contains "imprint-broke" "$err" "…with the script's message"
check_no_side_effect "$sentinel" "…before the first arm's session starts"

# Each run gets its own temp folder and validator answer cache, never the caller's or another run's.
tmplog="$WORK/tmp.log"
: >"$tmplog"
mkdir -p "$WORK/systmp" "$WORK/syscache"
PATH="$FAKE_PATH" TMPDIR="$WORK/systmp" XDG_CACHE_HOME="$WORK/syscache" FAKE_TMP_LOG="$tmplog" FAKE_RESULT="$caught" \
	sh "$repo/evals/run.sh" demo --arms work --n 2 --draft >/dev/null 2>&1
check "2 2 2 0" "$(printf '%s %s %s %s' "$(grep -c 'dirs=yes seen=no$' "$tmplog")" \
	"$(sed 's/ cache=.*//' "$tmplog" | sort -u | wc -l | tr -d ' ')" \
	"$(sed 's/.* cache=//; s/ dirs=.*//' "$tmplog" | sort -u | wc -l | tr -d ' ')" \
	"$(grep -cF -e "tmp=$WORK/systmp cache=" -e "cache=$WORK/syscache dirs=" "$tmplog")")" \
	"two runs each get a TMPDIR and an XDG_CACHE_HOME of their own that exist, none the caller's, and neither sees the other's files"

# A fixture file's {{PLUGIN_VERSION}} is each arm's own plugin version, in the base commit, and the
# working tree's in a selftest; arm none leaves it as written.
cp -R "$EVALS/cases/review-untouched-consumer" "$repo/evals/cases/version"
printf '{ "configVersion": "{{PLUGIN_VERSION}}" }\n' >"$repo/evals/cases/version/base/stamp.json"
printf '{ "name": "pdex", "version": "0.0.1" }\n' >"$repo/plugins/pdex/.claude-plugin/plugin.json"
out=$(PATH="$FAKE_PATH" TMPDIR="$WORK/systmp/" FAKE_RESULT="$caught" \
	sh "$repo/evals/run.sh" version --arms "head,work,$WORK/older/plugins/pdex,none" --n 1 --draft 2>"$WORK/run.err")
rwork=$(work_of "$WORK/run.err")
got=""
for a in head work older none; do
	got="$got$(jq -r '.configVersion' "$rwork/runs/$a-1/stamp.json" 2>/dev/null)|"
done
check "0.0.0|0.0.1|9.9.9|{{PLUGIN_VERSION}}|" "$got" \
	"each arm's run dir holds its own plugin version for {{PLUGIN_VERSION}}: head 0.0.0, work 0.0.1, a directory arm 9.9.9, none the token"
check "0.0.1" "$(git -C "$rwork/runs/work-1" show HEAD:stamp.json 2>/dev/null | jq -r '.configVersion' 2>/dev/null)" \
	"…written before the base commit, so the commit holds the version"
kept "$rwork"
vst="$WORK/version-selftest"
mkdir -p "$vst/base" "$vst/selftest/pass" "$vst/selftest/fail"
printf '"{{PLUGIN_VERSION}}"\n' >"$vst/base/stamp.json"
printf 'grep -qxF %s "$1/stamp.json" && grep -q PASS "$2"\n' "'\"0.0.1\"'" >"$vst/oracle.sh"
printf 'PASS\n' >"$vst/selftest/pass/result.txt"
printf 'FAIL\n' >"$vst/selftest/fail/result.txt"
check "SELFTEST version-selftest: ok" "$(sh "$repo/evals/run.sh" --selftest "$vst" 2>&1)" \
	"a selftest lays {{PLUGIN_VERSION}} as the working tree's plugin version"
printf '{ "name": "pdex", "version": "0.0.0" }\n' >"$repo/plugins/pdex/.claude-plugin/plugin.json"

# approveProjectClaudeDir: a headless run refuses writes under the project's .claude/ unless a
# PermissionRequest hook approves them; a case opts in, and only that case gets the hook.
argslog="$WORK/args.log"
: >"$argslog"
PATH="$FAKE_PATH" FAKE_ARGS_LOG="$argslog" FAKE_RESULT="$caught" sh "$repo/evals/run.sh" approve --arms work --n 1 >/dev/null 2>&1
check_contains " --settings " "$(cat "$argslog")" "a case with approveProjectClaudeDir passes claude --settings <file>"
sfile=$(sed -n 's/.* --settings \([^ ]*\).*/\1/p' "$argslog" | head -1)
hookcmd=$(jq -r '.hooks.PermissionRequest[]? | select(.matcher == "Write|Edit") | .hooks[]?.command' "$sfile" 2>/dev/null)
check_contains "$(cd "$repo/evals" && pwd)/hooks/approve-project-claude.sh" "$hookcmd" \
	"…whose PermissionRequest hook for Write|Edit runs approve-project-claude.sh by absolute path"
: >"$argslog"
PATH="$FAKE_PATH" FAKE_ARGS_LOG="$argslog" FAKE_RESULT="$caught" sh "$repo/evals/run.sh" demo --arms work --n 1 --draft >/dev/null 2>&1
check_contains " --allowedTools " "$(cat "$argslog")" "a case without approveProjectClaudeDir still reaches claude"
check_absent "--settings" "$(cat "$argslog")" "…with no --settings argument"

# The hook itself: allow inside $CLAUDE_PROJECT_DIR/.claude/ by physical path, silence elsewhere.
HOOK="$EVALS/hooks/approve-project-claude.sh"
ALLOW='{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}'
hk="$WORK/hk"
mkdir -p "$hk/proj/.claude" "$hk/proj/src" "$hk/other/.claude"
ln -s "$hk/proj" "$hk/link"
proj=$(cd "$hk/proj" && pwd -P)
ask() {
	out=$(jq -cn --arg p "$2" '{hook_event_name: "PermissionRequest", tool_name: "Write", tool_input: {file_path: $p}}' |
		CLAUDE_PROJECT_DIR=$1 sh "$HOOK" 2>/dev/null)
	echo "$out|$?"
}
check "$ALLOW|0" "$(ask "$proj" "$proj/.claude/workflow.config.json")" "the hook allows a write inside the project's .claude/"
check "$ALLOW|0" "$(ask "$proj" "$proj/.claude/skills/verifier-app/SKILL.md")" "…and one whose parent directories do not exist yet"
check "$ALLOW|0" "$(ask "$hk/link" "$proj/.claude/rules/x.md")" "…comparing physical paths when CLAUDE_PROJECT_DIR is a symlink"
check "|0" "$(ask "$proj" "$proj/src/x.ts")" "the hook prints nothing for a path under the project's src/"
check "|0" "$(ask "$proj" "$hk/other/.claude/x.md")" "…nor for another .claude/ outside the project"
check "|0" "$(ask "$proj" "$proj/.claude/../src/x.ts")" "…nor for a ../ path that leaves the project's .claude/"
check "|0" "$(ask "$proj" "$proj/.claude/new/../../src/x.ts")" "…nor for one whose .. lies in directories not yet created"

# The prompt and fixture paths reach claude as argv, never through a shell string.
grep -n 'sh -c' "$EVALS/run.sh" >/dev/null
check 1 "$?" "run.sh never hands a string to sh -c"

require_min_assertions 65
report_and_exit
