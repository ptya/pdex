#!/bin/sh
# Regression tests for ../worktree-personal-files.sh — in a linked worktree of a repository adopted
# in personal scope, copies the personal files the list marks copy from the main checkout.
# The fixture's personal files are generated from the list, so a new copy line is covered unchanged.
# Run directly: sh hooks/scripts/tests/worktree-personal-files.test.sh

cd "$(dirname "$0")" || exit 1
. ./_lib.sh

HOOK="$(pwd -P)/../worktree-personal-files.sh"
SCRIPTS=$(cd ../../../skills/init/scripts && pwd -P)
HOOKS_JSON=$(cd ../.. && pwd -P)/hooks.json
LIST="$SCRIPTS/scope-files.tsv"

T=$(mktemp -d "${TMPDIR:-/tmp}/worktree-personal-files-test.XXXXXX") || exit 1
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT HUP INT TERM
HOME="$T/home" TMPDIR="$T/tmp"
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CEILING_DIRECTORIES="$T"
GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@localhost GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@localhost
export HOME TMPDIR GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CEILING_DIRECTORIES
export GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
unset PDEX_SCOPE_FILES
mkdir -p "$HOME" "$TMPDIR"
NL='
'

field() { awk -F'\t' -v k="$1" -v n="$2" '$1 == k { print $n; exit }' "$LIST"; }
CONF_REL=$(field config 3)
PROJ_CONF_REL=$(field config 2)
subst() { printf '%s' "$1" | sed "s/<name>/$2/g"; }

