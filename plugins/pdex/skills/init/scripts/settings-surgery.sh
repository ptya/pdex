#!/bin/sh
# settings-surgery.sh — the deterministic halves of the two `.claude/settings.json` procedures in
# skills/init/references/plugin-enablement.md: resolving the marketplace name, writing the
# `enabledPlugins` key, and pruning hook entries an earlier plugin version wrongly wrote there.
# With `enable --share` it also copies the marketplace's address from the user's
# `known_marketplaces.json` into `extraKnownMarketplaces`, in the same write.
# Also merges the plan store's two permission rules into a user-level settings file.
#
# What it deliberately does NOT do: ask anything. Which of two duplicate keys to keep, and whether a
# dead key is a stale entry or a mid-reinstall one, are the calling skill's conversations. This
# script reports state (`inspect`, `resolve-marketplace`) or executes an answer already decided
# (`enable --replace`). Every failure is loud, specific and non-zero — the skill reads the message,
# fixes the named cause and re-runs.
#
# ── Never a partial write ────────────────────────────────────────────────────────────────
# `.claude/settings.json` is hand-edited, so a trailing comma is normal. Every subcommand refuses a
# file that doesn't parse and writes NOTHING: a merge computed from a partial read silently drops a
# project's unrelated settings. A no-op never rewrites the file either — `prune-hooks` finding
# nothing, or `enable` finding the key already `true`, report and leave the bytes untouched, so a
# re-run can't churn the user's own formatting.
#
# ── OURS AND SUSPECT, AND WHY THERE IS NO THIRD CLASS ────────────────────────────────────
# A `"hooks"` entry written by an older version names its command either through
# `${CLAUDE_PLUGIN_ROOT}` or as a machine-absolute path. For the second, the needle is
# `pdex/hooks/scripts/` behind a `/` rather than the literal
# `plugins/pdex/hooks/scripts/` the reference names: it covers that one AND an installed
# copy's `…/plugins/cache/<marketplace>/pdex/hooks/scripts/…`, which the narrower needle
# misses.
#
# A command is OURS on exactly two spellings, and nothing else ever is:
#   * it contains `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/` — the token is its own boundary; or
#   * it contains `pdex/hooks/scripts/` with a `/` immediately before `pdex` — a
#     PATH-segment boundary, which may sit anywhere inside a longer path and still prove the segment
#     that follows is this plugin's. `my-pdex/…` fails it;
#     `…/cache/acme-marketplace/pdex/…` passes it, inside quotes or not.
#
# A command carrying the needle that fails that boundary is a SUSPECT: reported by `inspect`
# (`plugin_hook_suspect:` / `plugin_hook_suspects:`), reported as `suspects_left:` by `prune-hooks`,
# and touched by neither. Three rounds of review tried to decide those cases by parsing the command's
# shell quoting in jq — a word boundary that counted only outside an unclosed quote, then a
# backslash-aware version of it — and each round admitted a new false positive or hid a real hook:
# `sh pdex/…` versus `'…/my pdex/…'` versus `"…/it'pdex/…"` versus a
# backslash-escaped quote. Shell-quote parsing is not implementable safely here, so it is gone.
#
# The asymmetry is what makes the conservative rule right rather than merely simpler: a FALSE
# POSITIVE deletes another plugin's hook, which is data loss this pass cannot undo, while a FALSE
# NEGATIVE is a leftover the user can see on a suspect line and act on. A bare relative spelling
# (`sh pdex/hooks/scripts/x.sh`, or the same without the interpreter) is therefore a suspect
# and not ours: no plugin version ever wrote one — the two forms above are the documented ones —
# so treating it as ours buys nothing and risks a stranger's hook.
#
# POSIX sh + jq only. No bashisms, no GNU-only flags — runs on macOS BSD userland and on Linux.
# Invocable as `sh settings-surgery.sh …` as well as directly, so it does not depend on the
# executable bit surviving a marketplace install.

PROG=$(basename "$0")

# This plugin's own name — the fixed half of the `<plugin>@<marketplace>` key. Only the marketplace
# half varies, which is what `resolve-marketplace` is for. `enable` takes its prefix from --key
# instead, so a fork that renames the plugin still gets a correct merge.
PLUGIN_NAME="pdex"

HOOK_NEEDLE_TOKEN='${CLAUDE_PLUGIN_ROOT}/hooks/scripts/'
HOOK_NEEDLE_PATH="$PLUGIN_NAME/hooks/scripts/"

# One definition of "this command is ours", shared by inspect and prune-hooks: they must agree
# exactly, or the count would report one set of entries and the write remove another. The whole
# predicate is two `contains` and one character test — no quote state, no word boundary, no
# positional exception (see the header for the three rounds that proved those unimplementable).
# `indices` is 0-based, so an occurrence at offset 0 has no preceding character and cannot satisfy
# the path boundary: a bare relative spelling is a suspect, never ours.
JQ_OWNS_DEF='
	def owns($n1; $n2):
		contains($n1)
		or (. as $c | (indices($n2) | map(. > 0 and ($c[. - 1:.] == "/")) | any));
	def cmd_is_ours($n1; $n2):
		type == "string" and owns($n1; $n2);
	def cmd_is_suspect($n1; $n2):
		type == "string" and contains($n2) and (owns($n1; $n2) | not);
'

# ── Exit codes ───────────────────────────────────────────────────────────────────────────
EX_OK=0            # done — see the report on stdout
EX_USAGE=1         # bad invocation, or a path that can't be read/written
EX_PARSE=2         # --settings exists but is not valid JSON (jq's error is quoted); nothing written
EX_UNRESOLVED=3    # resolve-marketplace: neither non-interactive lookup resolved a name
EX_AMBIGUOUS=4     # enable: two or more <plugin>@… keys would remain; the skill must ask first
EX_ABSENT=5        # inspect: --settings does not exist (the report is still printed)
EX_SHAPE=6         # a key this operation must touch has an unusable type; nothing written
EX_SHARE=7         # enable --share: the known marketplace gives no address to share; nothing written

