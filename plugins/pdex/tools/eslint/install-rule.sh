#!/bin/sh
# install-rule.sh — copies the agentic comment rule into a project without its comments and prints
# the lines that load it from a flat config. Edits no lint config. `--help` is the contract.
#
# POSIX sh; jq through the config lookup. Invocable as `sh install-rule.sh …`, so it does not
# depend on the executable bit.

PROG=${0##*/}
case $0 in
	*/*) HERE=${0%/*} ;;
	*) HERE=. ;;
esac
RULE="$HERE/agentic-comments.mjs"
LOOKUP="$HERE/../../skills/init/scripts/resolve-config.sh"
FILTER="$HERE/../../skills/init/scripts/comments.jq"
DEFAULT_DEST=eslint/agentic-comments.mjs
# why: ESLint's own lookup order, so the file named is the one ESLint loads
ESLINT_CONFIGS="eslint.config.js eslint.config.mjs eslint.config.cjs eslint.config.ts eslint.config.mts eslint.config.cts"

# ── Exit codes ───────────────────────────────────────────────────────────────────────────
EX_OK=0
EX_USAGE=2
EX_WRITE=3
EX_LOOKUP=4

usage() {
	cat <<EOF
Usage:
  $PROG --project-root <dir> [--dest <path>]
  $PROG --check --project-root <dir>
  $PROG --help

Writes the plugin's ESLint rule file, tools/eslint/agentic-comments.mjs, into the project with every
comment line removed, and prints the lines that load it from a flat config. Run it again after a
plugin update: it is the refresh too. It never edits a lint config.

  --project-root <dir>  The project.
  --dest <path>         Where the rule file goes, relative to the project root. Default:
                        $DEFAULT_DEST. Only the folder is free: the base name is
                        agentic-comments.mjs, the name --check finds. Refused: a path holding
                        a character outside A-Za-z0-9._/-, an absolute path, a path with a ..
                        segment, another base name, a folder whose physical path (symbolic
                        links resolved, from the nearest existing parent when the folder is
                        not made yet) is outside the project root's, a dest that is a symbolic
                        link or no regular file (a folder, a FIFO, a device; it is not opened),
                        and a file that is not a copy of the rule: one that does not hold the
                        rule's name, pdex-agentic-comments. Missing folders are made.
  --check               Write nothing; compare the project's copies with the copy this script
                        writes now (see --check below).

The rule file's comments are whole lines that start with //; the copy is the file without those
lines, written to a temp file in the dest's folder and moved over the dest, so a read-only copy
in a writable folder is refreshed too. The file written has the mode of the file it replaces, or
0644 when no file was there. A failed write leaves the file at the dest as it was and no temp file.

Stdout, in this order:
  rule: written <dest>      no file was there
  rule: updated <dest>      the file there differed and is replaced
  rule: unchanged <dest>    the file there is the copy already
  mode: agentic|default|invalid|none
                            the comments: line of resolve-config.sh (skills/init/scripts); none
                            for no config; invalid also when the lookup prints no comments: line
  config: <name>|none       the project root's flat config file, the first of: $ESLINT_CONFIGS
  lines:
  import agentic from './<dest>';
  { plugins: { local: agentic }, rules: { 'local/agentic-comments': ['error', { publicEntries: <globs> }] } }
                            the import for the config file and the object for its exported array;
                            <globs> is the config's comments.publicEntries as one JSON array, as
                            comments.jq (skills/init/scripts) prints it, and [] when the mode is not
                            agentic or the exit is 4

--check takes every file git ls-files prints in the project root whose base name is
agentic-comments.mjs, or, when git ls-files fails there (no git repository), $DEFAULT_DEST alone.
A copy stored under another name, or not tracked in a git repository, is not found. An entry that
is no regular file (a symbolic link, a folder) is passed over. Stdout, one line per copy, in the
order git ls-files gives:
  rule: current <path>                         its bytes are the copy this script writes now
  rule: stale <path> <its VERSION> <VERSION>   it differs; <its VERSION> is the copy's line 1
                                               stamp, const VERSION = '<x.y.z>';, or unknown
                                               without one, and <VERSION> is the plugin's
  rule: absent                                 the one line when no copy is found
A copy's stamp is the plugin version at which the written copy last changed, not the
plugin's version.

Exit | Meaning
  $EX_OK    done; for --check, each of its states
  $EX_USAGE    usage: no --project-root, an unknown or extra argument, --project-root, --dest or
       --check given twice, --project-root or --dest without a value, --dest with --check, or a
       project root that is no folder; one stderr line, no stdout
  $EX_WRITE    a refused dest, a missing rule file (for --check too), or a write that failed: the
       file at the dest is as it was; one stderr line, no stdout
  $EX_LOOKUP    the config lookup failed: it exits nonzero (an invalid comments field, or another
       field it cannot read), prints no comments: line, or comments.jq cannot be run; the rule file
       is still written, every stdout line is printed and <globs> is []; one stderr line, which
       passes on the lookup's own lines, joined by "; "
EOF
}

err() { printf '%s: %s\n' "$PROG" "$1" >&2; }
usage_error() { err "$1"; exit $EX_USAGE; }
refuse() { err "$1"; exit $EX_WRITE; }

# ── Arguments ────────────────────────────────────────────────────────────────────────────
root=""
root_given=0
dest=$DEFAULT_DEST
dest_given=0
check_only=0
while [ $# -gt 0 ]; do
	case $1 in
		--help)
			[ $# -eq 1 ] || usage_error "--help takes no other argument"
			usage
			exit $EX_OK
			;;
		--project-root)
			[ "$root_given" -eq 0 ] || usage_error "--project-root given twice"
			[ $# -ge 2 ] || usage_error "--project-root needs a value"
			root=$2
			root_given=1
			shift 2
			;;
		--dest)
			[ "$dest_given" -eq 0 ] || usage_error "--dest given twice"
			[ $# -ge 2 ] || usage_error "--dest needs a value"
			dest=$2
			dest_given=1
			shift 2
			;;
		--check)
			[ "$check_only" -eq 0 ] || usage_error "--check given twice"
			check_only=1
			shift
			;;
		*) usage_error "unknown argument: $1" ;;
	esac
done
[ "$root_given" -eq 1 ] || usage_error "--project-root is required"
[ "$check_only" -eq 0 ] || [ "$dest_given" -eq 0 ] || usage_error "--check takes no --dest"
[ -d "$root" ] || usage_error "the project root is no folder: $root"
# why: a relative root as ./<value> is no option and no CDPATH match
case $root in
	/*) root_at=$root ;;
	*) root_at=./$root ;;
esac

strip() { sed '/^[ 	]*\/\//d' "$RULE"; }
# is_copy <file> — the file's bytes are strip's output. cmp stops at the first difference, so the
# rest is read too: with SIGPIPE ignored, sed would report a write to a closed pipe.
is_copy() { strip | (cmp -s - "$1"; rc=$?; cat >/dev/null; exit "$rc"); }
stamp_of() { sed -n "1s/^const VERSION = '\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)';\$/\1/p" "$1" 2>/dev/null; }

# ── --check ──────────────────────────────────────────────────────────────────────────────
if [ "$check_only" -eq 1 ]; then
	[ -r "$RULE" ] || refuse "missing: $RULE"
	plugin_stamp=$(stamp_of "$RULE")
	paths=$(git -C "$root_at" -c core.quotePath=false ls-files 2>/dev/null) || paths=$DEFAULT_DEST
	found=0
	while IFS= read -r p; do
		case /$p in
			*/agentic-comments.mjs) ;;
			*) continue ;;
		esac
		f="$root_at/$p"
		{ [ -L "$f" ] || [ ! -f "$f" ]; } && continue
		found=1
		if is_copy "$f"; then
			printf 'rule: current %s\n' "$p"
		else
			copy_stamp=$(stamp_of "$f")
			printf 'rule: stale %s %s %s\n' "$p" "${copy_stamp:-unknown}" "${plugin_stamp:-unknown}"
		fi
	done <<EOF
