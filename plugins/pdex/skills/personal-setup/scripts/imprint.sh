#!/bin/sh
# Copies a template byte for byte into a personal CLAUDE.md between two marker lines.

usage() {
	cat <<'USAGE'
Usage: imprint.sh [--file <path>] [--template <path>] [--version <x.y.z>] [--check]

Writes the rendered template (the block) into a personal CLAUDE.md between the begin and end
marker lines, leaving every byte outside them alone.

  --file <path>      target; default ${CLAUDE_CONFIG_DIR:-$HOME/.claude}/CLAUDE.md
  --template <path>  default <script dir>/../references/imprint.md; its first line is the begin
                     marker holding {{VERSION}}, its last line the end marker
  --version <x.y.z>  default: "version" in <script dir>/../../../.claude-plugin/plugin.json
  --check            never writes; reports whether the span equals the block
  --help             this text

Write mode, by the state of the file:
  absent                     create it with the block; print "created <path>"; exit 0
  no markers                 append a blank line (unless one already ends the file), then the
                             block; print "appended"; exit 0
  one begin, then one end    replace the span with the block; print "unchanged" or
                             "updated from v<old>"; exit 0
  anything else with markers print "broken markers at line <n>" (first offending line); exit 3;
                             nothing is changed
A marker is a whole line (a trailing CR is ignored): begin is
"<!-- pdex personal-setup begin v<anything> -->", end is
"<!-- pdex personal-setup end -->". Text before or after on the line makes it no marker.
The written span has LF line endings.
A link at the target, or a chain of links, is followed to the file at its end; that file is
replaced and every link stays a link. A link to an absent file creates that file when its folder
exists.

Check mode: exit 0 span equals block, 1 differs (prints "differs: v<old>"), 2 no markers
(or no file), 3 broken markers.

Other exits: 2 usage error, 4 file unreadable or unwritable, its directory not creatable, a link
whose absent target lies in a folder that does not exist, or more than 40 links or a loop.
USAGE
}

die() {
	echo "imprint.sh: $2" >&2
	exit "$1"
}

script_dir=$(cd "$(dirname "$0")" && pwd) || exit 2
file=${CLAUDE_CONFIG_DIR:-$HOME/.claude}/CLAUDE.md
template=$script_dir/../references/imprint.md
version=
check=0

while [ $# -gt 0 ]; do
	case "$1" in
		--file | --template | --version)
			[ $# -ge 2 ] || die 2 "$1 needs a value"
			case "$1" in
				--file) file=$2 ;;
				--template) template=$2 ;;
				--version) version=$2 ;;
			esac
			shift 2
			;;
		--check)
			check=1
			shift
			;;
		--help | -h)
			usage
			exit 0
			;;
		*) die 2 "unknown argument: $1 (see --help)" ;;
	esac
done

if [ -z "$version" ]; then
	plugin_json=$script_dir/../../../.claude-plugin/plugin.json
	[ -f "$plugin_json" ] || die 2 "no --version and no $plugin_json"
	version=$(jq -r '.version // empty' "$plugin_json" 2>/dev/null)
fi
printf '%s' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || die 2 "version is not x.y.z: $version"
[ -f "$template" ] || die 2 "template not found: $template"