usage() {
	cat <<EOF
Usage:
  $PROG resolve-marketplace --plugin-root <dir>
  $PROG inspect --settings <path> [--plugin-root <dir>] [--marketplaces <file>]
  $PROG inspect --user-settings [--plugin-root <dir>] [--marketplaces <file>]
  $PROG enable --settings <path> --key <plugin>@<marketplace> [--replace <key>]…
         [--share [--marketplaces <file>]]
  $PROG prune-hooks --settings <path>
  $PROG allow-store --settings <path> --store-root <dir> [--check]
  $PROG allow-store --user-settings --store-root <dir> [--check]
  $PROG --help

The mechanical halves of skills/init/references/plugin-enablement.md. It never asks and never
guesses: every interactive decision that file names stays with the calling skill.

Subcommands:
  resolve-marketplace   Print the marketplace name on stdout, using ONLY the two non-interactive
                        lookups, in order: (1) the path segment directly after 'plugins/cache/' in
                        --plugin-root's absolute path — a segment, never a count of levels; then
                        (2) '.name' from <plugin-root>/../../.claude-plugin/marketplace.json, the
                        enclosing marketplace manifest. Exit $EX_UNRESOLVED means neither resolved —
                        that is the caller's cue to ask (or, in update Step 2, to record no finding).
                        The source of the answer is noted on stderr.
  inspect               Report-only classification of --settings. Writes nothing, ever. Reports:
                        whether the file is present and parses; every '$PLUGIN_NAME@…' key in
                        enabledPlugins with its value; the resolved marketplace name when
                        --plugin-root is given; whether a single recorded key's marketplace half
                        differs from it (the dead-key signal — reported 'unknown' rather than
                        guessed when the name is unresolvable or there isn't exactly one key); the
                        number of hook entries resolving to this plugin's hooks/scripts/
                        (plugin_hook_entries, one plugin_hook_command line each); and the number
                        that carry '$PLUGIN_NAME/hooks/scripts/' WITHOUT the path boundary below
                        (plugin_hook_suspects, one plugin_hook_suspect line each — reported so a
                        leftover is visible, never treated as ours). With --plugin-root it also
                        prints 'marketplace_source: <kind>', the source kind the known marketplaces
                        file records for the resolved name (github, git, directory, file, or any
                        other kind as written), or 'unknown' when the file, the entry or the kind
                        cannot be read. After it, 'download_reference: <state>', what
                        enable --share --key $PLUGIN_NAME@<that name> would do with
                        extraKnownMarketplaces.<that name>:
                          absent    the entry is missing and the address can be shared: no entry,
                                    no extraKnownMarketplaces key (null counts as missing), no
                                    settings file, or a settings file holding null. enable may
                                    still refuse for its own reasons (two or more $PLUGIN_NAME@
                                    keys, an enabledPlugins that is not an object)
                          present   the entry's source equals what --share would write
                          differs   the entry's source differs, or extraKnownMarketplaces is
                                    present and not an object
                          none      every other case: the name is unresolved, --share would
                                    refuse the address with exit $EX_SHARE, or the settings file
                                    is not one JSON object or null
                        A missing file is never an error here.
  enable                Merge --key into enabledPlugins with the boolean value true. Creates --settings as
                        {} if absent (creating its parent directory). Preserves every other settings
                        key and every other enabledPlugins entry, and never adds a "hooks" key.
                        Refuses with exit $EX_AMBIGUOUS if two or more keys sharing --key's
                        '<plugin>@' prefix would remain — the prose asks which to keep first.
                        --replace <key> removes exactly that key in the same write; repeat it once
                        per key the user decided to drop. ONLY a boolean true is already-enabled:
                        the string "true", 1, or any other value is a hand-edit Claude Code does
                        not read as enabled, so it is rewritten to boolean true rather than
                        short-circuited. Enabling is this subcommand's whole job.

                        --share also sets extraKnownMarketplaces.<marketplace>, the marketplace
                        half of --key, in the same write, so a teammate's Claude Code can find the
                        marketplace. It copies from that name's entry in the known marketplaces
                        file only {"source": {"source", "repo"}} for a github source or
                        {"source": {"source", "url"}} for a git one, plus "ref" when the entry has
                        a non-empty string ref. An http:// or https:// url loses its
                        user[:password]@ part; an ssh:// or user@host:path url is copied as it
                        is. Every other key and every other
                        extraKnownMarketplaces entry is kept in its order. An entry already there
                        is never changed. The rules above are checked first; an address that
                        cannot be shared is exit $EX_SHARE. Reports one more line:
                          share: added                    the entry was written
                          share: present                  the entry's source already equals it
                          share: kept (differs from the known source)
                                                          the entry differs and is left as it is
                        and, after 'share: added', 'credentials left out of the shared address' when
                        the url lost a user[:password]@ part.
                        When the key needs no change and the entry is present or kept, it is
                        exit $EX_OK and no write.
                        Without --share the known marketplaces file is never read.
  prune-hooks           Remove every hook entry whose command is OURS, then cascade-prune each
                        matcher left with no hooks, each event array left empty, and the top-level
                        "hooks" key if it ends up empty. Hooks this plugin does not own are left
                        untouched, and so is every SUSPECT — reported as 'suspects_left: N' when
                        there are any. Removing nothing is exit $EX_OK and no write.

                        OURS is exactly two spellings and nothing else: a command containing
                        '\${CLAUDE_PLUGIN_ROOT}/hooks/scripts/' (the token is its own boundary), or
                        one containing '$PLUGIN_NAME/hooks/scripts/' with a '/' IMMEDIATELY BEFORE
                        '$PLUGIN_NAME' — a path-segment boundary, valid anywhere inside a longer
                        path, quoted or not. A command that carries the needle any other way
                        ('my-$PLUGIN_NAME/hooks/scripts/…', '…/my $PLUGIN_NAME/hooks/scripts/…',
                        'sh $PLUGIN_NAME/hooks/scripts/x.sh', or the same relative spelling bare)
                        is a SUSPECT: counted and named by inspect, never removed here.

                        Why so conservative: the two error directions are not symmetric. A false
                        positive DELETES another plugin's hook — data loss this pass cannot undo —
                        while a false negative is a leftover the suspect lines make visible and the
                        user can remove by hand. Deciding the remaining cases would mean parsing the
                        command string's shell quoting, which three review rounds showed is not
                        implementable safely here; no plugin version ever wrote a bare relative
                        spelling anyway.
  allow-store           Merge the two rules that let a session read and edit the plan store,
                        'Edit(/<dir>/**)' and 'Read(/<dir>/**)' with <dir> the --store-root, into
                        permissions.allow. A rule is present only as that exact string; a missing
                        one is appended at the end, Edit before Read, and every other key and entry
                        is kept in its order. Creates --settings as {} if absent (creating its
                        parent directory). Both present is exit $EX_OK and no write. Reports
                        edit_rule and read_rule as added or present. With --check it writes
                        nothing, ever, and reports settings_present and each rule as present or
                        absent; an absent file is exit $EX_OK.

Arguments:
  --settings <path>     The project's .claude/settings.json; allow-store takes the
                        user-level settings file instead.
  --user-settings       inspect and allow-store only, in place of --settings: the user-level
                        settings file \${CLAUDE_CONFIG_DIR:-\$HOME/.claude}/settings.json, an
                        empty CLAUDE_CONFIG_DIR counting as unset. The report's 'settings:' line
                        names it. A usage error with --settings, or when neither CLAUDE_CONFIG_DIR
                        nor HOME is set and not empty.
  --plugin-root <dir>   This plugin's root — \${CLAUDE_PLUGIN_ROOT} at the call site.
  --key <k>             <plugin>@<marketplace>, e.g. $PLUGIN_NAME@pdex. Refused as a
                        usage error when it holds an ASCII control character.
  --replace <k>         An existing prefix-matched key to drop in the same write. Repeatable.
  --store-root <dir>    The plan store's root: absolute, trailing slashes dropped. Refused when
                        empty, '/', relative, not valid UTF-8, or holding a control character
                        (U+0001 to U+001F, U+007F, U+0080 to U+009F) or one of ( ) * ? [ ] { }.
  --check               allow-store only: report the two rules, write nothing.
  --share               enable only: also write extraKnownMarketplaces.<marketplace>.
  --marketplaces <file> enable --share and inspect: the known marketplaces file. Default:
                        \${CLAUDE_CODE_PLUGIN_CACHE_DIR}/known_marketplaces.json when that variable
                        is set and not empty, else
                        \${CLAUDE_CONFIG_DIR:-\$HOME/.claude}/plugins/known_marketplaces.json.
  --help                This text.

Exit codes:
  $EX_OK  done; the report is on stdout
  $EX_USAGE  usage error, or a path that can't be read / written. Also, for enable, prune-hooks and
     allow-store: --settings, followed through its symbolic links, ends at something
     not a regular file (inspect reports it as absent, exit $EX_ABSENT); for a write, a file not
     writable, more than 40 links or a loop, or a link whose absent target lies in a directory that
     does not exist. For allow-store also: a file not readable, or more than 40 links or a loop under
     --check (an absent link target under --check is exit 0 and settings_present: no). Nothing is
     written or created. A write replaces the file at the end of the links, which stay links, and
     keeps its mode
  $EX_PARSE  --settings exists but is not valid JSON (jq's own error is quoted). NOTHING is written,
     by any subcommand — rewriting a file you could not fully read loses unrelated settings. For
     allow-store: the file is not one JSON value — empty, only white space, two or more values,
     or text that does not parse
  $EX_UNRESOLVED  resolve-marketplace only: neither non-interactive lookup resolved a name. Ask
  $EX_AMBIGUOUS  enable only: two or more <plugin>@… keys would remain. Nothing is written — report
     them, ask which to keep, and re-run with --replace for each one dropped
  $EX_ABSENT  inspect only: --settings does not exist, or is a directory or another file that is not
     a regular file, reported as settings_present: no. The report is still printed. (enable and
     allow-store create the file; prune-hooks treats absence as nothing to prune and allow-store
     --check reports it absent, both exiting $EX_OK)
  $EX_SHAPE  --settings parses, but a key this operation must touch has an unusable type
     (enabledPlugins or hooks present and not an object; for allow-store, permissions present and
     not an object, or permissions.allow present and not an array; or, for
     allow-store, the file holds one value that is not an object, its type named; or, for
     enable and prune-hooks, the file holds no value, two or more, or one that is not an object
     or null; or, for
     enable --share, extraKnownMarketplaces present and not an object). Nothing is
     written; repair it by hand
  $EX_SHARE  enable --share only: the known marketplace gives no address a teammate can use.
     Nothing is written, not the enabledPlugins key either. One stderr line, which starts with
     the word for its reason:
       unreadable   the known marketplaces file is absent or cannot be read
       malformed    the file is not one JSON object
       unlisted     the file has no entry for the marketplace
       local        the entry's source is a directory or a file: a local folder gives a
                    teammate no address
       unsupported  the entry's source kind is anything other than github, git, directory
                    or file, or holds a control character (inspect then prints unknown)
       incomplete   repo (github) or url (git) is missing, not a string, or empty
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }

# ── Arguments ────────────────────────────────────────────────────────────────────────────
subcommand=""
settings=""
settings_given=""
user_settings=""
plugin_root=""
key=""
replace_list=""
store_root=""
store_root_given=""
check_only=""
share=""
marketplaces=""
marketplaces_given=""

need_value() {
	[ "$1" -ge 2 ] || { err "$2 needs a value"; usage >&2; exit $EX_USAGE; }
}

while [ $# -gt 0 ]; do
	case "$1" in
		--help|-h) usage; exit $EX_OK ;;
		--settings) need_value $# "--settings"; settings="$2"; settings_given=yes; shift 2 ;;
		--user-settings) user_settings=yes; shift ;;
		--plugin-root) need_value $# "--plugin-root"; plugin_root="$2"; shift 2 ;;
		--key) need_value $# "--key"; key="$2"; shift 2 ;;
		--replace)
			need_value $# "--replace"
			replace_list="$replace_list$2
