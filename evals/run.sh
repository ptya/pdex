#!/bin/sh
# Run one eval case: fresh fixture copy per run, headless `claude -p`, arms interleaved, an oracle
# scores each run. Dev-only, never shipped. The method and its rules: CONTRIBUTING.md,
# "Run it before you believe it".
set -u
# Taken before any child starts, into a name a caller cannot have exported: only claude gets it.
unset TOKEN
TOKEN=${CLAUDE_CODE_OAUTH_TOKEN:-}
unset CLAUDE_CODE_OAUTH_TOKEN

usage() {
	cat <<'EOF'
usage: evals/run.sh <case> [--arms A,B] [--n N] [--model M] [--max-usd X] [--profile DIR] [--draft]
       evals/run.sh --selftest [<case> | <case dir>]

  <case>       a directory under evals/cases/
  --arms       comma list, interleaved per round (default: the case's "arms", else head,work)
                 head  plugins/pdex as committed at HEAD
                 work  plugins/pdex in the working tree
                 none  no plugin
                 <dir> any plugin directory (a variant under test)
  --n          runs per arm (default: 3)
  --model      model for every run (default: the case's "model", else sonnet)
  --max-usd    stop starting runs once spend reaches this (default: 10)
  --profile    each run gets a fresh copy of DIR as CLAUDE_CONFIG_DIR, its CLAUDE.md (stored as _CLAUDE.md
                 in a case) the personal file; the oracle gets EVAL_PROFILE=1
  --draft      allow an uncommitted case; results go to the scratch dir, not evals/results/
  --selftest   no API: each oracle must pass selftest/pass and every other selftest/pass* folder, and fail
                 selftest/fail and every other selftest/fail* folder; a folder's setup.sh, if any, runs in its
                 run dir first, and a result.txt it writes into its first argument is the reply; a
                 folder's model file names the run's model its oracle gets, else none

The oracle gets RUN_DIR, CASE_DIR, EVAL_PROFILE and EVAL_MODEL, the run's model (empty in a selftest
sample with no model file: the oracle reads the case's). A record names the case's arms when --arms
runs others. In a fixture file, {{PLUGIN_VERSION}} becomes the arm's plugin version (the working
tree's in a selftest); arm none keeps the token.

Every run gets a throwaway HOME of its own, with a .gitconfig naming the user eval and nothing from
the real home. Without --profile, CLAUDE_CONFIG_DIR is <HOME>/.claude, and its CLAUDE.md is what the
arm's own skills/personal-setup/scripts/imprint.sh writes; arm none and an arm without that script
get none. Sessions run with --setting-sources user,project,local. A throwaway home has no keychain
login: the token comes from $CLAUDE_CODE_OAUTH_TOKEN, else from
${EVALS_OAUTH_TOKEN_FILE:-~/.claude/evals-oauth-token} (mode 600, from `claude setup-token`).

Stdout is the result file's path, nothing else. The record names the work folder as <tmp>/<name>;
the last stderr line, "transcripts: <path>/runs/", names its real path.
Exit: 0 done, 1 a run or oracle error, 2 usage or a refused precondition.
EOF
}

EVALS=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$EVALS/.." && pwd)

die() { echo "run.sh: $1" >&2; exit 2; }

# Copy the case's base tree into $1, commit it, then lay the change/ overlay on top uncommitted:
# files the overlay adds stay untracked, as an executor skill leaves them. $3 is the plugin version
# that replaces {{PLUGIN_VERSION}} in every fixture file; empty leaves the token.
build_run_dir() {
	dest=$1 case_dir=$2 version=${3:-}
	mkdir -p "$dest" || return 1
	cp -R "$case_dir/base/." "$dest/" && unmask "$dest" && stamp_version "$dest" "$version" || return 1
	git -C "$dest" init -q &&
		git -C "$dest" add -A &&
		git -C "$dest" -c user.name=eval -c user.email=eval@localhost commit -qm base || return 1
	if [ -d "$case_dir/change" ]; then
		cp -R "$case_dir/change/." "$dest/" && unmask "$dest" && stamp_version "$dest" "$version" || return 1
	fi
}

# A fixture pinned to one version goes stale at the next release; the token keeps it the arm's own.
stamp_version() {
	[ -n "$2" ] || return 0
	sv=$(printf '%s' "$2" | sed 's/[\/&\\]/\\&/g')
	find "$1" -name .git -prune -o -type f -exec grep -lF '{{PLUGIN_VERSION}}' {} + | while IFS= read -r f; do
		sed "s/{{PLUGIN_VERSION}}/$sv/g" "$f" >"$f.stamp" && cat "$f.stamp" >"$f" && rm -f "$f.stamp" || exit 1
	done
}

plugin_version() { jq -r '.version // empty' "$1/.claude-plugin/plugin.json" 2>/dev/null; }

# Fixtures store `.claude/`, `CLAUDE.md` and `CLAUDE.local.md` as `_dot_claude/`, `_CLAUDE.md` and
# `_CLAUDE.local.md`: under their real names they would load into every session working in this repo.
unmask() {
	find "$1" -depth -name _dot_claude -type d | while IFS= read -r p; do
		mkdir -p "${p%/*}/.claude" && cp -R "$p/." "${p%/*}/.claude/" && rm -rf "$p"
	done
	find "$1" -name _CLAUDE.md -type f | while IFS= read -r p; do mv "$p" "${p%/*}/CLAUDE.md"; done
	find "$1" -name _CLAUDE.local.md -type f | while IFS= read -r p; do mv "$p" "${p%/*}/CLAUDE.local.md"; done
}

# oracle <case_dir> <run_dir> <result_file> <transcript> <session_dir> <model> — exit 0 pass,
# 1 fail, anything else broken. An empty model leaves the oracle to read the case's.
oracle() {
	RUN_DIR=$2 CASE_DIR=$1 EVAL_PROFILE=${EVAL_PROFILE:-} EVAL_MODEL=${6:-} sh "$1/oracle.sh" "$2" "$3" "$4" "$5"
}

selftest_case() {
	case_dir=$1 name=$(basename "$1") ok=0 work_version=$(plugin_version "$ROOT/plugins/pdex")
	for kind in pass fail; do
		[ -d "$case_dir/selftest/$kind" ] || { echo "SELFTEST $name: missing selftest/$kind"; ok=1; }
	done
	for st in "$case_dir"/selftest/pass*/ "$case_dir"/selftest/fail*/; do
		[ -d "$st" ] || continue
		st=${st%/} kind=$(basename "$st")
		d=$(mktemp -d "${TMPDIR:-/tmp}/evals-selftest.XXXXXX") || return 1
		build_run_dir "$d/run" "$case_dir" "$work_version" >/dev/null 2>&1 || { echo "SELFTEST $name: fixture does not build"; ok=1; rm -rf "$d"; continue; }
		if [ -d "$st/tree" ]; then cp -R "$st/tree/." "$d/run/" && unmask "$d/run" && stamp_version "$d/run" "$work_version"; fi
		if [ -f "$st/setup.sh" ]; then
			setup="$(cd "$st" && pwd)/setup.sh"
			(cd "$d/run" && sh "$setup" "$d") >/dev/null 2>&1 || { echo "SELFTEST $name: selftest/$kind/setup.sh exited $?"; ok=1; rm -rf "$d"; continue; }
		fi
		result="$st/result.txt"; [ -f "$result" ] || { [ -f "$d/result.txt" ] || : >"$d/result.txt"; result="$d/result.txt"; }
		session="$st/session"; [ -d "$session" ] || { mkdir -p "$d/session"; session="$d/session"; }
		# A sample is scored under its own model, never the --model of the run it gates.
		model=""; [ -f "$st/model" ] && model=$(cat "$st/model")
		oracle "$case_dir" "$d/run" "$result" /dev/null "$session" "$model" >/dev/null 2>&1
		got=$?
		case "$kind:$got" in
			pass*:0 | fail*:1) ;;
			*) echo "SELFTEST $name: oracle exited $got on selftest/$kind"; ok=1 ;;
		esac
		rm -rf "$d"
	done
	[ "$ok" -eq 0 ] && echo "SELFTEST $name: ok"
	return "$ok"
}