# gen_files <root> — one file per copy line, a folder line a folder of two files, one in a subfolder.
# Sets GEN (relative paths, one per line), TEXT_REL, RULE_REL, EXT_REL, KIT_REL (a folder), RULE_PAT,
# KIT_PAT.
gen_files() {
	GEN=""
	while IFS='	' read -r g_kind g_proj g_pers g_mode; do
		[ "$g_mode" = copy ] || continue
		case $g_pers in
			*/)
				g_dir=$(subst "${g_pers%/}" alpha)
				KIT_REL=$g_dir KIT_PAT=${g_pers%/}
				for g_rel in "$g_dir/one.md" "$g_dir/sub/two.md"; do
					mkdir -p "$1/${g_rel%/*}"
					printf 'content of %s\n' "$g_rel" >"$1/$g_rel"
					GEN=$GEN$g_rel$NL
				done
				;;
			*)
				g_rel=$(subst "$g_pers" alpha)
				case $g_rel in */*) mkdir -p "$1/${g_rel%/*}" ;; esac
				printf 'content of %s\n' "$g_rel" >"$1/$g_rel"
				GEN=$GEN$g_rel$NL
				case $g_kind in
					text) TEXT_REL=$g_rel ;;
					rule) RULE_REL=$g_rel RULE_PAT=$g_pers ;;
					extension) EXT_REL=$g_rel ;;
				esac
				;;
		esac
	done <"$LIST"
}

# adopt <root> — a git repository with an initial empty commit and the personal config.
adopt() {
	mkdir -p "$1/${CONF_REL%/*}"
	git -C "$1" init -q
	git -C "$1" commit -q --allow-empty -m init
	printf '{}\n' >"$1/$CONF_REL"
}
ignore_commit() {
	sh "$SCRIPTS/personal-ignore.sh" apply --project-root "$1" >/dev/null
	git -C "$1" add .gitignore && git -C "$1" commit -q -m ignore
}

# each_gen <root> <test> — the generated files for which <test> <main file> <copy> fails, by name.
each_gen() {
	e_bad=""
	e_rest=$GEN
	while [ -n "$e_rest" ]; do
		e_rel=${e_rest%%"$NL"*}; e_rest=${e_rest#*"$NL"}
		"$2" "$MAIN/$e_rel" "$1/$e_rel" || e_bad="$e_bad [$e_rel]"
	done
	printf '%s' "$e_bad"
}
same() { cmp -s "$1" "$2"; }
absent() { [ ! -e "$2" ]; }
not_newer() { [ -z "$(find "$2" -newer "$REF" 2>/dev/null)" ]; }
newer() { [ -n "$(find "$2" -newer "$REF" 2>/dev/null)" ]; }
age_copies() {
	a_rest=$GEN
	while [ -n "$a_rest" ]; do
		touch -t 200001010000 "$WT/${a_rest%%"$NL"*}"
		a_rest=${a_rest#*"$NL"}
	done
}

payload() { jq -n --arg e "$1" --arg c "$2" '{hook_event_name: $e, cwd: $c}'; }
# run_wpf <event> <cwd> [project dir] — CLAUDE_PROJECT_DIR is the cwd unless given.
run_wpf() { run_hook "$HOOK" "$(payload "$1" "$2")" "${3:-$2}"; }
# main_state — every entry of the main checkout outside .git, with inode, mode, size and checksum.
main_state() {
	(cd "$MAIN" && find . -name .git -prune -o -exec ls -ldi {} + 2>/dev/null \
		&& find . -name .git -prune -o -type f -exec cksum {} + 2>/dev/null) | LC_ALL=C sort
}
# wt_run <command...> — runs the command; MAIN_SAME is yes when the main checkout outside .git is
# unchanged and nothing in it is newer than before, and MAIN_CHANGED gathers the runs where it is not.
MAIN_CHANGED=""
wt_run() {
	w_before=$(main_state)
	: >"$T/stamp"
	"$@"
	MAIN_SAME=yes
	[ "$w_before" = "$(main_state)" ] && [ -z "$(find "$MAIN" -name .git -prune -o -newer "$T/stamp" -print)" ] \
		|| { MAIN_SAME=no; MAIN_CHANGED="$MAIN_CHANGED [$*]"; }
}
# The payload is read from a file: a hook that exits unread must not fail a pipe's writer.
run_path() {
	payload SubagentStart "$WT" >"$T/payload"
	HOOK_OUT=$(PATH="$1" CLAUDE_PROJECT_DIR="$WT" /bin/sh "$HOOK" <"$T/payload" 2>"$T/err")
	HOOK_RC=$?
	HOOK_ERR=$(cat "$T/err")
}

# ── The fixture: a main checkout adopted in personal scope by hand, and a linked worktree ──
MAIN="$T/main"
WT="$T/wt"
adopt "$MAIN"
ignore_commit "$MAIN"
gen_files "$MAIN"
git -C "$MAIN" worktree add -q -b wt "$WT" 2>/dev/null
REF="$T/ref"
: >"$REF"
touch -t 200001010000 "$REF"

# 1. In the main checkout: nothing copied, no output.
run_wpf SubagentStart "$MAIN"
check "0||" "$HOOK_RC|$HOOK_OUT|$HOOK_ERR" "1: in the main checkout: exit 0, no output"
check "" "$(each_gen "$WT" absent)" "1: in the main checkout: nothing reaches the worktree"
check "" "$(git -C "$MAIN" status --short)" "1: in the main checkout: nothing written there"

# 2. In the worktree: every generated file copied, byte-equal; the config is not copied.
wt_run run_wpf SubagentStart "$WT"
check "0||" "$HOOK_RC|$HOOK_OUT|$HOOK_ERR" "2: first run: exit 0, no output"
check "" "$(each_gen "$WT" same)" "2: every generated file is present and byte-equal"
check "no" "$([ -e "$WT/$CONF_REL" ] && echo yes || echo no)" "2: the personal config is not copied"

# 3. A second run copies nothing.
age_copies
wt_run run_wpf SubagentStart "$WT"
check "0||" "$HOOK_RC|$HOOK_OUT|$HOOK_ERR" "3: second run: exit 0, no output"
check "" "$(each_gen "$WT" not_newer)" "3: second run rewrites no copy"

# 4. One rule file changed in the main checkout: every copy refreshed.
printf 'changed\n' >>"$MAIN/$RULE_REL"
wt_run run_wpf SubagentStart "$WT"
check "" "$(each_gen "$WT" newer)" "4: a changed rule file refreshes every copy"
check "" "$(each_gen "$WT" same)" "4: every copy equals the main checkout's"

# 5. A copy edited in the worktree: replaced and named on stderr.
printf 'edited in the worktree\n' >>"$WT/$TEXT_REL"
wt_run run_wpf SubagentStart "$WT"
check "" "$(each_gen "$WT" same)" "5: the edited copy is replaced"
check_contains "$WT/$TEXT_REL" "$HOOK_ERR" "5: the replaced file is named on stderr"

# 6. Files only in the worktree stay, beside the rule files and inside the kit folder.
WT_RULE=$(subst "$RULE_PAT" wtonly)
printf 'only here\n' >"$WT/$WT_RULE"
printf 'only here\n' >"$WT/$KIT_REL/wtonly.md"
printf 'changed again\n' >>"$MAIN/$RULE_REL"
wt_run run_wpf SubagentStart "$WT"
check "" "$(each_gen "$WT" same)" "6: the run copied"
check "only here|only here" "$(cat "$WT/$WT_RULE")|$(cat "$WT/$KIT_REL/wtonly.md")" \
	"6: a worktree-only rule file and a worktree-only kit file stay"

# 7. A kit tracked in the main checkout is not copied.
TRACKED_KIT=$(subst "$KIT_PAT" beta)
mkdir -p "$MAIN/$TRACKED_KIT"
printf 'tracked kit\n' >"$MAIN/$TRACKED_KIT/SKILL.md"
git -C "$MAIN" add -f -- "$TRACKED_KIT/SKILL.md" && git -C "$MAIN" commit -q -m kit
printf 'changed a third time\n' >>"$MAIN/$RULE_REL"
wt_run run_wpf SubagentStart "$WT"
check "" "$(each_gen "$WT" same)" "7: the run copied"
check "no" "$([ -e "$WT/$TRACKED_KIT/SKILL.md" ] && echo yes || echo no)" "7: a tracked kit is not copied"

# 8. A project-scope repository with a linked worktree: nothing copied.
PMAIN="$T/pmain"
mkdir -p "$PMAIN/${PROJ_CONF_REL%/*}"
git -C "$PMAIN" init -q
printf '{}\n' >"$PMAIN/$PROJ_CONF_REL"
sh "$SCRIPTS/personal-ignore.sh" apply --project-root "$PMAIN" >/dev/null
git -C "$PMAIN" add -- .gitignore "$PROJ_CONF_REL" && git -C "$PMAIN" commit -q -m init
gen_files "$PMAIN"
git -C "$PMAIN" worktree add -q -b wt "$T/pwt" 2>/dev/null
run_wpf SubagentStart "$T/pwt"
check "0||" "$HOOK_RC|$HOOK_OUT|$HOOK_ERR" "8: project scope: exit 0, no output"
check "" "$(each_gen "$T/pwt" absent)" "8: project scope: nothing copied"

# 9. The switch false in the personal config: nothing copied.
printf '{"hooks": {"worktree-personal-files": false}}\n' >"$MAIN/$CONF_REL"
rm -f "$WT/$TEXT_REL"
wt_run run_wpf SubagentStart "$WT"
check "0|no" "$HOOK_RC|$([ -e "$WT/$TEXT_REL" ] && echo yes || echo no)" "9: switched off: nothing copied"
printf '{}\n' >"$MAIN/$CONF_REL"

# 10. Without jq, without git: exit 0, nothing copied, no output. With both: copied.
for tool in sh cat git jq cmp cp mv mkdir find rm awk sed grep tr head tail ls wc dirname basename env pwd readlink; do
	p=$(command -v "$tool" 2>/dev/null) || continue
	case $p in /*) ;; *) continue ;; esac
	for set in all nojq nogit; do
		mkdir -p "$T/bin-$set"
		case $set:$tool in nojq:jq | nogit:git) continue ;; esac
		ln -sf "$p" "$T/bin-$set/$tool"
	done
done
run_path "$T/bin-nojq"
check "0|||no" "$HOOK_RC|$HOOK_OUT|$HOOK_ERR|$([ -e "$WT/$TEXT_REL" ] && echo yes || echo no)" "10: without jq: exit 0, nothing copied"
run_path "$T/bin-nogit"
check "0|||no" "$HOOK_RC|$HOOK_OUT|$HOOK_ERR|$([ -e "$WT/$TEXT_REL" ] && echo yes || echo no)" "10: without git: exit 0, nothing copied"
run_path "$T/bin-all"
check "0|yes" "$HOOK_RC|$([ -e "$WT/$TEXT_REL" ] && echo yes || echo no)" "10: the same PATH with both copies"

# 11. SessionStart: one JSON value holding the text and rule files' content; none on a second run.
rm -f "$WT/$TEXT_REL" "$WT/$RULE_REL"
wt_run run_wpf SessionStart "$WT"
check "1" "$(printf '%s' "$HOOK_OUT" | jq -s length 2>/dev/null)" "11: SessionStart prints one JSON value"
check "SessionStart" "$(printf '%s' "$HOOK_OUT" | jq -r .hookSpecificOutput.hookEventName 2>/dev/null)" \
	"11: the value names SessionStart"
ctx=$(printf '%s' "$HOOK_OUT" | jq -r .hookSpecificOutput.additionalContext 2>/dev/null)
check_contains "$(cat "$MAIN/$TEXT_REL")" "$ctx" "11: the context holds the text file's content"
check_contains "$(cat "$MAIN/$RULE_REL")" "$ctx" "11: the context holds the rule file's content"
wt_run run_wpf SessionStart "$WT"
check "" "$HOOK_OUT" "11: a second SessionStart prints nothing on stdout"

# 12. SubagentStart: cwd the worktree, CLAUDE_PROJECT_DIR the main checkout.
rm -f "$WT/$TEXT_REL"
wt_run run_wpf SubagentStart "$WT" "$MAIN"
check "" "$(each_gen "$WT" same)" "12: SubagentStart copies into the payload's worktree"
check "" "$HOOK_OUT" "12: SubagentStart prints nothing on stdout"

# 13. The ignore block only in the main checkout's working tree: one stderr notice.
M2="$T/m2"
adopt "$M2"
gen_files "$M2"
git -C "$M2" worktree add -q -b wt "$T/wt2" 2>/dev/null
sh "$SCRIPTS/personal-ignore.sh" apply --project-root "$M2" >/dev/null
run_wpf SubagentStart "$T/wt2"
check "1" "$(printf '%s\n' "$HOOK_ERR" | grep -c '\.gitignore')" "13: one notice that .gitignore is not committed"

# 14. A sixth copy line through PDEX_SCOPE_FILES is copied with no code change.
cp "$LIST" "$T/list6"
printf 'extra\tnotes/<name>.md\tnotes/<name>.extra.md\tcopy\n' >>"$T/list6"
printf 'notes/*.extra.md\n' >>"$MAIN/.gitignore"
mkdir -p "$MAIN/notes"
printf 'extra\n' >"$MAIN/notes/one.extra.md"
export PDEX_SCOPE_FILES="$T/list6"
wt_run run_wpf SubagentStart "$WT"
unset PDEX_SCOPE_FILES
check "yes" "$(cmp -s "$MAIN/notes/one.extra.md" "$WT/notes/one.extra.md" && echo yes || echo no)" \
	"14: a sixth copy line's file is copied"

# 15. An empty list file: nothing copied, exit 0.
: >"$T/empty"
rm -f "$WT/$TEXT_REL"
export PDEX_SCOPE_FILES="$T/empty"
wt_run run_wpf SubagentStart "$WT"
unset PDEX_SCOPE_FILES
check "0|no" "$HOOK_RC|$([ -e "$WT/$TEXT_REL" ] && echo yes || echo no)" "15: an empty list: exit 0, nothing copied"

# 16. A file name with a blank is copied.
BLANK=$(subst "$RULE_PAT" "my rule")
printf 'blank\n' >"$MAIN/$BLANK"
wt_run run_wpf SubagentStart "$WT"
check "yes" "$(cmp -s "$MAIN/$BLANK" "$WT/$BLANK" && echo yes || echo no)" "16: a file name with a blank is copied"

# 17. The switch is listed, and hooks.json runs the hook on SessionStart and SubagentStart.
check_contains "${NL}worktree-personal-files$NL" "$NL$(sh "$SCRIPTS/hook-switches.sh" list)$NL" \
	"17: hook-switches.sh list names worktree-personal-files"
for ev in SessionStart SubagentStart; do
	check "1" "$(jq --arg e "$ev" '[.hooks[$e] // [] | .[] | .hooks[] | .command
		| select(endswith("/hooks/scripts/worktree-personal-files.sh\""))] | length' "$HOOKS_JSON" 2>/dev/null)" \
		"17: hooks.json runs the hook on $ev"
done

has() { [ -e "$1" ] || [ -L "$1" ] && echo yes || echo no; }

# 18. A rule folder in the worktree that is a symbolic link, outside or into the main checkout: no write
# through it; the other files are still copied.
RULE_DIR=${RULE_REL%/*}
mv "$WT/$RULE_DIR" "$T/rules-saved"
mkdir -p "$T/outside"
ln -s "$T/outside" "$WT/$RULE_DIR"
rm -f "$WT/$TEXT_REL"
wt_run run_wpf SubagentStart "$WT"
check "0||yes" "$HOOK_RC|$(ls -A "$T/outside")|$(has "$WT/$TEXT_REL")" \
	"18: a rule folder linked outside the worktree receives nothing; the text file is copied"
rm -f "$WT/$RULE_DIR" "$WT/$TEXT_REL"
ln -s "$MAIN/$RULE_DIR" "$WT/$RULE_DIR"
wt_run run_wpf SubagentStart "$WT"
check "yes|yes" "$MAIN_SAME|$(has "$WT/$TEXT_REL")" \
	"18: a rule folder linked into the main checkout: nothing written there; the text file is copied"
rm -f "$WT/$RULE_DIR"
mv "$T/rules-saved" "$WT/$RULE_DIR"

# 19. A path tracked in the worktree's branch is never copied and counts as neither missing nor differing.
TRK=$(subst "$RULE_PAT" tracked)
printf 'main version\n' >"$MAIN/$TRK"
printf 'branch version\n' >"$WT/$TRK"
git -C "$WT" add -f -- "$TRK" && git -C "$WT" commit -q -m tracked
wt_run run_wpf SubagentStart "$WT"
age_copies
wt_run run_wpf SubagentStart "$WT"
check "branch version" "$(cat "$WT/$TRK")" "19: a tracked path is not overwritten"
check "" "$(each_gen "$WT" not_newer)" "19: a tracked path that differs starts no copy"
rm -f "$WT/$TRK"
wt_run run_wpf SubagentStart "$WT"
check "no" "$(has "$WT/$TRK")" "19: a tracked path deleted in the worktree is not copied"
check "" "$(each_gen "$WT" not_newer)" "19: a tracked path that is missing starts no copy"
rm -f "$WT/$TEXT_REL"
wt_run run_wpf SubagentStart "$WT"
check "yes|" "$(has "$WT/$TEXT_REL")|$HOOK_ERR" "19: a copying run prints no .gitignore notice for a tracked path"
git -C "$WT" rm -q --cached -- "$TRK" && git -C "$WT" commit -q -m untrack
rm -f "$MAIN/$TRK" "$WT/$TRK"

# 20. A 2 MB rule file reaches the SessionStart context whole.
BIG=$(subst "$RULE_PAT" big)
awk 'BEGIN { for (i = 0; i < 40000; i++) printf "line %06d of a large rule file, padded to fifty bytes\n", i
	print "the last line of the large rule file" }' >"$MAIN/$BIG"
wt_run run_wpf SessionStart "$WT"
check "1" "$(printf '%s' "$HOOK_OUT" | jq -s length 2>/dev/null)" "20: a 2 MB rule file: stdout is one JSON value"
case $(printf '%s' "$HOOK_OUT" | jq -r .hookSpecificOutput.additionalContext 2>/dev/null) in
	*"the last line of the large rule file"*) big_last=yes ;;
	*) big_last=no ;;
esac
check "yes" "$big_last" "20: the context holds the large file's last line"
rm -f "$MAIN/$BIG" "$WT/$BIG"

# 21. An unreadable source is no candidate: it makes no run rewrite the other copies.
UNR=$(subst "$RULE_PAT" unreadable)
printf 'unreadable\n' >"$MAIN/$UNR"
chmod 000 "$MAIN/$UNR"
wt_run run_wpf SubagentStart "$WT"
age_copies
wt_run run_wpf SubagentStart "$WT"
check "no" "$(has "$WT/$UNR")" "21: an unreadable source is not copied"
check "" "$(each_gen "$WT" not_newer)" "21: an unreadable source starts no copy"
chmod 600 "$MAIN/$UNR"
rm -f "$MAIN/$UNR"

# 22. CLAUDE_PROJECT_DIR unset or empty: the payload's cwd stands in.
rm -f "$WT/$TEXT_REL"
wt_run run_hook "$HOOK" "$(payload SubagentStart "$WT")"
check "0|yes" "$HOOK_RC|$(has "$WT/$TEXT_REL")" "22: CLAUDE_PROJECT_DIR unset: the payload's cwd is used"
rm -f "$WT/$TEXT_REL"
HOOK_OUT=$(payload SubagentStart "$WT" | CLAUDE_PROJECT_DIR='' sh "$HOOK" 2>/dev/null)
check "yes" "$(has "$WT/$TEXT_REL")" "22: CLAUDE_PROJECT_DIR empty: the payload's cwd is used"

# 23. No temp file stays: after a run, after a run whose copy fails, after a run stopped by TERM.
tmp_count() { find "$WT" -name '.worktree-personal-files.*' | wc -l | tr -d ' '; }
rm -f "$WT/$TEXT_REL"
wt_run run_wpf SubagentStart "$WT"
check "0" "$(tmp_count)" "23: no temp file after a run"
printf 'differs\n' >"$WT/$RULE_REL"
chmod 555 "$WT/$RULE_DIR"
wt_run run_wpf SubagentStart "$WT"
chmod 755 "$WT/$RULE_DIR"
check "0|0" "$HOOK_RC|$(tmp_count)" "23: no temp file after a run whose copy fails (a read-only folder)"
mkdir -p "$T/bin-term"
for f in "$T"/bin-all/*; do ln -sf "$(readlink "$f")" "$T/bin-term/${f##*/}"; done
rm -f "$T/bin-term/cp"
printf '#!/bin/sh\nkill -TERM "$PPID"\nexit 1\n' >"$T/bin-term/cp"
chmod 755 "$T/bin-term/cp"
rm -f "$WT/$TEXT_REL"
run_path "$T/bin-term"
check "0" "$(tmp_count)" "23: no temp file after a run stopped by TERM"