"
			shift 2
			;;
		--store-root)
			need_value $# "--store-root"
			store_root="$2"; store_root_given=yes; shift 2
			;;
		--check) check_only=yes; shift ;;
		--share) share=yes; shift ;;
		--marketplaces)
			need_value $# "--marketplaces"
			marketplaces="$2"; marketplaces_given=yes; shift 2
			;;
		--) shift ;;
		-*) err "unknown option: $1"; usage >&2; exit $EX_USAGE ;;
		*)
			if [ -z "$subcommand" ]; then
				subcommand="$1"; shift
			else
				err "unexpected argument: $1"; usage >&2; exit $EX_USAGE
			fi
			;;
	esac
done

[ -n "$subcommand" ] || { err "missing subcommand"; usage >&2; exit $EX_USAGE; }
case "$subcommand" in
	resolve-marketplace|inspect|enable|prune-hooks|allow-store) ;;
	*) err "unknown subcommand: $subcommand"; usage >&2; exit $EX_USAGE ;;
esac

[ -z "$check_only" ] || [ "$subcommand" = "allow-store" ] || { err "--check applies to allow-store only"; exit $EX_USAGE; }
[ -z "$share" ] || [ "$subcommand" = "enable" ] || { err "--share applies to enable only"; exit $EX_USAGE; }
[ -z "$marketplaces_given" ] || [ "$subcommand" = "inspect" ] || [ -n "$share" ] ||
	{ err "--marketplaces applies to enable --share and inspect only"; exit $EX_USAGE; }
config_dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
if [ -z "$marketplaces_given" ]; then
	if [ -n "${CLAUDE_CODE_PLUGIN_CACHE_DIR:-}" ]; then
		marketplaces="$CLAUDE_CODE_PLUGIN_CACHE_DIR/known_marketplaces.json"
	else
		marketplaces="$config_dir/plugins/known_marketplaces.json"
	fi
fi
if [ -n "$user_settings" ]; then
	case "$subcommand" in
		inspect|allow-store) ;;
		*) err "--user-settings applies to inspect and allow-store only"; exit $EX_USAGE ;;
	esac
	[ -z "$settings_given" ] || { err "--user-settings and --settings cannot be given together"; exit $EX_USAGE; }
	[ -n "${CLAUDE_CONFIG_DIR:-}" ] || [ -n "${HOME:-}" ] ||
		{ err "--user-settings needs CLAUDE_CONFIG_DIR or HOME set and not empty"; exit $EX_USAGE; }
	settings="$config_dir/settings.json"
fi

command -v jq >/dev/null 2>&1 || { err "jq is required and was not found on PATH"; exit $EX_USAGE; }

require_settings() {
	case "$subcommand" in
		inspect|allow-store) rs_alt=" or --user-settings" ;;
		*) rs_alt="" ;;
	esac
	[ -n "$settings" ] || { err "$subcommand requires --settings <path>$rs_alt"; usage >&2; exit $EX_USAGE; }
}

# ── Shared helpers ───────────────────────────────────────────────────────────────────────