if [ "${1:-}" = "--selftest" ]; then
	status=0
	if [ -n "${2:-}" ]; then
		case "$2" in */*) c=$2 ;; *) c="$EVALS/cases/$2" ;; esac
		selftest_case "$c" || status=1
	else
		for c in "$EVALS"/cases/*/; do selftest_case "${c%/}" || status=1; done
	fi
	exit "$status"
fi

[ $# -ge 1 ] || { usage >&2; exit 2; }
case "$1" in -h | --help) usage; exit 0 ;; esac
CASE=$1; shift
CASE_DIR="$EVALS/cases/$CASE"
[ -f "$CASE_DIR/case.json" ] || die "no case.json in $CASE_DIR"
[ -f "$CASE_DIR/oracle.sh" ] || die "no oracle.sh in $CASE_DIR"

ARMS="" N=3 MODEL="" MAX_USD=10 DRAFT=0 PROFILE="" EVAL_PROFILE=""
while [ $# -gt 0 ]; do
	case "$1" in
		--arms) ARMS=$2; shift 2 ;;
		--n) N=$2; shift 2 ;;
		--model) MODEL=$2; shift 2 ;;
		--max-usd) MAX_USD=$2; shift 2 ;;
		--profile) PROFILE=$2; shift 2 ;;
		--draft) DRAFT=1; shift ;;
		*) die "unknown option $1" ;;
	esac
