#!/bin/sh
# skills/finalize-plan/scripts/finalize-stamp.sh — the finalize stamp, written and checked.
#
# What this file pins:
#   * --check NEVER WRITES. The document's bytes are compared before and after every check,
#     including the stale and unstamped cases, because a check that "helpfully" stamps is the
#     failure the split exists to prevent.
#   * THE STAMP NEVER CHECKSUMS ITSELF. Stamping twice yields the same checksum; a stamp that
#     hashed its own line would read stale the moment it was written.
#   * EACH EXIT CODE IS ITS OWN STATE. fresh 0, not-a-spec 0, unstamped 2, stale 3, unreadable 1,
#     usage 64 — the task-ledger rules branch on the number, so a state that collapsed into another
#     would silently change what a session does.
#   * ONE STAMP LINE, UNDER THE FIRST H1. A re-stamp replaces, never appends; a document with no
#     H1 gets it under its front matter or at the top rather than nowhere, and a "# " in a fence
#     is not an H1.
#   * THE STAMP IS FORMATTER-STABLE. The format hook never sees a file this script writes, so the
#     stamp lands as its own block, one blank line each side: taking it back out restores a
#     formatted document byte for byte, a paragraph after it is never lazily quoted into it, and
#     a stamp from the old blank-less layout is re-laid on re-stamp. Writing a 64K+ document with
#     SIGPIPE ignored prints nothing on stderr.
#   * AN OPEN OWNER QUESTION REFUSES THE STAMP, AND THE GATE FAILS CLOSED. --stamp exits 4 and
#     writes nothing while a row under an Owner questions heading reads anything but settled,
#     engineer or answered; a row outside that section, or in a fenced example, does not count. A
#     finalized plan with an open owner question is the state a session must never start from.
#   * LEDGER STATUS IS NOT A CHANGE. A tick, a "start now" cell, a Frontier line and whitespace
#     leave the stamp fresh — a tick writes the first three after every task — while a Consumes
#     cell, a Status column, a ticked line's text or a note beside them reads stale. A stamp over
#     the raw lines, from before the rule, still reads fresh.
#   * NOT-A-SPEC WINS. A stamped document with no Acceptance criteria field is not a spec, whatever
#     the stamp says.
#
# Mutation-tested by: hashing the whole file instead of body(), returning 0 for stale, appending
# rather than replacing on re-stamp, and letting --check fall through to --stamp — each goes red
# here. The open-question gate was mutated two ways: a status test that never matches, and a
# section test that reads every table in the document; both go red. The fail-closed rewrite was
# mutated seven ways — matching `open` only, no normalising, an exact H2 heading, a positional
# Status column, no escaped-pipe handling, a no-Status table let through, fences read — each red.
# The ledger rule was mutated seven ways — stamping the raw checksum, no start-now blanking,
# blanking every table's last column, no raw-stamp acceptance, no Frontier continuation, no
# checkbox flip, no whitespace squeeze — each red. (A `|| true` on body()'s grep was tried as a fifth and found to be dead code: without
# `set -e` a non-matching grep aborts nothing, so it was removed rather than tested.) The layout
# was mutated four ways — no blank line before the stamp, none after it, the old blank lines kept
# beside a replaced stamp, the anchor read inside a fence — each red; so does putting the old
# `body | grep -q` pipe back ahead of the write.

cd "$(dirname "$0")" || exit 1
SCRIPT=../../../skills/finalize-plan/scripts/finalize-stamp.sh
WORK=$(mktemp -d "${TMPDIR:-/tmp}/finalize-stamp-test.XXXXXX") || exit 1
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0
record() {
	if [ "$2" -eq 0 ]; then
		pass=$((pass + 1))
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		[ -n "${3:-}" ] && echo "  $3"
	fi
}
run() {
	RUN_OUT=$(sh "$SCRIPT" "$@" 2>"$WORK/err")
	RUN_RC=$?
	RUN_ERR=$(cat "$WORK/err")
}
bytes() { cksum < "$1"; }

spec() {
	cat > "$1" <<'EOF'
# Plan: a thing

Intro prose.

### C-1: Real

**Acceptance criteria:** the count is 3.
EOF
}