# Never named TMP: an exported TMP is the user's folder, and the exit trap deletes work_tmp.
work_tmp=""
ws_tmp=""
cleanup() {
	[ -z "$work_tmp" ] || rm -rf "$work_tmp"
	[ -z "$ws_tmp" ] || rm -f "$ws_tmp"
}
trap cleanup EXIT
trap 'exit $EX_USAGE' HUP INT TERM

# make_work_tmp -> work_tmp, a private temp folder the exit trap removes.
make_work_tmp() {
	work_tmp=$(mktemp -d "${TMPDIR:-/tmp}/settings-surgery.XXXXXX") \
		|| { work_tmp=""; err "cannot create a temp dir"; exit $EX_USAGE; }
}

# Kept out of settings_state: inspect is report-only and reads such a path as absent (exit 5).
refuse_not_regular() {
	if [ -e "$1" ] && [ ! -f "$1" ]; then
		err "settings is not a regular file: $1"
		exit $EX_USAGE
	fi
}

# settings_state <path> -> SETTINGS_STATE = absent | bad | ok, JQ_ERROR set when bad.
SETTINGS_STATE=""
JQ_ERROR=""
settings_state() {
	if [ ! -f "$1" ]; then
		SETTINGS_STATE="absent"
		return 0
	fi
	JQ_ERROR=$(jq empty "$1" 2>&1)
	if [ $? -ne 0 ]; then
		SETTINGS_STATE="bad"
	else
		SETTINGS_STATE="ok"
	fi
}

refuse_unparseable() {
	err "settings is not valid JSON: $settings"
	err "  jq: $JQ_ERROR"
	err "  nothing was written — repair the file by hand and re-run"
	exit $EX_PARSE
}

# refuse_bad_top <verb> — exit 6 unless --settings holds exactly one JSON value, an object or null.
# `jq empty` passes an empty file and a file of several values, so settings_state lets both by.
refuse_bad_top() {
	rbt_n=$(jq -n 'reduce inputs as $v (0; . + 1)' "$settings")
	if [ "$rbt_n" != "1" ]; then
		err "cannot $1: $settings holds $rbt_n JSON values, not one object"
	else
		rbt_type=$(jq -r type "$settings")
		case "$rbt_type" in object | null) return 0 ;; esac
		err "cannot $1: $settings is of type $rbt_type, not an object"
	fi
	err "  nothing was written — repair it by hand and re-run"
	exit $EX_SHAPE
}