done

for tool in claude jq git; do command -v "$tool" >/dev/null || die "$tool not found"; done
TIMEOUT_BIN=$(command -v timeout || command -v gtimeout) || die "timeout (coreutils) not found"

# The hypothesis and decision rule are fixed before any result exists: a case edited after its
# runs can no longer move the bar it is judged by.
if [ "$DRAFT" -eq 0 ] && [ -n "$(git -C "$ROOT" status --porcelain -- "evals/cases/$CASE")" ]; then
	die "evals/cases/$CASE has uncommitted changes — commit the case first, or pass --draft"
fi
for key in prompt hypothesis decision; do
	[ -n "$(jq -r ".$key // empty" "$CASE_DIR/case.json")" ] || die "case.json has no \"$key\""
done

PROFILE_TAG=""
if [ -n "$PROFILE" ]; then
	[ -f "$PROFILE/CLAUDE.md" ] || [ -f "$PROFILE/_CLAUDE.md" ] || die "--profile $PROFILE holds no CLAUDE.md or _CLAUDE.md"
	EVAL_PROFILE=1
fi
if [ -z "$TOKEN" ]; then
	tf=${EVALS_OAUTH_TOKEN_FILE:-$HOME/.claude/evals-oauth-token}
	if [ -f "$tf" ]; then
		[ "$(ls -l "$tf" | cut -c5-10)" = "------" ] || die "$tf is readable by group or others — chmod 600 it"
		TOKEN=$(cat "$tf")
	fi
fi
[ -n "$TOKEN" ] || die "every run gets a throwaway home and config dir, which have no keychain login; run \`claude setup-token\` and put the token in \$HOME/.claude/evals-oauth-token (chmod 600) or export CLAUDE_CODE_OAUTH_TOKEN"
IMPRINT=skills/personal-setup/scripts/imprint.sh

selftest_case "$CASE_DIR" >&2 || die "oracle selftest failed — fix the oracle before spending"

PROMPT=$(jq -r '.prompt' "$CASE_DIR/case.json")
TOOLS=$(jq -r '(.allowedTools // ["Read","Grep","Glob"]) | join(",")' "$CASE_DIR/case.json")
CELL_TIMEOUT=$(jq -r '.timeout // 600' "$CASE_DIR/case.json")
[ -n "$MODEL" ] || MODEL=$(jq -r '.model // "sonnet"' "$CASE_DIR/case.json")
CASE_ARMS=$(jq -r '.arms // "head,work"' "$CASE_DIR/case.json")
[ -n "$ARMS" ] || ARMS=$CASE_ARMS
# The decision rule a record copies may name the case's arms, so a record that ran others says so.
ARMS_NOTE=""
[ "$ARMS" = "$CASE_ARMS" ] || ARMS_NOTE=" (set by --arms; the case's arms: $CASE_ARMS)"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/evals-$CASE.XXXXXX") || exit 1
mkdir -p "$WORK/runs"

# A headless session refuses writes under the project's .claude/; an opted-in case gets a hook that
# approves those and nothing else. The hook command is shell-parsed, so its path is single-quoted.
SETTINGS=""
if [ "$(jq -r '.approveProjectClaudeDir // false' "$CASE_DIR/case.json")" = true ]; then
	hook="$EVALS/hooks/approve-project-claude.sh"
	[ -f "$hook" ] || die "approveProjectClaudeDir needs $hook"
	case "$hook" in *\'*) die "the hook path holds a single quote: $hook" ;; esac
	SETTINGS="$WORK/settings.json"
	jq -n --arg cmd "sh '$hook'" \
		'{hooks: {PermissionRequest: [{matcher: "Write|Edit", hooks: [{type: "command", command: $cmd}]}]}}' \
		>"$SETTINGS" || exit 1
fi

# A run writes its session and settings into the config dir, so each run gets its own copy of this one.
if [ -n "$PROFILE" ]; then
	mkdir -p "$WORK/profile" && cp -R "$PROFILE/." "$WORK/profile/" && unmask "$WORK/profile" || exit 1
	h=$({ sha256sum || shasum -a 256; } <"$WORK/profile/CLAUDE.md" 2>/dev/null | cut -c1-12)
	PROFILE_TAG="$(basename "$(cd "$PROFILE" && pwd)")@$h"
fi

# Resolve each arm to a plugin directory ("" = none) once, before the first run.
arm_dir() {
	case "$1" in
		none) echo "" ;;
		work) (cd "$ROOT/plugins/pdex" && pwd -P) ;;
		head)
			if [ ! -d "$WORK/arm-head" ]; then
				mkdir -p "$WORK/arm-head" &&
					git -C "$ROOT" archive HEAD plugins/pdex | tar -x -C "$WORK/arm-head" || return 1
			fi
			(cd "$WORK/arm-head/plugins/pdex" && pwd -P) ;;
		*) [ -f "$1/.claude-plugin/plugin.json" ] || return 1; (cd "$1" && pwd -P) ;;
	esac
}
# A directory arm is named after the directory holding its plugins/pdex, if any.
arm_label() {
	case "$1" in head | work | none) echo "$1" ;; *) basename "${1%/plugins/pdex}" ;; esac
}
# Each arm by label and plugin version: a directory arm's path is gone once its scratch dir is.
OLDIFS=$IFS; IFS=,
ARM_NAMES="" k=0
for arm in $ARMS; do
	d=$(arm_dir "$arm") || die "arm $arm does not resolve to a plugin directory"
	v=none personal=none k=$((k + 1))
	[ -n "$d" ] && v=$(jq -r '.version // "unversioned"' "$d/.claude-plugin/plugin.json" 2>/dev/null)
	[ -n "$d" ] && [ -f "$d/$IMPRINT" ] && personal="imprint ${v:-unreadable}"
	[ -n "$PROFILE" ] && personal=""
	# Each run writes the imprint only when it starts; one that fails then wastes the runs already paid for.
	if [ -n "$personal" ] && [ "$personal" != none ]; then
		mkdir -p "$WORK/imprint-check/$k" || exit 1
		msg=$(sh "$d/$IMPRINT" --file "$WORK/imprint-check/$k/CLAUDE.md" 2>&1) ||
			die "arm $(arm_label "$arm"): $IMPRINT exited $?: $msg"
	fi
	ARM_NAMES="${ARM_NAMES:+$ARM_NAMES, }$(arm_label "$arm") (plugin ${v:-unreadable}${personal:+, personal $personal})"