# 24. The count of git processes does not grow with the count of candidates.
M3="$T/m3"
adopt "$M3"
printf 'cnt/\n' >"$M3/.gitignore"
git -C "$M3" worktree add -q -b wt "$T/w3" 2>/dev/null
cp "$LIST" "$T/list-count"
printf 'extra\tcnt/<name>.md\tcnt/<name>.md\tcopy\n' >>"$T/list-count"
mkdir -p "$M3/cnt" "$T/bin-count"
for f in "$T"/bin-all/*; do ln -sf "$(readlink "$f")" "$T/bin-count/${f##*/}"; done
rm -f "$T/bin-count/git"
printf '#!/bin/sh\necho git >>"$GIT_LOG"\nexec "%s" "$@"\n' "$(command -v git)" >"$T/bin-count/git"
chmod 755 "$T/bin-count/git"
git_runs() {
	: >"$T/git-log"
	payload SubagentStart "$T/w3" | GIT_LOG="$T/git-log" PDEX_SCOPE_FILES="$T/list-count" \
		PATH="$T/bin-count" CLAUDE_PROJECT_DIR="$T/w3" /bin/sh "$HOOK" >/dev/null 2>&1
	wc -l <"$T/git-log" | tr -d ' '
}
for n in 01 02 03; do printf '%s\n' "$n" >"$M3/cnt/$n.md"; done
runs3=$(git_runs)
for n in 04 05 06 07 08 09 10 11 12; do printf '%s\n' "$n" >"$M3/cnt/$n.md"; done
runs12=$(git_runs)
check "12" "$(ls "$T/w3/cnt" | wc -l | tr -d ' ')" "24: the run over 12 candidates copied them"
check "yes" "$([ "${runs3:-0}" -gt 0 ] && echo yes || echo no)" "24: the stub logged the git processes"
check "$runs3" "$runs12" "24: 3 and 12 candidates start the same number of git processes"