# settings_target <path> -> TARGET, the file at the end of <path>'s symbolic links, and VIA, the
# words naming <path> when it is a link. More than 40 links, or a loop, is exit 1.
settings_target() {
	TARGET=$1
	st_hops=0
	while [ -L "$TARGET" ]; do
		st_hops=$((st_hops + 1))
		[ "$st_hops" -le 40 ] || { err "settings passes more than 40 symbolic links, or a loop: $1"; exit $EX_USAGE; }
		st_link=$(readlink "$TARGET") || { err "cannot read the symbolic link: $TARGET"; exit $EX_USAGE; }
		case "$st_link" in
			/*) TARGET=$st_link ;;
			*) TARGET=$(dirname "$TARGET")/$st_link ;;
		esac
	done
	VIA=""
	[ "$TARGET" = "$1" ] || VIA=" (the target of $1)"
}

# write_settings <path> <command…> — the command's stdout replaces the file at the end of <path>'s
# links, so a link stays a link; the temp file starts as a cp -p copy so the file keeps its mode.
write_settings() {
	settings_target "$1"
	shift
	if [ -e "$TARGET" ]; then
		[ -f "$TARGET" ] || { err "settings is not a regular file: $TARGET$VIA"; exit $EX_USAGE; }
		[ -w "$TARGET" ] || { err "settings is not writable: $TARGET$VIA"; exit $EX_USAGE; }
	elif [ -n "$VIA" ] && [ ! -d "$(dirname "$TARGET")" ]; then
		err "the directory of the link's target does not exist: $TARGET$VIA"
		exit $EX_USAGE
	fi
	ws_dir=$(dirname "$TARGET")
	mkdir -p "$ws_dir" || { err "cannot create directory: $ws_dir"; exit $EX_USAGE; }
	[ -w "$ws_dir" ] || { err "cannot write in the folder of: $TARGET$VIA"; exit $EX_USAGE; }
	ws_tmp="$ws_dir/.settings-surgery.$$.json"
	{ [ ! -e "$ws_tmp" ] && [ ! -L "$ws_tmp" ] && (set -C; : >"$ws_tmp") 2>/dev/null; } || { ws_tmp=""; err "cannot create the temp file for: $TARGET$VIA"; exit $EX_USAGE; }
	if [ -f "$TARGET" ] && ! cp -p "$TARGET" "$ws_tmp" 2>/dev/null; then
		err "cannot write the temp file for: $TARGET$VIA"
		exit $EX_USAGE
	fi
	"$@" >"$ws_tmp" || { err "cannot write the temp file for: $TARGET$VIA"; exit $EX_USAGE; }
	mv "$ws_tmp" "$TARGET" || { err "cannot replace: $TARGET$VIA"; exit $EX_USAGE; }
	ws_tmp=""
}

# resolve_marketplace <plugin-root> -> MP_NAME / MP_SOURCE. 0 resolved, 1 unresolved, 2 bad dir.
MP_NAME=""
MP_SOURCE=""
resolve_marketplace() {
	MP_NAME=""
	MP_SOURCE=""
	mr_root=$(cd "$1" 2>/dev/null && pwd)
	if [ -z "$mr_root" ]; then
		err "--plugin-root is not a directory: $1"
		return 2
	fi

	# Lookup 1: the segment directly after `plugins/cache/`. Keyed off the segment and never off a
	# count of levels — what sits below it has already changed between Claude Code versions.
	case "$mr_root" in
		*/plugins/cache/*)
			mr_rest=${mr_root#*/plugins/cache/}
			mr_seg=${mr_rest%%/*}
			if [ -n "$mr_seg" ]; then
				MP_NAME="$mr_seg"
				MP_SOURCE="the path segment after plugins/cache/ in $mr_root"
				return 0
			fi
			;;
	esac

	# Lookup 2: the enclosing marketplace manifest — authoritative when this plugin is run from a
	# checkout of its own repo, absent in an installed copy, which is why it follows the path check.
	mr_up=$(cd "$mr_root/../.." 2>/dev/null && pwd)
	if [ -n "$mr_up" ] && [ -f "$mr_up/.claude-plugin/marketplace.json" ]; then
		mr_manifest="$mr_up/.claude-plugin/marketplace.json"
		mr_name=$(jq -r '.name // empty' "$mr_manifest" 2>/dev/null)
		if [ -n "$mr_name" ]; then
			MP_NAME="$mr_name"
			MP_SOURCE="the enclosing marketplace manifest $mr_manifest"
			return 0
		fi
		err "marketplace manifest has no readable \`name\`: $mr_manifest"
	fi
	return 1
}

# hook_commands <settings> <ours|suspect> — one matching command per line, in document order. One
# walker for both classes, so the two can never disagree about WHICH entries they looked at.
hook_commands() {
	jq -r --arg n1 "$HOOK_NEEDLE_TOKEN" --arg n2 "$HOOK_NEEDLE_PATH" --arg want "$2" "$JQ_OWNS_DEF"'
		(.hooks // {})
		| (if type == "object" then to_entries[] else empty end)
		| .value
		| (if type == "array" then .[] else empty end)
		| (if type == "object" then (.hooks // []) else [] end)
		| (if type == "array" then .[] else empty end)
		| (if type == "object" then (.command // "") else "" end)
		| select(if $want == "suspect" then cmd_is_suspect($n1; $n2) else cmd_is_ours($n1; $n2) end)
	' "$1"
}

count_lines() {
	if [ -z "$1" ]; then
		printf '0\n'
	else
		printf '%s\n' "$1" | wc -l | tr -d ' '
	fi
}

# known_source <marketplaces-file> <marketplace> -> KS_KIND, the entry's source kind when it is a
# non-empty string; KS_SOURCE, the compact source object a teammate can use; on failure KS_WHY, the
# reason word of --help's exit-7 table, and KS_MSG; KS_STRIPPED=yes when credentials were cut from
# an http(s) url. Returns 0 only when KS_SOURCE is set.
known_source() {
	KS_KIND=""
	KS_SOURCE=""
	KS_STRIPPED=""
	KS_WHY=""
	KS_MSG=""
	if [ ! -f "$1" ] || [ ! -r "$1" ]; then
		KS_WHY=unreadable
		KS_MSG="the known marketplaces file is absent or cannot be read: $1"
		return 1
	fi
	ks_n=$(jq -n 'reduce inputs as $v (0; . + 1)' "$1" 2>/dev/null) || ks_n=""
	if [ "$ks_n" != "1" ] || [ "$(jq -r type "$1")" != "object" ]; then
		KS_WHY=malformed
		KS_MSG="the known marketplaces file is not one JSON object: $1"
		return 1
	fi
	if [ "$(jq -r --arg m "$2" 'has($m)' "$1")" != "true" ]; then
		KS_WHY=unlisted
		KS_MSG="the known marketplaces file has no entry for $2: $1"
		return 1
	fi
	KS_KIND=$(jq -r --arg m "$2" '.[$m]
		| if type == "object" and (.source | type) == "object" and (.source.source | type) == "string"
		  then .source.source else "" end' "$1")
	# A kind holding a control character is not a kind; its value is never printed.
	ks_clean=$(printf '%s' "$KS_KIND" | LC_ALL=C tr -d '[:cntrl:]')
	if [ "$ks_clean" != "$KS_KIND" ]; then
		KS_KIND=""
		KS_WHY=unsupported
		KS_MSG="the known marketplace $2 has a source kind holding a control character; only github and git can be shared"
		return 1
	fi
	case "$KS_KIND" in
		github) ks_field=repo ;;
		git) ks_field=url ;;
		directory|file)
			KS_WHY=local
			KS_MSG="the known marketplace $2 is a $KS_KIND source: a local folder gives a teammate no address"
			return 1
			;;
		*)
			KS_WHY=unsupported
			KS_MSG="the known marketplace $2 has the source kind '$KS_KIND'; only github and git can be shared"
			return 1
			;;
	esac
	KS_SOURCE=$(jq -c --arg m "$2" --arg f "$ks_field" '.[$m].source
		| if (.[$f] | type) == "string" and .[$f] != ""
		  then {source: .source,
			($f): (if $f == "url" then .[$f] | sub("^(?<s>https?://)[^/?#]*@"; "\(.s)"; "i") else .[$f] end)}
			+ (if (.ref | type) == "string" and .ref != "" then {ref: .ref} else {} end)
		  else empty end' "$1")
	if [ -z "$KS_SOURCE" ]; then
		KS_WHY=incomplete
		KS_MSG="the known marketplace $2 is a $KS_KIND source whose $ks_field is missing, not a string, or empty"
		return 1
	fi
	if [ "$ks_field" = url ] &&
		[ "$(jq -r --arg m "$2" '.[$m].source.url' "$1")" != "$(printf '%s' "$KS_SOURCE" | jq -r .url)" ]; then
		KS_STRIPPED=yes
	fi
	return 0
}

# ekm_shape_ok <settings-file> -> EKM_TYPE; 0 when extraKnownMarketplaces is an object or absent
# (null), the two shapes enable --share can merge into.
EKM_TYPE=""
ekm_shape_ok() {
	EKM_TYPE=$(jq -r '.extraKnownMarketplaces | type' "$1")
	[ "$EKM_TYPE" = "object" ] || [ "$EKM_TYPE" = "null" ]
}

# share_state_of <marketplace> <source-json>, settings on stdin -> added | present | kept: what
# enable --share does with extraKnownMarketplaces.<marketplace>, given known_source's KS_SOURCE.
share_state_of() {
	jq -r --arg m "$1" --argjson s "$2" '
		(.extraKnownMarketplaces // {}) as $e
		| if ($e | has($m)) | not then "added"
		  elif ($e[$m] | type) == "object" and $e[$m].source == $s then "present"
		  else "kept" end'
}

# ── resolve-marketplace ──────────────────────────────────────────────────────────────────
if [ "$subcommand" = "resolve-marketplace" ]; then
	[ -n "$plugin_root" ] || {
		err "resolve-marketplace requires --plugin-root <dir>"; usage >&2; exit $EX_USAGE; }
	resolve_marketplace "$plugin_root"
	rc=$?
	[ "$rc" -eq 2 ] && exit $EX_USAGE
	if [ "$rc" -ne 0 ]; then
		err "neither non-interactive lookup resolved a marketplace name"
		err "  no 'plugins/cache/<marketplace>/' segment in: $plugin_root"
		err "  no readable .name in: <plugin-root>/../../.claude-plugin/marketplace.json"
		err "  ask the user, offering pdex as the default"
		exit $EX_UNRESOLVED
	fi
	printf '%s\n' "$MP_NAME"
	err "resolved from $MP_SOURCE"
	exit $EX_OK
fi

# ── inspect ──────────────────────────────────────────────────────────────────────────────
if [ "$subcommand" = "inspect" ]; then
	require_settings
	printf 'settings: %s\n' "$settings"

	settings_state "$settings"
	if [ "$SETTINGS_STATE" = "bad" ]; then
		printf 'settings_present: yes\n'
		printf 'settings_parses: no\n'
		printf 'jq: %s\n' "$JQ_ERROR"
		err "nothing was classified past the parse failure — that is itself the finding"
		exit $EX_PARSE
	fi
	if [ "$SETTINGS_STATE" = "absent" ]; then
		printf 'settings_present: no\n'
	else
		printf 'settings_present: yes\n'
		printf 'settings_parses: yes\n'
	fi

	prefix="$PLUGIN_NAME@"
	printf 'enabled_prefix: %s\n' "$prefix"

	shape_bad=""
	enabled_keys=""
	enabled_key_names=""
	if [ "$SETTINGS_STATE" = "ok" ]; then
		ep_type=$(jq -r '.enabledPlugins | type' "$settings")
		if [ "$ep_type" != "object" ] && [ "$ep_type" != "null" ]; then
			shape_bad="enabledPlugins is a $ep_type, not an object"
		else
			# TWO EXTRACTIONS, ON PURPOSE. `enabled_keys` is the human-readable report line and
			# nothing else reads it back; `enabled_key_names` is the machine channel every decision
			# below is made on. Recovering the key by cutting the report line apart worked until a
			# VALUE contained the separator — `"x = y"` moved the cut and made a live key read as
			# `pdex@acme = x`, then reported it dead against the install it names.
			enabled_keys=$(jq -r --arg p "$prefix" '
				(.enabledPlugins // {}) | to_entries[]
				| select(.key | startswith($p)) | "\(.key) = \(.value)"' "$settings")
			enabled_key_names=$(jq -r --arg p "$prefix" '
				(.enabledPlugins // {}) | to_entries[]
				| select(.key | startswith($p)) | .key' "$settings")
		fi
	fi
	key_count=$(count_lines "$enabled_key_names")
	if [ -n "$shape_bad" ]; then
		printf 'enabled_keys: unknown (%s)\n' "$shape_bad"
		key_count="unknown"
	else
		printf 'enabled_keys: %s\n' "$key_count"
		if [ -n "$enabled_keys" ]; then
			printf '%s\n' "$enabled_keys" | while IFS= read -r line; do
				[ -n "$line" ] && printf 'enabled_key: %s\n' "$line"
			done
		fi
	fi

	if [ -n "$plugin_root" ]; then
		resolve_marketplace "$plugin_root"
		rc=$?
		[ "$rc" -eq 2 ] && exit $EX_USAGE
		if [ "$rc" -eq 0 ]; then
			printf 'resolved_marketplace: %s\n' "$MP_NAME"
			printf 'resolved_from: %s\n' "$MP_SOURCE"
			if known_source "$marketplaces" "$MP_NAME"; then ks_ok=yes; else ks_ok=""; fi
			printf 'marketplace_source: %s\n' "${KS_KIND:-unknown}"
			# The order of enable --share: the shape of extraKnownMarketplaces, then the address.
			download_ref=none
			if [ "$SETTINGS_STATE" = "absent" ]; then
				[ -n "$ks_ok" ] && download_ref=$(printf '{}\n' | share_state_of "$MP_NAME" "$KS_SOURCE")
			elif [ "$(jq -n 'reduce inputs as $v (0; . + 1)' "$settings" 2>/dev/null)" = "1" ] &&
				case "$(jq -r type "$settings" 2>/dev/null)" in object | null) true ;; *) false ;; esac; then
				if ! ekm_shape_ok "$settings"; then
					download_ref=kept
				elif [ -n "$ks_ok" ]; then
					download_ref=$(share_state_of "$MP_NAME" "$KS_SOURCE" <"$settings")
				fi
			fi
			case "$download_ref" in
				added) printf 'download_reference: absent\n' ;;
				present) printf 'download_reference: present\n' ;;
				kept) printf 'download_reference: differs\n' ;;
				*) printf 'download_reference: none\n' ;;
			esac
		else
			printf 'resolved_marketplace: (unresolved)\n'
			printf 'marketplace_source: unknown\n'
			printf 'download_reference: none\n'
		fi
	else
		printf 'resolved_marketplace: (not requested — no --plugin-root)\n'
	fi

	if [ "$key_count" != "1" ]; then
		printf 'dead_key: unknown (%s prefix-matched key(s), needs exactly one)\n' "$key_count"
	elif [ -z "$MP_NAME" ]; then
		printf 'dead_key: unknown (marketplace name not resolvable — never guess)\n'
	else
		# The key, whole, off the machine channel — never cut out of the report line. A marketplace
		# name may contain spaces (a fork checked out as `my fork`) and a value may contain the
		# report line's own separator; neither can reach this comparison now.
		recorded_mkt=${enabled_key_names#*@}
		if [ "$recorded_mkt" = "$MP_NAME" ]; then
			printf 'dead_key: no (recorded %s, resolved %s)\n' "$recorded_mkt" "$MP_NAME"
		else
			printf 'dead_key: yes (recorded %s, resolved %s)\n' "$recorded_mkt" "$MP_NAME"
		fi
	fi

	if [ "$SETTINGS_STATE" = "ok" ]; then
		hooks_type=$(jq -r '.hooks | type' "$settings")
		if [ "$hooks_type" != "object" ] && [ "$hooks_type" != "null" ]; then
			printf 'plugin_hook_entries: unknown (hooks is a %s, not an object)\n' "$hooks_type"
			printf 'plugin_hook_suspects: unknown (hooks is a %s, not an object)\n' "$hooks_type"
			shape_bad="${shape_bad:+$shape_bad; }hooks is a $hooks_type, not an object"
		else
			hook_cmds=$(hook_commands "$settings" ours)
			printf 'plugin_hook_entries: %s\n' "$(count_lines "$hook_cmds")"
			if [ -n "$hook_cmds" ]; then
				printf '%s\n' "$hook_cmds" | while IFS= read -r line; do
					[ -n "$line" ] && printf 'plugin_hook_command: %s\n' "$line"
				done
			fi
			# Reported, never removed: a command carrying this plugin's path without the `/`
			# boundary is either a stranger's plugin whose name ends in ours or a spelling no
			# version wrote. Naming it is the whole remedy — the caller decides by hand.
			suspect_cmds=$(hook_commands "$settings" suspect)
			printf 'plugin_hook_suspects: %s\n' "$(count_lines "$suspect_cmds")"
			if [ -n "$suspect_cmds" ]; then
				printf '%s\n' "$suspect_cmds" | while IFS= read -r line; do
					[ -n "$line" ] && printf 'plugin_hook_suspect: %s\n' "$line"
				done
			fi
		fi
	else
		printf 'plugin_hook_entries: 0\n'
		printf 'plugin_hook_suspects: 0\n'
	fi

	if [ -n "$shape_bad" ]; then
		err "settings parses but is unusable: $shape_bad"
		exit $EX_SHAPE
	fi
	[ "$SETTINGS_STATE" = "absent" ] && exit $EX_ABSENT
	exit $EX_OK
fi

# ── enable ───────────────────────────────────────────────────────────────────────────────
if [ "$subcommand" = "enable" ]; then
	require_settings
	[ -n "$key" ] || { err "enable requires --key <plugin>@<marketplace>"; usage >&2; exit $EX_USAGE; }

	# A control character (a line break included) is not part of a name: it would split a
	# one-line message into two.
	key_clean=$(printf '%s' "$key" | LC_ALL=C tr -d '[:cntrl:]')
	if [ "$key_clean" != "$key" ]; then
		err "--key must be exactly <plugin>@<marketplace>, with no control character"
		exit $EX_USAGE
	fi

	key_plugin=${key%%@*}
	key_mkt=${key#*@}
	case "$key" in *@*) ;; *) key_mkt="" ;; esac
	case "$key_mkt" in *@*) key_mkt="" ;; esac
	if [ -z "$key_plugin" ] || [ -z "$key_mkt" ]; then
		err "--key must be exactly <plugin>@<marketplace>: $key"
		exit $EX_USAGE
	fi
	prefix="$key_plugin@"

	refuse_not_regular "$settings"
	settings_state "$settings"
	[ "$SETTINGS_STATE" = "bad" ] && refuse_unparseable

	if [ "$SETTINGS_STATE" = "ok" ]; then
		refuse_bad_top merge
		cur="$settings"
	else
		make_work_tmp
		cur="$work_tmp/empty.json"
		printf '{}\n' >"$cur"
	fi

	ep_type=$(jq -r '.enabledPlugins | type' "$cur")
	if [ "$ep_type" != "object" ] && [ "$ep_type" != "null" ]; then
		err "cannot merge: .enabledPlugins in $settings is a $ep_type, not an object"
		err "  nothing was written — repair it by hand and re-run"
		exit $EX_SHAPE
	fi

	existing=$(jq -r --arg p "$prefix" \
		'(.enabledPlugins // {}) | keys[] | select(startswith($p))' "$cur")

	# Every --replace must name a key that is actually there and actually ours to drop.
	drop_count=0
	while IFS= read -r r; do
		[ -n "$r" ] || continue
		if [ "$r" = "$key" ]; then
			err "--replace names the key being written: $r"
			exit $EX_USAGE
		fi
		if ! printf '%s\n' "$existing" | grep -qxF "$r"; then
			err "--replace names no existing '${prefix}…' entry in $settings: $r"
			err "  nothing was written — run 'inspect' to see the keys that are there"
			exit $EX_USAGE
		fi
		drop_count=$((drop_count + 1))
	done <<EOF
$replace_list
EOF

	# What the prefix-matched set looks like AFTER this write. More than one means the prose owes
	# the user a question it hasn't asked yet.
	remaining=""
	remaining_count=0
	while IFS= read -r e; do
		[ -n "$e" ] || continue
		printf '%s\n' "$replace_list" | grep -qxF "$e" && continue
		[ "$e" = "$key" ] && continue
		remaining="$remaining$e
"
		remaining_count=$((remaining_count + 1))
	done <<EOF
$existing
EOF
	remaining="$remaining$key
"
	remaining_count=$((remaining_count + 1))
	if [ "$remaining_count" -gt 1 ]; then
		err "$remaining_count '${prefix}…' entries would remain — the plugin would be enabled twice"
		printf '%s' "$remaining" | while IFS= read -r line; do
			[ -n "$line" ] && err "  $line"
		done
		err "  nothing was written — ask which to keep, then re-run with --replace for each dropped key"
		exit $EX_AMBIGUOUS
	fi

	# ONLY a boolean true short-circuits. `| tostring == "true"` also matched the STRING "true" — a
	# hand-edit Claude Code does not read as enabled — so the one write that would have repaired it
	# was skipped and the report said "already enabled" about a plugin that is not. Any other value
	# (string, number, false, null, absent) falls through to the merge below, which sets boolean
	# true: enabling is what this subcommand is for.
	share_state=""
	share_add=false
	KS_STRIPPED=""
	if [ -n "$share" ]; then
		if ! ekm_shape_ok "$cur"; then
			err "cannot merge: .extraKnownMarketplaces in $settings is a $EKM_TYPE, not an object"
			err "  nothing was written — repair it by hand and re-run"
			exit $EX_SHAPE
		fi
		if ! known_source "$marketplaces" "$key_mkt"; then
			printf '%s: %s\n' "$KS_WHY" "$KS_MSG" >&2
			exit $EX_SHARE
		fi
		share_state=$(share_state_of "$key_mkt" "$KS_SOURCE" <"$cur")
		[ "$share_state" = "added" ] && share_add=true
	fi
	print_share() {
		case "$share_state" in
			added|present) printf 'share: %s\n' "$share_state" ;;
			kept) printf 'share: kept (differs from the known source)\n' ;;
		esac
		[ -z "$KS_STRIPPED" ] || [ "$share_state" != added ] || printf 'credentials left out of the shared address\n'
	}

	already=$(jq -r --arg k "$key" '(.enabledPlugins // {})[$k] == true' "$cur")
	if [ "$already" = "true" ] && [ "$drop_count" -eq 0 ] && [ "$share_add" = "false" ]; then
		printf 'key: %s\n' "$key"
		print_share
		printf 'settings: %s unchanged (already enabled)\n' "$settings"
		exit $EX_OK
	fi

	drops_json=$(printf '%s' "$replace_list" | jq -R -s 'split("\n") | map(select(length > 0))')
	write_settings "$settings" jq --arg k "$key" --argjson drops "$drops_json" \
		--arg m "$key_mkt" --argjson add "$share_add" --argjson s "${KS_SOURCE:-null}" '
		.enabledPlugins = (
			(.enabledPlugins // {})
			| reduce ($drops[]) as $d (.; del(.[$d]))
			| .[$k] = true
		)
		| if $add then .extraKnownMarketplaces = ((.extraKnownMarketplaces // {}) | .[$m] = {source: $s})
		  else . end' "$cur"

	printf 'key: %s\n' "$key"
	printf '%s' "$replace_list" | while IFS= read -r line; do
		[ -n "$line" ] && printf 'removed: %s\n' "$line"
	done
	print_share
	if [ "$SETTINGS_STATE" = "absent" ]; then
		printf 'settings: %s written (created)\n' "$settings"
	else
		printf 'settings: %s written (updated)\n' "$settings"
	fi
	exit $EX_OK
fi

# ── prune-hooks ──────────────────────────────────────────────────────────────────────────
if [ "$subcommand" = "prune-hooks" ]; then
	require_settings
	refuse_not_regular "$settings"
	settings_state "$settings"
	[ "$SETTINGS_STATE" = "bad" ] && refuse_unparseable
	if [ "$SETTINGS_STATE" = "absent" ]; then
		printf 'removed: 0\n'
		printf 'settings: %s unchanged (absent)\n' "$settings"
		exit $EX_OK
	fi
	refuse_bad_top prune

	hooks_type=$(jq -r '.hooks | type' "$settings")
	if [ "$hooks_type" != "object" ] && [ "$hooks_type" != "null" ]; then
		err "cannot prune: .hooks in $settings is a $hooks_type, not an object"
		err "  nothing was written — repair it by hand and re-run"
		exit $EX_SHAPE
	fi

	hook_cmds=$(hook_commands "$settings" ours)
	removed=$(count_lines "$hook_cmds")
	suspect_cmds=$(hook_commands "$settings" suspect)
	suspects=$(count_lines "$suspect_cmds")
	if [ "$removed" -eq 0 ]; then
		printf 'removed: 0\n'
		[ "$suspects" -gt 0 ] && printf 'suspects_left: %s\n' "$suspects"
		printf 'settings: %s unchanged (nothing owned by this plugin)\n' "$settings"
		exit $EX_OK
	fi

	# Cascade: a matcher is dropped only when it HAD hooks and has none left, and an event array
	# only when it HAD matchers and has none left — so a structure the user left empty on purpose
	# is never collected as a side effect of this pass.
	write_settings "$settings" jq --arg n1 "$HOOK_NEEDLE_TOKEN" --arg n2 "$HOOK_NEEDLE_PATH" "$JQ_OWNS_DEF"'
		def is_ours:
			(if type == "object" then (.command // "") else "" end)
			| cmd_is_ours($n1; $n2);
		def pruned_matcher:
			if type == "object" and ((.hooks | type) == "array")
			then (.hooks | length) as $before
				| (.hooks | map(select(is_ours | not))) as $kept
				| if ($kept | length) == 0 and $before > 0 then empty else (.hooks = $kept) end
			else . end;
		.hooks = (
			(.hooks // {}) | to_entries
			| map(
				if (.value | type) == "array"
				then (.value | length) as $before
					| (.value | map(pruned_matcher)) as $kept
					| if ($kept | length) == 0 and $before > 0 then empty else (.value = $kept) end
				else . end)
			| from_entries)
		| if (.hooks | length) == 0 then del(.hooks) else . end
	' "$settings"

	printf 'removed: %s\n' "$removed"
	printf '%s\n' "$hook_cmds" | while IFS= read -r line; do
		[ -n "$line" ] && printf 'removed_command: %s\n' "$line"
	done
	[ "$suspects" -gt 0 ] && printf 'suspects_left: %s\n' "$suspects"
	if jq -e 'has("hooks")' "$settings" >/dev/null; then
		printf 'hooks_key: kept\n'
	else
		printf 'hooks_key: deleted (it ended up empty)\n'
	fi
	printf 'settings: %s written (updated)\n' "$settings"
	exit $EX_OK
fi

# ── allow-store ──────────────────────────────────────────────────────────────────────────
if [ "$subcommand" = "allow-store" ]; then
	require_settings
	refuse() { err "$1"; exit $EX_USAGE; }
	[ -n "$store_root_given" ] || refuse "allow-store requires --store-root <dir>"
	[ -n "$store_root" ] || refuse "--store-root is empty"
	# Bytes 1-31 and 127 are tested in the C locale so the answer does not follow the shell's locale.
	( LC_ALL=C; case "$store_root" in *[[:cntrl:]]*) exit 1 ;; esac ) ||
		refuse "--store-root holds a control character"
	[ "$(jq -rn --arg r "$store_root" '$r')" = "$store_root" ] ||
		refuse "--store-root is not valid UTF-8: a rule built from this path would not name this folder"
	# The byte test above sees no C1 control (U+0080 to U+009F), which UTF-8 writes as two bytes.
	[ "$(jq -rn --arg r "$store_root" '$r | test("\\p{Cc}")')" = "false" ] ||
		refuse "--store-root holds a control character"
	root=$store_root
	while [ "$root" != "${root%/}" ]; do root=${root%/}; done
	[ -n "$root" ] || refuse "--store-root is the file system root: $store_root"
	case "$root" in
		/*) ;;
		*) refuse "--store-root must start with /: $store_root" ;;
	esac
	# Inside a rule these characters are rule or glob syntax, not path text.
	for c in '(' ')' '*' '?' '[' ']' '{' '}'; do
		case "$root" in
			*"$c"*) refuse "--store-root holds '$c': a rule built from this path would not mean this folder: $store_root" ;;
		esac
	done
	edit_rule="Edit(/$root/**)"
	read_rule="Read(/$root/**)"

	settings_target "$settings"
	target=$TARGET
	via=$VIA
	if [ -e "$target" ]; then
		[ -f "$target" ] || refuse "settings is not a regular file: $target$via"
		[ -r "$target" ] || refuse "settings is not readable: $target$via"
		[ -n "$check_only" ] || [ -w "$target" ] || refuse "settings is not writable: $target$via"
		n_values=$(jq -n 'reduce inputs as $v (0; . + 1)' "$target" 2>&1)
		if [ $? -ne 0 ]; then
			n_values=$(printf '%s' "$n_values" | tr '\n' ' ')
			case "$n_values" in jq:*) ;; *) n_values="jq: $n_values" ;; esac
			err "settings is not one JSON value: $target$via; $n_values"
			exit $EX_PARSE
		fi
		if [ "$n_values" != "1" ]; then
			err "settings is not one JSON value, it holds $n_values: $target$via"
			exit $EX_PARSE
		fi
		top_type=$(jq -r type "$target")
		if [ "$top_type" != "object" ]; then
			err "settings is of type $top_type, not an object: $target$via"
			exit $EX_SHAPE
		fi
		present=yes
	else
		present=""
	fi
	if [ -z "$present" ]; then
		if [ -n "$check_only" ]; then
			printf 'settings: %s\n' "$settings"
			printf 'settings_present: no\n'
			printf 'edit_rule: absent\n'
			printf 'read_rule: absent\n'
			exit $EX_OK
		fi
		make_work_tmp
		cur="$work_tmp/empty.json"
		printf '{}\n' >"$cur"
	else
		cur="$target"
	fi

	perm_type=$(jq -r '.permissions | type' "$cur")
	if [ "$perm_type" != "object" ] && [ "$perm_type" != "null" ]; then
		err "cannot merge: .permissions in $settings is a $perm_type, not an object"
		err "  nothing was written — repair it by hand and re-run"
		exit $EX_SHAPE
	fi
	allow_type=$(jq -r '.permissions.allow | type' "$cur")
	if [ "$allow_type" != "array" ] && [ "$allow_type" != "null" ]; then
		err "cannot merge: .permissions.allow in $settings is a $allow_type, not an array"
		err "  nothing was written — repair it by hand and re-run"
		exit $EX_SHAPE
	fi

	has_rule() {
		jq -r --arg r "$1" '(.permissions.allow // []) | map(select(. == $r)) | length > 0' "$cur"
	}
	edit_has=$(has_rule "$edit_rule")
	read_has=$(has_rule "$read_rule")

	if [ -n "$check_only" ]; then
		printf 'settings: %s\n' "$settings"
		printf 'settings_present: yes\n'
		[ "$edit_has" = "true" ] && printf 'edit_rule: present\n' || printf 'edit_rule: absent\n'
		[ "$read_has" = "true" ] && printf 'read_rule: present\n' || printf 'read_rule: absent\n'
		exit $EX_OK
	fi

	if [ "$edit_has" != "true" ] || [ "$read_has" != "true" ]; then
		write_settings "$settings" jq --arg e "$edit_rule" --arg r "$read_rule" \
			--arg eh "$edit_has" --arg rh "$read_has" '
			.permissions = (
				(.permissions // {})
				| .allow = ((.allow // [])
					+ [(if $eh == "true" then empty else $e end),
					   (if $rh == "true" then empty else $r end)])
			)' "$cur"
	fi

	printf 'settings: %s\n' "$settings"
	[ "$edit_has" = "true" ] && printf 'edit_rule: present\n' || printf 'edit_rule: added\n'
	[ "$read_has" = "true" ] && printf 'read_rule: present\n' || printf 'read_rule: added\n'
	exit $EX_OK
fi

err "unreachable: subcommand $subcommand"
exit $EX_USAGE