done
IFS=$OLDIFS

ROWS="$WORK/rows.tsv"
: >"$ROWS"
spent=0 stopped=""
i=1
while [ "$i" -le "$N" ] && [ -z "$stopped" ]; do
	IFS=,
	for arm in $ARMS; do
		IFS=$OLDIFS
		if [ "$(echo "$spent >= $MAX_USD" | bc)" -eq 1 ]; then stopped="max-usd"; break; fi
		label=$(arm_label "$arm")-$i
		R="$WORK/runs/$label"
		pdir=$(arm_dir "$arm")
		pver=""; [ -n "$pdir" ] && pver=$(plugin_version "$pdir")
		build_run_dir "$R" "$CASE_DIR" "$pver" || { echo "run $label: fixture does not build" >&2; exit 1; }
		if [ -n "$pdir" ]; then set -- --plugin-dir "$pdir"; else set --; fi
		if [ -n "$SETTINGS" ]; then set -- "$@" --settings "$SETTINGS"; fi
		# Sessions commit in some fixtures, and git takes the identity from HOME.
		home="$R.home" config="$R.home/.claude"
		mkdir -p "$home" && printf '[user]\n\tname = eval\n\temail = eval@example.invalid\n' >"$home/.gitconfig" || exit 1
		if [ -n "$PROFILE" ]; then
			config="$WORK/profile-$label"
			rm -rf "$config" && mkdir -p "$config" && cp -R "$WORK/profile/." "$config/" || exit 1
		else
			mkdir -p "$config" || exit 1
			if [ -n "$pdir" ] && [ -f "$pdir/$IMPRINT" ]; then
				msg=$(sh "$pdir/$IMPRINT" --file "$config/CLAUDE.md" 2>&1) ||
					{ echo "run $label: $IMPRINT exited $?: $msg" >&2; exit 1; }
			fi
		fi
		echo "run $label …" >&2
		# The validator keeps its answers under XDG_CACHE_HOME: a shared cache or temp folder would let
		# one run's cached answers and fixed-name files reach the next.
		mkdir -p "$R.tmp" "$R.cache" || exit 1
		started=$(date +%s)
		(cd "$R" || exit 1
			# A runner started inside a Claude session would hand every eval session its effort, attended flag, messaging socket and git identity.
			for n in $(env | awk '/^(CLAUDE_|CLAUDECODE|GIT_AUTHOR_|GIT_COMMITTER_)[A-Za-z0-9_]*=/ { sub(/=.*/, ""); print }'); do
				unset "$n"
			done
			# A caller's ZDOTDIR would make the session's shell read the real home's rc files.
			unset ZDOTDIR
			TMPDIR=$R.tmp XDG_CACHE_HOME=$R.cache
			HOME=$home XDG_CONFIG_HOME=$home/.config CLAUDE_CONFIG_DIR=$config
			export TMPDIR XDG_CACHE_HOME HOME XDG_CONFIG_HOME CLAUDE_CONFIG_DIR
			# A caller's GIT_CONFIG_GLOBAL would replace the home's .gitconfig for git.
			unset GIT_CONFIG_GLOBAL
			CLAUDE_CODE_DISABLE_AUTO_MEMORY=1 CLAUDE_CODE_OAUTH_TOKEN=$TOKEN "$TIMEOUT_BIN" "$CELL_TIMEOUT" \
				claude -p "$PROMPT" --model "$MODEL" --output-format stream-json --verbose \
				--setting-sources user,project,local --strict-mcp-config --allowedTools "$TOOLS" "$@" \
				>"$R.jsonl" 2>"$R.err")
		exit_code=$?
		# The runner's own clock: a session the timeout kills writes no result record to read a duration from.
		secs=$(($(date +%s) - started))

		# A run counts only if the plugin under test is the one that loaded.
		loaded=$(jq -r 'select(.type == "system" and .subtype == "init") | [.plugins[]? | select(.name == "pdex") | .path] | join(" ")' \
			"$R.jsonl" 2>/dev/null | head -1)
		valid=yes
		[ "$loaded" = "$pdir" ] || valid="no: loaded '${loaded:-nothing}'"
		# Only the last result record is the reply; -c keeps a multi-line one on one line for tail.
		jq -c 'select(.type == "result") | .result // ""' "$R.jsonl" 2>/dev/null | tail -1 | jq -r '.' >"$R.result.txt" 2>/dev/null

		# The stream omits hook output; the session log on disk, subagents included, carries it.
		mkdir -p "$R.session"
		sid=$(jq -r 'select(.type == "system" and .subtype == "init") | .session_id // empty' "$R.jsonl" 2>/dev/null | head -1)
		log=""
		[ -n "$sid" ] && log=$(find "$config/projects" -maxdepth 2 -name "$sid.jsonl" 2>/dev/null | head -1)
		if [ -n "$log" ]; then
			cp "$log" "$R.session/"
			if [ -d "${log%.jsonl}" ]; then cp -R "${log%.jsonl}/." "$R.session/"; fi
		fi
		cost=$(jq -r 'select(.type == "result") | .total_cost_usd // 0' "$R.jsonl" 2>/dev/null | tail -1)
		spent=$(echo "$spent + ${cost:-0}" | bc)

		if [ "$valid" != yes ]; then
			verdict=invalid
		elif [ "$exit_code" -ne 0 ]; then
			verdict="error (exit $exit_code)"
		else
			oracle "$CASE_DIR" "$R" "$R.result.txt" "$R.jsonl" "$R.session" "$MODEL" >"$R.oracle" 2>&1
			case $? in 0) verdict=pass ;; 1) verdict=fail ;; *) verdict="oracle error" ;; esac
		fi
		[ "$valid" = yes ] || verdict="$verdict ($valid)"
		printf '%s\t%s\t%s\t%s\t%s\n' "$(arm_label "$arm")" "$i" "$verdict" "${cost:-0}" "${secs:-0}" >>"$ROWS"
		echo "run $label: $verdict, \$${cost:-0}" >&2
		IFS=,
	done
	IFS=$OLDIFS
	i=$((i + 1))