# --- usage ---
run --help
record "--help exits 0" "$RUN_RC"
case "$RUN_OUT" in *"--check"*"--stamp"*) record "--help names both modes" 0 ;; *) record "--help names both modes" 1 "$RUN_OUT" ;; esac
run
[ "$RUN_RC" -eq 64 ]; record "no arguments is usage (64)" $?
run --wat x
[ "$RUN_RC" -eq 64 ]; record "an unknown mode is usage (64)" $?
run --check
[ "$RUN_RC" -eq 64 ]; record "--check without a document is usage (64)" $?
run --check "$WORK/missing.md"
[ "$RUN_RC" -eq 1 ]; record "a missing document exits 1" $?
case "$RUN_ERR" in *"cannot read"*) record "…and says so on stderr" 0 ;; *) record "…and says so on stderr" 1 "$RUN_ERR" ;; esac

# --- not a spec ---
printf '# Ledger\n\n- [ ] a task\n- [x] done\n' > "$WORK/ledger.md"
before=$(bytes "$WORK/ledger.md")
run --check "$WORK/ledger.md"
[ "$RUN_RC" -eq 0 ]; record "a checkbox ledger with no Acceptance criteria is not-a-spec, exit 0" $?
case "$RUN_OUT" in "finalize: not-a-spec "*) record "…and the line's first word is not-a-spec" 0 ;; *) record "…and the line's first word is not-a-spec" 1 "$RUN_OUT" ;; esac
[ "$before" = "$(bytes "$WORK/ledger.md")" ]; record "--check wrote nothing (not-a-spec)" $?

# --- unstamped ---
spec "$WORK/plan.md"
before=$(bytes "$WORK/plan.md")
run --check "$WORK/plan.md"
[ "$RUN_RC" -eq 2 ]; record "a spec with no stamp is unstamped, exit 2" $?
case "$RUN_OUT" in "finalize: unstamped "*"finalize-plan"*) record "…and names the skill to run" 0 ;; *) record "…and names the skill to run" 1 "$RUN_OUT" ;; esac
[ "$before" = "$(bytes "$WORK/plan.md")" ]; record "--check wrote nothing (unstamped)" $?

# --- stamp ---
run --stamp "$WORK/plan.md"
[ "$RUN_RC" -eq 0 ]; record "--stamp exits 0" $?
case "$RUN_OUT" in "finalize: stamped "*"> Finalized "*", checksum "*) record "--stamp prints the line it wrote" 0 ;; *) record "--stamp prints the line it wrote" 1 "$RUN_OUT" ;; esac
[ "$(grep -c '^> Finalized ' "$WORK/plan.md")" -eq 1 ]; record "exactly one stamp line" $?
[ "$(sed -n 3p "$WORK/plan.md" | cut -c1-12)" = "> Finalized " ]; record "the stamp sits under the first H1" $?
[ -z "$(sed -n 2p "$WORK/plan.md")" ] && [ -z "$(sed -n 4p "$WORK/plan.md")" ]; record "…with one blank line on each side" $?
grep -q '^# Plan: a thing$' "$WORK/plan.md"; record "the title survives" $?
grep -q 'Acceptance criteria' "$WORK/plan.md"; record "the body survives" $?

# --- fresh ---
before=$(bytes "$WORK/plan.md")
run --check "$WORK/plan.md"
[ "$RUN_RC" -eq 0 ]; record "a stamped, unchanged spec is fresh, exit 0" $?
case "$RUN_OUT" in "finalize: fresh "*) record "…first word fresh" 0 ;; *) record "…first word fresh" 1 "$RUN_OUT" ;; esac
[ "$before" = "$(bytes "$WORK/plan.md")" ]; record "--check wrote nothing (fresh)" $?

# --- the stamp does not checksum itself ---
first=$(grep '^> Finalized ' "$WORK/plan.md" | sed 's/.*checksum //')
run --stamp "$WORK/plan.md"
second=$(grep '^> Finalized ' "$WORK/plan.md" | sed 's/.*checksum //')
[ "$first" = "$second" ]; record "re-stamping an unchanged document keeps the checksum" $? "first=$first second=$second"
[ "$(grep -c '^> Finalized ' "$WORK/plan.md")" -eq 1 ]; record "re-stamping replaces rather than appends" $?