# 25. A symbolic link in the main checkout, a file or a kit folder, is never copied.
LINKED=$(subst "$RULE_PAT" linked)
printf 'target\n' >"$T/link-target"
ln -s "$T/link-target" "$MAIN/$LINKED"
KIT_LINK=$(subst "$KIT_PAT" linked)
mkdir -p "$T/kit-target"
printf 'kit\n' >"$T/kit-target/SKILL.md"
ln -s "$T/kit-target" "$MAIN/$KIT_LINK"
rm -f "$WT/$TEXT_REL"
wt_run run_wpf SubagentStart "$WT"
check "yes|no|no" "$(has "$WT/$TEXT_REL")|$(has "$WT/$LINKED")|$(has "$WT/$KIT_LINK")" \
	"25: a linked rule file and a linked kit folder are not copied"
rm -f "$MAIN/$LINKED" "$MAIN/$KIT_LINK"

# 26. A copy keeps the file's mode.
printf '#!/bin/sh\n' >"$MAIN/$KIT_REL/run.sh"
chmod 755 "$MAIN/$KIT_REL/run.sh"
wt_run run_wpf SubagentStart "$WT"
check "yes" "$([ -x "$WT/$KIT_REL/run.sh" ] && echo yes || echo no)" "26: an executable kit file stays executable"