$paths
EOF
	[ "$found" -eq 1 ] || printf 'rule: absent\n'
	exit $EX_OK
fi

# ── The dest ─────────────────────────────────────────────────────────────────────────────
case $dest in
	*[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._/-]*)
		refuse "the dest holds a character outside A-Za-z0-9._/-"
		;;
	/*) refuse "the dest is an absolute path: $dest" ;;
esac
case "/$dest/" in
	*/../*) refuse "the dest holds a .. segment: $dest" ;;
esac
[ "${dest##*/}" = agentic-comments.mjs ] || refuse "the dest's base name is not agentic-comments.mjs: $dest"
target="$root_at/$dest"
[ ! -L "$target" ] || refuse "the dest is a symbolic link: $dest"
# why: test -e and -f stat the dest and never open it, so a FIFO or a device cannot block the script
[ ! -e "$target" ] || [ -f "$target" ] || refuse "the dest is not a regular file: $dest"

dir=$(dirname "$target")
near=$dir
while [ ! -e "$near" ] && [ ! -L "$near" ]; do near=$(dirname "$near"); done
root_phys=$(cd -P "$root_at" 2>/dev/null && pwd -P) || refuse "cannot resolve the project root: $root"
near_phys=$(cd -P "$near" 2>/dev/null && pwd -P) || refuse "cannot resolve the dest's folder: $dest"
case $near_phys/ in
	"${root_phys%/}"/*) ;;
	*) refuse "the dest's folder is outside the project root's physical path: $dest" ;;
esac

if [ -e "$target" ] && ! grep -q -F pdex-agentic-comments "$target" 2>/dev/null; then
	refuse "the dest is not a copy of the rule (no pdex-agentic-comments in it): $dest"
fi
[ -r "$RULE" ] || refuse "missing: $RULE"

# mode_of <file> — its mode in octal, read from ls -ld because POSIX has no stat command.
mode_of() {
	ls -ld "$1" 2>/dev/null | awk '{
		p = substr($1, 2, 9); m[0] = 0; m[1] = 0; m[2] = 0; s = 0
		for (i = 0; i < 9; i++) {
			c = substr(p, i + 1, 1); g = int(i / 3); b = i % 3
			if (c != "-" && c != "S" && c != "T") m[g] += b == 0 ? 4 : b == 1 ? 2 : 1
			if (c == "s" || c == "S") s += g == 0 ? 4 : 2
			if (c == "t" || c == "T") s += 1
		}
		printf "%d%d%d%d\n", s, m[0], m[1], m[2]
	}'
}

# ── The write ────────────────────────────────────────────────────────────────────────────

tmp_target=""
cleanup() { [ -z "$tmp_target" ] || rm -f "$tmp_target"; }
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

if [ -f "$target" ] && is_copy "$target"; then
	state=unchanged
else
	if [ -e "$target" ]; then
		state=updated
		new_mode=$(mode_of "$target")
		case $new_mode in
			[0-7][0-7][0-7][0-7]) ;;
			*) refuse "cannot read the mode of: $dest" ;;
		esac
	else
		state=written
		new_mode=0644
	fi
	mkdir -p "$dir" 2>/dev/null || refuse "cannot make the folder: $(dirname "$dest")"
	tmp_target="$dir/.install-rule.$$"
	(set -C; : >"$tmp_target") 2>/dev/null || { tmp_target=""; refuse "cannot create a temp file beside: $dest"; }
	chmod 0600 "$tmp_target" 2>/dev/null || refuse "cannot set the mode of the temp file for: $dest"
	strip 2>/dev/null >"$tmp_target" || refuse "cannot write the temp file for: $dest"
	chmod "$new_mode" "$tmp_target" 2>/dev/null || refuse "cannot set the mode of the temp file for: $dest"
	mv -f "$tmp_target" "$target" 2>/dev/null || refuse "cannot replace: $dest"
	tmp_target=""
fi

# ── The mode and the globs ───────────────────────────────────────────────────────────────
nl='
'
failed=0
found=$(sh "$LOOKUP" --project-root "$root" 2>/dev/null) || failed=1
mode=""
config=""
case "$nl$found" in
	*"${nl}comments: "*)
		mode=${found#*"comments: "}
		mode=${mode%%"$nl"*}
		;;
esac
case "$nl$found" in
	*"${nl}config: "*)
		config=${found#*"config: "}
		config=${config%%"$nl"*}
		;;
esac
case "$nl$found" in
	*"${nl}scope: none"*) [ "$failed" -eq 1 ] || mode=none ;;
esac
case $mode in
	agentic | default | none) ;;
	invalid) failed=1 ;;
	*)
		mode=invalid
		failed=1
		;;
esac
if [ "$failed" -eq 1 ]; then
	# why: the lookup writes its reasons only on a failure, and a reader relays one stderr line
	reason=$(sh "$LOOKUP" --project-root "$root" 2>&1 >/dev/null | sed 's/^resolve-config\.sh: //' | awk 'NF { printf "%s%s", sep, $0; sep = "; " }')
	err "the config lookup failed, so publicEntries is []${reason:+: $reason}"
fi

globs="[]"
if [ "$failed" -eq 0 ] && [ "$mode" = agentic ]; then
	line=$(jq -r -s -f "$FILTER" "$config" 2>/dev/null)
	case $line in
		agentic"	"*) globs=${line#agentic?} ;;
		*)
			failed=1
			err "comments.jq printed no agentic verdict for: $config"
			;;
	esac
fi

eslint_config=none
for name in $ESLINT_CONFIGS; do
	if [ -f "$root_at/$name" ]; then
		eslint_config=$name
		break
	fi
done

printf 'rule: %s %s\n' "$state" "$dest"
printf 'mode: %s\n' "$mode"
printf 'config: %s\n' "$eslint_config"
printf 'lines:\n'
printf "import agentic from './%s';\n" "$dest"
printf "{ plugins: { local: agentic }, rules: { 'local/agentic-comments': ['error', { publicEntries: %s }] } }\n" "$globs"

[ "$failed" -eq 0 ] || exit $EX_LOOKUP
exit $EX_OK