# --- stale ---
printf '\n**Acceptance criteria:** and the total is 4.\n' >> "$WORK/plan.md"
before=$(bytes "$WORK/plan.md")
run --check "$WORK/plan.md"
[ "$RUN_RC" -eq 3 ]; record "a stamped spec edited since is stale, exit 3" $?
case "$RUN_OUT" in "finalize: stale "*"changed since"*) record "…first word stale, naming the stamp it was checked against" 0 ;; *) record "…first word stale, naming the stamp it was checked against" 1 "$RUN_OUT" ;; esac
[ "$before" = "$(bytes "$WORK/plan.md")" ]; record "--check wrote nothing (stale)" $?
run --stamp "$WORK/plan.md"
run --check "$WORK/plan.md"
[ "$RUN_RC" -eq 0 ]; record "re-stamping a stale document makes it fresh again" $?

# --- a stamped document that is not a spec is still not a spec ---
printf '# Notes\n\n> Finalized 2026-01-01, checksum 1-1\n\nprose\n' > "$WORK/notes.md"
run --check "$WORK/notes.md"
[ "$RUN_RC" -eq 0 ]; record "not-a-spec wins over a stamp" $?
case "$RUN_OUT" in "finalize: not-a-spec "*) record "…and says not-a-spec" 0 ;; *) record "…and says not-a-spec" 1 "$RUN_OUT" ;; esac

# --- no H1 ---
printf 'Prose first.\n\n**Acceptance criteria:** x.\n' > "$WORK/noh1.md"
run --stamp "$WORK/noh1.md"
[ "$(sed -n 1p "$WORK/noh1.md" | cut -c1-12)" = "> Finalized " ]; record "with no H1 the stamp goes at the top" $?
[ -z "$(sed -n 2p "$WORK/noh1.md")" ] && [ "$(sed -n 3p "$WORK/noh1.md")" = "Prose first." ]; record "…and the paragraph after it stays out of the blockquote" $?
run --check "$WORK/noh1.md"
[ "$RUN_RC" -eq 0 ]; record "…and reads fresh" $?

# --- the stamp is formatter-stable ---
# unstamp <file>: the document with its stamp block taken back out — the stamp line and the blank
# line after it.
unstamp() { awk -v p='> Finalized ' 'index($0, p) == 1 { drop = 1; next } drop && $0 == "" { drop = 0; next } { drop = 0; print }' "$1"; }
spec "$WORK/fmt.md"
cp "$WORK/fmt.md" "$WORK/fmt.orig"
run --stamp "$WORK/fmt.md"
unstamp "$WORK/fmt.md" | cmp -s - "$WORK/fmt.orig"; record "taking the stamp block out of a formatted document restores it byte for byte" $?
cp "$WORK/fmt.md" "$WORK/fmt.once"
run --stamp "$WORK/fmt.md"
cmp -s "$WORK/fmt.md" "$WORK/fmt.once"; record "re-stamping a stamped document the same day changes no byte" $?
printf '# T\n> Finalized 2026-01-01, checksum 1-1\nprose right under.\n\n**Acceptance criteria:** x.\n' > "$WORK/tight.md"
run --stamp "$WORK/tight.md"
[ -z "$(sed -n 2p "$WORK/tight.md")" ] && [ -z "$(sed -n 4p "$WORK/tight.md")" ] && [ "$(sed -n 5p "$WORK/tight.md")" = "prose right under." ]; record "an old blank-less stamp is re-laid, and the prose under it stays prose" $? "$(cat "$WORK/tight.md")"
printf -- '---\ntitle: x\n---\n\nIntro.\n\n**Acceptance criteria:** x.\n' > "$WORK/front.md"
run --stamp "$WORK/front.md"
[ "$(sed -n 1p "$WORK/front.md")" = "---" ] && [ "$(sed -n 5p "$WORK/front.md" | cut -c1-12)" = "> Finalized " ]; record "with front matter and no H1 the stamp goes under the front matter" $? "$(cat "$WORK/front.md")"
printf 'Intro.\n\n```sh\n# install\n```\n\n**Acceptance criteria:** x.\n' > "$WORK/fence.md"
run --stamp "$WORK/fence.md"
[ "$(sed -n 1p "$WORK/fence.md" | cut -c1-12)" = "> Finalized " ]; record "a # line inside a fence is not the H1" $? "$(cat "$WORK/fence.md")"
spec "$WORK/big.md"
i=0; while [ $i -lt 2000 ]; do echo "Filler line $i, long enough to pass the pipe buffer."; i=$((i + 1)); done >> "$WORK/big.md"
(trap '' PIPE; sh "$SCRIPT" --stamp "$WORK/big.md" > /dev/null 2> "$WORK/big.err")
[ ! -s "$WORK/big.err" ]; record "stamping a 64K+ document with SIGPIPE ignored prints nothing on stderr" $? "$(cat "$WORK/big.err")"