# 27. One stderr line per replaced file.
printf 'edited\n' >>"$WT/$TEXT_REL"
printf 'edited\n' >>"$WT/$RULE_REL"
wt_run run_wpf SubagentStart "$WT"
check "2|2" "$(printf '%s\n' "$HOOK_ERR" | wc -l | tr -d ' ')|$(printf '%s\n' "$HOOK_ERR" | grep -c replaced)" \
	"27: two files replaced, two stderr lines"

# 28. A SessionStart run that copies only kit and extension files prints no stdout.
rm -f "$WT/$KIT_REL/one.md" "$WT/$EXT_REL"
wt_run run_wpf SessionStart "$WT"
check "|yes|yes" "$HOOK_OUT|$(has "$WT/$KIT_REL/one.md")|$(has "$WT/$EXT_REL")" \
	"28: copying only kit and extension files prints no stdout"

# 29. The hook spells no personal path: no .local. and no CLAUDE beyond the variable CLAUDE_PROJECT_DIR.
check "0" "$(grep -c '\.local\.' "$HOOK")" "29: the hook holds no .local."
check "0" "$(sed 's/CLAUDE_PROJECT_DIR//g' "$HOOK" | grep -c CLAUDE)" "29: the hook holds no CLAUDE"

# 30. A folder with no config, with a linked worktree: nothing written, no output.
NC="$T/noconf"
git -C "$T" init -q noconf
git -C "$NC" commit -q --allow-empty -m init
git -C "$NC" worktree add -q -b wt "$T/noconf-wt" 2>/dev/null
run_wpf SessionStart "$T/noconf-wt"
check "0|||.git" "$HOOK_RC|$HOOK_OUT|$HOOK_ERR|$(ls -A "$T/noconf-wt")" "30: no config: nothing written, no output"