target=$file
hops=0
while [ -L "$target" ]; do
	hops=$((hops + 1))
	[ "$hops" -le 40 ] || die 4 "cannot write $file: more than 40 symbolic links, or a loop"
	link=$(readlink "$target") || die 4 "cannot read the symbolic link $target"
	case "$link" in
		/*) target=$link ;;
		*) target=$(dirname "$target")/$link ;;
	esac
done

work=$(mktemp -d "${TMPDIR:-/tmp}/imprint.XXXXXX") || die 4 "cannot create a temp directory"
tmp_target=
trap 'rm -r -f "$work"; [ -z "$tmp_target" ] || rm -f "$tmp_target"' EXIT
trap 'exit 1' HUP INT TERM

BEGIN_RE='^<!-- pdex personal-setup begin v.* -->$'
END_LINE='<!-- pdex personal-setup end -->'

# The block: template with LF endings, {{VERSION}} filled in on line 1, one final newline.
awk -v v="$version" '
	{ sub(/\r$/, "") }
	NR == 1 { sub(/\{\{VERSION\}\}/, v) }
	{ print }
' "$template" >"$work/block"
first=$(sed -n '1p' "$work/block")
last=$(sed -n '$p' "$work/block")
printf '%s\n' "$first" | grep -Eq "$BEGIN_RE" || die 2 "template's first line is not the begin marker"
[ "$last" = "$END_LINE" ] || die 2 "template's last line is not the end marker"

state=absent
if [ -e "$target" ]; then
	[ -r "$target" ] || die 4 "cannot read $file"
	cp "$target" "$work/orig" || die 4 "cannot read $file"
	state=present
elif [ "$check" = 1 ]; then
	exit 2
fi

# bad: 0 = well formed, -1 = no markers, n > 0 = first offending line.
b=0 e=0 bad=0 old=
if [ "$state" = present ]; then
	scan=$(awk '
		{ line = $0; sub(/\r$/, "", line) }
		line ~ /^<!-- pdex personal-setup begin v.* -->$/ {
			nb++
			if (nb == 1) { b = NR; old = line; sub(/^<!-- pdex personal-setup begin v/, "", old); sub(/ -->$/, "", old) }
			if (!bad && nb > 1) bad = NR
			next
		}
		line == "<!-- pdex personal-setup end -->" {
			ne++
			if (ne == 1) e = NR
			if (!bad && (ne > 1 || nb == 0)) bad = NR
		}
		END {
			if (!bad && nb != ne) bad = (nb > ne) ? b : e
			if (nb + ne == 0) bad = -1
			print b + 0, e + 0, bad + 0, old
		}
	' "$work/orig")
	b=${scan%% *}
	rest=${scan#* }
	e=${rest%% *}
	rest=${rest#* }
	bad=${rest%% *}
	old=${rest#* }
	old=${old%%[: ]*}
fi

if [ "$bad" -gt 0 ]; then
	echo "broken markers at line $bad"
	exit 3
fi

if [ "$check" = 1 ]; then
	[ "$bad" -lt 0 ] && exit 2
	head -n "$e" "$work/orig" | tail -n +"$b" >"$work/span"
	cmp -s "$work/span" "$work/block" && exit 0
	echo "differs: v$old"
	exit 1
fi

if [ "$state" = absent ]; then
	cp "$work/block" "$work/new"
	msg="created $file"
elif [ "$bad" -lt 0 ]; then
	cp "$work/orig" "$work/new"
	if [ -s "$work/orig" ]; then
		if [ "$(tail -c 1 "$work/orig" | wc -l)" -eq 0 ]; then
			printf '\n\n' >>"$work/new"
		elif [ -n "$(tail -n 1 "$work/orig" | tr -d '\r')" ]; then
			printf '\n' >>"$work/new"
		fi
	fi
	cat "$work/block" >>"$work/new"
	msg=appended
else
	{
		head -n $((b - 1)) "$work/orig"
		cat "$work/block"
		tail -n +$((e + 1)) "$work/orig"
	} >"$work/new"
	if cmp -s "$work/orig" "$work/new"; then
		msg=unchanged
	else
		msg="updated from v$old"
	fi
fi

dir=$(dirname "$target")
if [ "$target" = "$file" ]; then
	mkdir -p "$dir" 2>/dev/null || die 4 "cannot create $dir"
else
	[ -d "$dir" ] || die 4 "cannot write $file: the folder of its link target does not exist: $dir"
fi
if [ "$state" = present ]; then
	[ -w "$target" ] || die 4 "cannot write $file"
fi
# Same directory as the target, so the final mv is a rename and a failure leaves the file intact.
tmp_target="$target.imprint.$$"
if [ "$state" = present ]; then
	cp -p "$target" "$tmp_target" 2>/dev/null || die 4 "cannot write $file"
fi
cat "$work/new" >"$tmp_target" 2>/dev/null || die 4 "cannot write $file"
mv "$tmp_target" "$target" 2>/dev/null || die 4 "cannot write $file"
tmp_target=
echo "$msg"