done

DATE=$(date +%Y-%m-%d)
if [ "$DRAFT" -eq 1 ]; then
	OUT="$WORK/result.md"
else
	# A second run of a case on one day gets its own file: a result is never overwritten.
	OUT="$EVALS/results/$DATE-$CASE.md" k=2
	while [ -e "$OUT" ]; do OUT="$EVALS/results/$DATE-$CASE-$k.md" k=$((k + 1)); done
fi
mkdir -p "$(dirname "$OUT")"
sha=$(git -C "$ROOT" rev-parse --short HEAD)
case ",$ARMS," in
	*,work,*) [ -n "$(git -C "$ROOT" status --porcelain -- plugins/pdex)" ] && sha="$sha (+ uncommitted plugin changes in arm work)" ;;
esac
{
	echo "# $CASE — $DATE"
	echo
	echo "- **Claude Code:** $(claude --version 2>/dev/null | head -1); model \`$MODEL\`"
	echo "- **Repo:** $sha; arms: $ARM_NAMES$ARMS_NOTE${PROFILE_TAG:+ profile $PROFILE_TAG}; n=$N per arm${stopped:+; stopped early: $stopped}"
	echo "- **Hypothesis:** $(jq -r '.hypothesis' "$CASE_DIR/case.json")"
	echo "- **Decision rule (fixed before the runs):** $(jq -r '.decision' "$CASE_DIR/case.json")"
	echo
	echo "| arm | run | verdict | cost \$ | seconds |"
	echo "|---|--:|---|--:|--:|"
	awk -F'\t' '{ printf "| %s | %s | %s | %.3f | %s |\n", $1, $2, $3, $4, $5 }' "$ROWS"
	echo
	echo "**Tally:** $(awk -F'\t' '{ n[$1]++; if ($3 == "pass") p[$1]++ } END { for (a in n) printf "%s %d/%d  ", a, p[a] + 0, n[a] }' "$ROWS")— total \$$(printf '%.2f' "$spent")"
	echo
	echo "**Limits:** n=$N per arm, one fixture; only a large difference between arms means anything."
	echo
	echo "**Verdict:** _apply the decision rule above, in the same commit as this file._"
	echo
	# A temp folder path names one machine, so the record carries <tmp> for it and stderr the real one.
	echo "Transcripts (not committed): \`<tmp>/${WORK##*/}/runs/\`"
} >"$OUT"
echo "transcripts: $WORK/runs/" >&2
echo "$OUT"
grep -q 'oracle error\|^.*error (exit' "$ROWS" && exit 1
exit 0