# --- a path with a space ---
spec "$WORK/my plan.md"
run --stamp "$WORK/my plan.md"
run --check "$WORK/my plan.md"
[ "$RUN_RC" -eq 0 ]; record "a path with a space stamps and checks" $?

# --- an open owner question refuses the stamp ---
questions() {
	spec "$1"
	cat >> "$1" <<EOF

## Owner questions

| Id | Task | Question | Status | Source |
| -- | ---- | -------- | ------ | ------ |
| Q1 | C-1  | a        | settled | stories:1 |
| Q2 | C-1  | b        | $2 | — |

## Next

| Q9 | C-1 | c | open | — |
EOF
}
questions "$WORK/q.md" open
before=$(bytes "$WORK/q.md")
run --stamp "$WORK/q.md"
[ "$RUN_RC" -eq 4 ]; record "--stamp refuses (exit 4) while an owner question is open" $? "rc=$RUN_RC"
[ "$before" = "$(bytes "$WORK/q.md")" ]; record "…and writes nothing" $?
# The refusal names the document before its rows, and $WORK's random mktemp suffix can spell "Q2" or
# "Q9" itself (about 1 run in 600), so the rows are read from after the path, as "<id> (".
rows=${RUN_ERR#*"$WORK/q.md"}
case "$rows" in *"Q2 ("*) record "…and names the open row" 0 ;; *) record "…and names the open row" 1 "$RUN_ERR" ;; esac
case "$rows" in *"Q9 ("*) record "a row outside ## Owner questions does not count" 1 "$RUN_ERR" ;; *) record "a row outside ## Owner questions does not count" 0 ;; esac
questions "$WORK/q2.md" answered
run --stamp "$WORK/q2.md"
[ "$RUN_RC" -eq 0 ]; record "every row closed: --stamp writes" $? "rc=$RUN_RC $RUN_ERR"
run --check "$WORK/q2.md"
[ "$RUN_RC" -eq 0 ]; record "…and it reads fresh" $?

# --- the gate fails closed: every other spelling of a status refuses ---
# Only a byte-exact `open` in the fifth column under `## Owner questions` used to refuse, so a bold,
# capitalised or annotated status, a deeper heading, an escaped pipe and a missing column all stamped.
gate() { # gate <name> <heading> <header row> <data row>
	spec "$WORK/$1.md"
	printf '\n%s\n\n%s\n| -- | -- | -- | -- |\n%s\n' "$2" "$3" "$4" >> "$WORK/$1.md"
	run --stamp "$WORK/$1.md"
}
H5='| Id | Task | Question | Status | Source |'
for c in '**open**' 'Open' 'open — waiting on legal' '`open`' '' 'pending'; do
	gate status "## Owner questions" "$H5" "| Q1 | C-1 | a | $c | — |"
	[ "$RUN_RC" -eq 4 ]; record "a Status of '$c' refuses the stamp" $? "rc=$RUN_RC"
done
gate h3 "### owner questions" "$H5" "| Q1 | C-1 | a | open | — |"
[ "$RUN_RC" -eq 4 ]; record "the heading counts at any depth and in any case" $? "rc=$RUN_RC"
gate notask "## Owner questions" "| Id | Question | Status | Source |" "| Q1 | a | open | — |"
[ "$RUN_RC" -eq 4 ]; record "the Status column is found by its header, not its position" $? "rc=$RUN_RC"
gate notask2 "## Owner questions" "| Id | Question | Status | Source |" "| Q1 | a | settled | stories:1 |"
[ "$RUN_RC" -eq 0 ]; record "…so a closed row in a table without a Task column stamps" $? "rc=$RUN_RC $RUN_ERR"
gate nostatus "## Owner questions" "| Id | Task | Question | Source |" "| Q1 | C-1 | a | — |"
[ "$RUN_RC" -eq 4 ]; record "a table with no Status column refuses whole" $? "rc=$RUN_RC"
gate pipe "## Owner questions" "$H5" '| Q1 | C-1 | a \| b | settled | stories:1 |'
[ "$RUN_RC" -eq 0 ]; record "an escaped pipe stays inside its cell, so a closed row still stamps" $? "rc=$RUN_RC $RUN_ERR"
gate bold "## Owner questions" "$H5" "| Q1 | C-1 | a | **Engineer** | the reason |"
[ "$RUN_RC" -eq 0 ]; record "a closed status stamps whatever its case and emphasis" $? "rc=$RUN_RC $RUN_ERR"
spec "$WORK/fenced.md"
printf '\n## Owner questions\n\n```\n| Id | Task | Question | Status | Source |\n| Q4 | {task} | {…} | open | — |\n```\n' >> "$WORK/fenced.md"
run --stamp "$WORK/fenced.md"
[ "$RUN_RC" -eq 0 ]; record "a table inside a fence is an example, not a row" $? "rc=$RUN_RC $RUN_ERR"