# 31. No folder is created outside the worktree: .claude, then .claude/skills, a link to a folder outside.
tree_list() { find "$1" 2>/dev/null | LC_ALL=C sort; }
TOP=${KIT_REL%%/*}
KIT_PARENT=${KIT_REL%/*}
mkdir -p "$T/out-top" "$T/out-skills"
mv "$WT/$TOP" "$T/top-saved"
ln -s "$T/out-top" "$WT/$TOP"
before=$(tree_list "$T/out-top")
wt_run run_wpf SubagentStart "$WT"
check "$before" "$(tree_list "$T/out-top")" "31: a linked top folder: nothing created below the outside folder"
rm -f "$WT/$TOP"
mv "$T/top-saved" "$WT/$TOP"
mv "$WT/$KIT_PARENT" "$T/skills-saved"
ln -s "$T/out-skills" "$WT/$KIT_PARENT"
before=$(tree_list "$T/out-skills")
wt_run run_wpf SubagentStart "$WT"
check "$before" "$(tree_list "$T/out-skills")" "31: a linked kit parent folder: nothing created below the outside folder"
rm -f "$WT/$KIT_PARENT"
mv "$T/skills-saved" "$WT/$KIT_PARENT"

# 32. No temp file stays after a copy that fails midway: cp writes part of its destination, exits 1.
mkdir -p "$T/bin-cpfail"
for f in "$T"/bin-all/*; do ln -sf "$(readlink "$f")" "$T/bin-cpfail/${f##*/}"; done
rm -f "$T/bin-cpfail/cp"
printf '#!/bin/sh\nfor a; do d=$a; done\necho x >>"%s"\nprintf part >"$d"\nexit 1\n' "$T/cp-log" >"$T/bin-cpfail/cp"
chmod 755 "$T/bin-cpfail/cp"
rm -f "$WT/$TEXT_REL" "$T/cp-log"
run_path "$T/bin-cpfail"
check "yes|0" "$([ -s "$T/cp-log" ] && echo yes || echo no)|$(tmp_count)" "32: no temp file after a copy that fails midway"
rm -f "$WT/$TEXT_REL"

# Every worktree run above left the main checkout unchanged.
check "" "$MAIN_CHANGED" "every worktree run leaves the main checkout unchanged"

require_min_assertions 66
report_and_exit