# --- a stale stamp from an older format is still a stamp ---
spec "$WORK/old.md"
printf '> Finalized 2026-01-01, checksum 42-7\n' >> "$WORK/old.md"
run --check "$WORK/old.md"
[ "$RUN_RC" -eq 3 ]; record "a stamp anywhere in the document counts, and a wrong checksum is stale" $?

# --- ledger status and whitespace are not a change; what sits beside them is ---
ledger() {
	spec "$1"
	cat >> "$1" <<'EOF'

- [ ] **Goal:** a toast.
  - [ ] Owner's call: one each.

| Task | Consumes | Start now? |
| ---- | -------- | ---------- |
| C-1  | —        | **yes**    |
| C-2  | P-1      | after C-1  |

| Id | Question | Status |
| -- | -------- | ------ |
| Q1 | a \| b   | answered |

**Frontier:** C-1, and C-2 once
its mock lands.
EOF
}
edited() { # <name> <sed script>: a stamped ledger plan, then the edit, then --check
	ledger "$WORK/$1.md"
	sh "$SCRIPT" --stamp "$WORK/$1.md" > /dev/null
	sed "$2" "$WORK/$1.md" > "$WORK/$1.tmp" && mv "$WORK/$1.tmp" "$WORK/$1.md"
	run --check "$WORK/$1.md"
}
TICK='s/- \[ \] \*\*Goal/- [x] **Goal/; s/  - \[ \] Owner/  - [X] Owner/; s/| \*\*yes\*\*    |/| done |/; s/| after C-1  |/| **yes** |/; s/^\*\*Frontier:\*\* C-1, and C-2 once$/**Frontier:** C-2./; /^its mock lands\.$/d'
edited tick "$TICK"
[ "$RUN_RC" -eq 0 ]; record "ticks, the start-now column and a wrapped Frontier leave the stamp fresh" $? "$RUN_OUT"
edited spaces 's/the count is 3\./the  count is 3.  /; /^Intro prose\.$/G'
[ "$RUN_RC" -eq 0 ]; record "whitespace and blank lines leave the stamp fresh" $? "$RUN_OUT"
edited consumes "$TICK; s/| P-1      |/| P-1, P-2 |/"
[ "$RUN_RC" -eq 3 ]; record "a Consumes cell beside the start-now cell is stale" $? "$RUN_OUT"
edited status "$TICK; s/answered/open/"
[ "$RUN_RC" -eq 3 ]; record "a Status column is not the start-now column" $? "$RUN_OUT"
edited goal "$TICK; s/a toast\./a toast, once./"
[ "$RUN_RC" -eq 3 ]; record "a ticked line whose text changed is stale" $? "$RUN_OUT"
edited note "$TICK; s/^its mock lands\.$//; s/^Intro prose\.$/Intro prose. Recorded while building: Node 24./"
[ "$RUN_RC" -eq 3 ]; record "a note added beside the tick is stale" $? "$RUN_OUT"
ledger "$WORK/raw.md"
raw=$(cksum < "$WORK/raw.md" | awk '{ print $1 "-" $2 }')
printf '> Finalized 2026-01-01, checksum %s\n' "$raw" >> "$WORK/raw.md"
run --check "$WORK/raw.md"
[ "$RUN_RC" -eq 0 ]; record "a stamp taken over the raw lines, before the ledger rule, is still fresh" $? "$RUN_OUT"

ran=$((pass + fail))
[ "$ran" -ge 40 ] || { fail=$((fail + 1)); echo "FAIL: only $ran assertions ran; floor is 40"; }
echo "$(basename "$0"): $pass passed, $fail failed"
[ "$fail" -eq 0 ]
